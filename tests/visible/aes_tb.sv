`timescale 1ns/1ps
// Case file lines (hexadecimal values):
//   k LEN KEY           load a key: LEN 0/1/2 = 128/192/256 bits, KEY is 64 hex digits, used from the left
//   e BLOCK RESULT      encrypt BLOCK, expect RESULT
//   d BLOCK RESULT      decrypt BLOCK, expect RESULT
//   g N                 N idle cycles before the next item
//   p B                 next entry of the repeating out_ready pattern
// With out_ready always high the testbench also checks the latency limits.
module aes_tb;
    logic clk = 0, rst = 1;
    logic key_valid = 0, in_valid = 0, in_decrypt = 0, out_ready = 0;
    logic [1:0] key_len = 0;
    logic [255:0] key = 0;
    logic [127:0] in_block = 0;
    wire key_ready, in_ready, out_valid;
    wire [127:0] out_block;

    aes_core dut (.*);

    always #5 clk = ~clk;

    integer it_kind [0:4095], it_len [0:4095], n_it;
    reg [255:0] it_val [0:4095];
    reg [127:0] it_exp [0:4095];
    integer exp_idx [0:4095], n_exp;
    integer pat [0:255], n_pat;

    string case_path, kind;
    reg [1023:0] row;
    reg [255:0] v1, v2;
    integer case_file, n, a;
    integer cycle, ip, gap_left, got, settle, wait_in, check_lat;
    integer sent_cycle [0:4095], n_sent;
    logic stalled, presenting;
    reg [127:0] stall_blk;

    initial begin
        if (!$value$plusargs("case=%s", case_path))
            $fatal(1, "missing case path");
        case_file = $fopen(case_path, "r");
        if (!case_file)
            $fatal(1, "could not open case");
        n_it = 0; n_exp = 0; n_pat = 0;
        while ($fgets(row, case_file)) begin
            n = $sscanf(row, "%s %h %h", kind, v1, v2);
            if (kind == "k" && $sscanf(row, "%s %d %h", kind, a, v2) == 3 && a >= 0 && a <= 2) begin
                it_kind[n_it] = 0; it_len[n_it] = a; it_val[n_it] = v2; n_it = n_it + 1;
            end else if ((kind == "e" || kind == "d") && n == 3) begin
                it_kind[n_it] = (kind == "d") ? 2 : 1; it_val[n_it] = v1; it_exp[n_exp] = v2[127:0];
                n_exp = n_exp + 1; n_it = n_it + 1;
            end else if (kind == "g" && $sscanf(row, "%s %d", kind, a) == 2 && a > 0) begin
                it_kind[n_it] = 3; it_len[n_it] = a; n_it = n_it + 1;
            end else if (kind == "p" && $sscanf(row, "%s %d", kind, a) == 2 && (a == 0 || a == 1)) begin
                pat[n_pat] = a; n_pat = n_pat + 1;
            end else
                $fatal(1, "invalid case line: %0s", row);
        end
        $fclose(case_file);
        if (n_exp == 0 || n_pat == 0)
            $fatal(1, "case needs blocks and a ready pattern");
        check_lat = (n_pat == 1 && pat[0] == 1);

        repeat (2) @(posedge clk);
        #1 rst = 0;
        cycle = 0; ip = 0; gap_left = 0; got = 0; settle = 0; wait_in = 0; n_sent = 0; stalled = 0;
        forever begin
            // ---- drive, just after a rising edge
            out_ready = pat[cycle % n_pat][0];
            key_valid = 0; in_valid = 0;
            presenting = 0;
            if (ip < n_it && it_kind[ip] == 3 && gap_left == 0)
                gap_left = it_len[ip];
            if (ip < n_it && it_kind[ip] == 0) begin
                key_valid = 1; key_len = it_len[ip][1:0]; key = it_val[ip]; presenting = 1;
            end else if (ip < n_it && (it_kind[ip] == 1 || it_kind[ip] == 2)) begin
                in_valid = 1; in_decrypt = it_kind[ip] == 2; in_block = it_val[ip][127:0]; presenting = 1;
            end
            #8;
            // ---- check, just before the next rising edge
            if (out_valid !== 1'b0 && out_valid !== 1'b1)
                $fatal(1, "cycle %0d: out_valid is unknown", cycle);
            if (stalled && (out_valid !== 1'b1 || out_block !== stall_blk))
                $fatal(1, "cycle %0d: output changed or withdrawn while stalled", cycle);
            if (out_valid && out_ready) begin
                if (got >= n_exp)
                    $fatal(1, "cycle %0d: unexpected extra output %h", cycle, out_block);
                if (out_block !== it_exp[got])
                    $fatal(1, "result %0d: expected %h got %h", got, it_exp[got], out_block);
                got = got + 1;
            end
            if (check_lat && out_valid && !stalled && got > 0 && got <= n_sent &&
                cycle - sent_cycle[got - 1] > 32)
                $fatal(1, "result %0d took %0d cycles", got - 1, cycle - sent_cycle[got - 1]);
            if (check_lat && got < n_sent && !out_valid && cycle - sent_cycle[got] > 32)
                $fatal(1, "result %0d not ready within 32 cycles", got);
            stalled = out_valid && !out_ready;
            stall_blk = out_block;
            if (presenting) begin
                wait_in = wait_in + 1;
                if (check_lat && wait_in > 80)
                    $fatal(1, "cycle %0d: input not accepted within 80 cycles", cycle);
                if ((key_valid && key_ready) || (in_valid && in_ready)) begin
                    if (in_valid) begin
                        sent_cycle[n_sent] = cycle;
                        n_sent = n_sent + 1;
                    end
                    ip = ip + 1;
                    wait_in = 0;
                end
            end else if (ip < n_it && it_kind[ip] == 3) begin
                gap_left = gap_left - 1;
                if (gap_left == 0)
                    ip = ip + 1;
            end
            @(posedge clk);
            #1;
            cycle = cycle + 1;
            if (ip >= n_it && got == n_exp) begin
                settle = settle + 1;
                if (settle > 4 * n_pat + 40) begin
                    $display("CASE_COMPLETE");
                    $finish;
                end
            end
            if (cycle > 200000)
                $fatal(1, "timeout: %0d of %0d results", got, n_exp);
        end
    end
endmodule
