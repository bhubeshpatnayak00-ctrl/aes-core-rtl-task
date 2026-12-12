module aes_core (
    input  logic         clk,
    input  logic         rst,
    input  logic         key_valid,
    output logic         key_ready,
    input  logic [1:0]   key_len,
    input  logic [255:0] key,
    input  logic         in_valid,
    output logic         in_ready,
    input  logic         in_decrypt,
    input  logic [127:0] in_block,
    output logic         out_valid,
    input  logic         out_ready,
    output logic [127:0] out_block
);
    typedef enum logic [1:0] {IDLE, EXPAND, ENC, DEC} state_t;
    state_t state;

    logic [31:0]  rk [0:59];     // expanded key, word i holds w[i] with its first byte in bits 31:24
    logic [3:0]   nk, nr;
    logic [5:0]   wi;            // next schedule word to compute
    logic [2:0]   wj;            // wi mod nk
    logic [7:0]   rcon;
    logic [127:0] st;
    logic [3:0]   round;

    function automatic logic [7:0] sbox(input logic [7:0] x);
        case (x)
            8'h00: sbox = 8'h63; 8'h01: sbox = 8'h7C; 8'h02: sbox = 8'h77; 8'h03: sbox = 8'h7B; 8'h04: sbox = 8'hF2; 8'h05: sbox = 8'h6B; 8'h06: sbox = 8'h6F; 8'h07: sbox = 8'hC5;
            8'h08: sbox = 8'h30; 8'h09: sbox = 8'h01; 8'h0A: sbox = 8'h67; 8'h0B: sbox = 8'h2B; 8'h0C: sbox = 8'hFE; 8'h0D: sbox = 8'hD7; 8'h0E: sbox = 8'hAB; 8'h0F: sbox = 8'h76;
            8'h10: sbox = 8'hCA; 8'h11: sbox = 8'h82; 8'h12: sbox = 8'hC9; 8'h13: sbox = 8'h7D; 8'h14: sbox = 8'hFA; 8'h15: sbox = 8'h59; 8'h16: sbox = 8'h47; 8'h17: sbox = 8'hF0;
            8'h18: sbox = 8'hAD; 8'h19: sbox = 8'hD4; 8'h1A: sbox = 8'hA2; 8'h1B: sbox = 8'hAF; 8'h1C: sbox = 8'h9C; 8'h1D: sbox = 8'hA4; 8'h1E: sbox = 8'h72; 8'h1F: sbox = 8'hC0;
            8'h20: sbox = 8'hB7; 8'h21: sbox = 8'hFD; 8'h22: sbox = 8'h93; 8'h23: sbox = 8'h26; 8'h24: sbox = 8'h36; 8'h25: sbox = 8'h3F; 8'h26: sbox = 8'hF7; 8'h27: sbox = 8'hCC;
            8'h28: sbox = 8'h34; 8'h29: sbox = 8'hA5; 8'h2A: sbox = 8'hE5; 8'h2B: sbox = 8'hF1; 8'h2C: sbox = 8'h71; 8'h2D: sbox = 8'hD8; 8'h2E: sbox = 8'h31; 8'h2F: sbox = 8'h15;
            8'h30: sbox = 8'h04; 8'h31: sbox = 8'hC7; 8'h32: sbox = 8'h23; 8'h33: sbox = 8'hC3; 8'h34: sbox = 8'h18; 8'h35: sbox = 8'h96; 8'h36: sbox = 8'h05; 8'h37: sbox = 8'h9A;
            8'h38: sbox = 8'h07; 8'h39: sbox = 8'h12; 8'h3A: sbox = 8'h80; 8'h3B: sbox = 8'hE2; 8'h3C: sbox = 8'hEB; 8'h3D: sbox = 8'h27; 8'h3E: sbox = 8'hB2; 8'h3F: sbox = 8'h75;
            8'h40: sbox = 8'h09; 8'h41: sbox = 8'h83; 8'h42: sbox = 8'h2C; 8'h43: sbox = 8'h1A; 8'h44: sbox = 8'h1B; 8'h45: sbox = 8'h6E; 8'h46: sbox = 8'h5A; 8'h47: sbox = 8'hA0;
            8'h48: sbox = 8'h52; 8'h49: sbox = 8'h3B; 8'h4A: sbox = 8'hD6; 8'h4B: sbox = 8'hB3; 8'h4C: sbox = 8'h29; 8'h4D: sbox = 8'hE3; 8'h4E: sbox = 8'h2F; 8'h4F: sbox = 8'h84;
            8'h50: sbox = 8'h53; 8'h51: sbox = 8'hD1; 8'h52: sbox = 8'h00; 8'h53: sbox = 8'hED; 8'h54: sbox = 8'h20; 8'h55: sbox = 8'hFC; 8'h56: sbox = 8'hB1; 8'h57: sbox = 8'h5B;
            8'h58: sbox = 8'h6A; 8'h59: sbox = 8'hCB; 8'h5A: sbox = 8'hBE; 8'h5B: sbox = 8'h39; 8'h5C: sbox = 8'h4A; 8'h5D: sbox = 8'h4C; 8'h5E: sbox = 8'h58; 8'h5F: sbox = 8'hCF;
            8'h60: sbox = 8'hD0; 8'h61: sbox = 8'hEF; 8'h62: sbox = 8'hAA; 8'h63: sbox = 8'hFB; 8'h64: sbox = 8'h43; 8'h65: sbox = 8'h4D; 8'h66: sbox = 8'h33; 8'h67: sbox = 8'h85;
            8'h68: sbox = 8'h45; 8'h69: sbox = 8'hF9; 8'h6A: sbox = 8'h02; 8'h6B: sbox = 8'h7F; 8'h6C: sbox = 8'h50; 8'h6D: sbox = 8'h3C; 8'h6E: sbox = 8'h9F; 8'h6F: sbox = 8'hA8;
            8'h70: sbox = 8'h51; 8'h71: sbox = 8'hA3; 8'h72: sbox = 8'h40; 8'h73: sbox = 8'h8F; 8'h74: sbox = 8'h92; 8'h75: sbox = 8'h9D; 8'h76: sbox = 8'h38; 8'h77: sbox = 8'hF5;
            8'h78: sbox = 8'hBC; 8'h79: sbox = 8'hB6; 8'h7A: sbox = 8'hDA; 8'h7B: sbox = 8'h21; 8'h7C: sbox = 8'h10; 8'h7D: sbox = 8'hFF; 8'h7E: sbox = 8'hF3; 8'h7F: sbox = 8'hD2;
            8'h80: sbox = 8'hCD; 8'h81: sbox = 8'h0C; 8'h82: sbox = 8'h13; 8'h83: sbox = 8'hEC; 8'h84: sbox = 8'h5F; 8'h85: sbox = 8'h97; 8'h86: sbox = 8'h44; 8'h87: sbox = 8'h17;
            8'h88: sbox = 8'hC4; 8'h89: sbox = 8'hA7; 8'h8A: sbox = 8'h7E; 8'h8B: sbox = 8'h3D; 8'h8C: sbox = 8'h64; 8'h8D: sbox = 8'h5D; 8'h8E: sbox = 8'h19; 8'h8F: sbox = 8'h73;
            8'h90: sbox = 8'h60; 8'h91: sbox = 8'h81; 8'h92: sbox = 8'h4F; 8'h93: sbox = 8'hDC; 8'h94: sbox = 8'h22; 8'h95: sbox = 8'h2A; 8'h96: sbox = 8'h90; 8'h97: sbox = 8'h88;
            8'h98: sbox = 8'h46; 8'h99: sbox = 8'hEE; 8'h9A: sbox = 8'hB8; 8'h9B: sbox = 8'h14; 8'h9C: sbox = 8'hDE; 8'h9D: sbox = 8'h5E; 8'h9E: sbox = 8'h0B; 8'h9F: sbox = 8'hDB;
            8'hA0: sbox = 8'hE0; 8'hA1: sbox = 8'h32; 8'hA2: sbox = 8'h3A; 8'hA3: sbox = 8'h0A; 8'hA4: sbox = 8'h49; 8'hA5: sbox = 8'h06; 8'hA6: sbox = 8'h24; 8'hA7: sbox = 8'h5C;
            8'hA8: sbox = 8'hC2; 8'hA9: sbox = 8'hD3; 8'hAA: sbox = 8'hAC; 8'hAB: sbox = 8'h62; 8'hAC: sbox = 8'h91; 8'hAD: sbox = 8'h95; 8'hAE: sbox = 8'hE4; 8'hAF: sbox = 8'h79;
            8'hB0: sbox = 8'hE7; 8'hB1: sbox = 8'hC8; 8'hB2: sbox = 8'h37; 8'hB3: sbox = 8'h6D; 8'hB4: sbox = 8'h8D; 8'hB5: sbox = 8'hD5; 8'hB6: sbox = 8'h4E; 8'hB7: sbox = 8'hA9;
            8'hB8: sbox = 8'h6C; 8'hB9: sbox = 8'h56; 8'hBA: sbox = 8'hF4; 8'hBB: sbox = 8'hEA; 8'hBC: sbox = 8'h65; 8'hBD: sbox = 8'h7A; 8'hBE: sbox = 8'hAE; 8'hBF: sbox = 8'h08;
            8'hC0: sbox = 8'hBA; 8'hC1: sbox = 8'h78; 8'hC2: sbox = 8'h25; 8'hC3: sbox = 8'h2E; 8'hC4: sbox = 8'h1C; 8'hC5: sbox = 8'hA6; 8'hC6: sbox = 8'hB4; 8'hC7: sbox = 8'hC6;
            8'hC8: sbox = 8'hE8; 8'hC9: sbox = 8'hDD; 8'hCA: sbox = 8'h74; 8'hCB: sbox = 8'h1F; 8'hCC: sbox = 8'h4B; 8'hCD: sbox = 8'hBD; 8'hCE: sbox = 8'h8B; 8'hCF: sbox = 8'h8A;
            8'hD0: sbox = 8'h70; 8'hD1: sbox = 8'h3E; 8'hD2: sbox = 8'hB5; 8'hD3: sbox = 8'h66; 8'hD4: sbox = 8'h48; 8'hD5: sbox = 8'h03; 8'hD6: sbox = 8'hF6; 8'hD7: sbox = 8'h0E;
            8'hD8: sbox = 8'h61; 8'hD9: sbox = 8'h35; 8'hDA: sbox = 8'h57; 8'hDB: sbox = 8'hB9; 8'hDC: sbox = 8'h86; 8'hDD: sbox = 8'hC1; 8'hDE: sbox = 8'h1D; 8'hDF: sbox = 8'h9E;
            8'hE0: sbox = 8'hE1; 8'hE1: sbox = 8'hF8; 8'hE2: sbox = 8'h98; 8'hE3: sbox = 8'h11; 8'hE4: sbox = 8'h69; 8'hE5: sbox = 8'hD9; 8'hE6: sbox = 8'h8E; 8'hE7: sbox = 8'h94;
            8'hE8: sbox = 8'h9B; 8'hE9: sbox = 8'h1E; 8'hEA: sbox = 8'h87; 8'hEB: sbox = 8'hE9; 8'hEC: sbox = 8'hCE; 8'hED: sbox = 8'h55; 8'hEE: sbox = 8'h28; 8'hEF: sbox = 8'hDF;
            8'hF0: sbox = 8'h8C; 8'hF1: sbox = 8'hA1; 8'hF2: sbox = 8'h89; 8'hF3: sbox = 8'h0D; 8'hF4: sbox = 8'hBF; 8'hF5: sbox = 8'hE6; 8'hF6: sbox = 8'h42; 8'hF7: sbox = 8'h68;
            8'hF8: sbox = 8'h41; 8'hF9: sbox = 8'h99; 8'hFA: sbox = 8'h2D; 8'hFB: sbox = 8'h0F; 8'hFC: sbox = 8'hB0; 8'hFD: sbox = 8'h54; 8'hFE: sbox = 8'hBB; 8'hFF: sbox = 8'h16;
        endcase
    endfunction

    function automatic logic [7:0] isbox(input logic [7:0] x);
        case (x)
            8'h00: isbox = 8'h52; 8'h01: isbox = 8'h09; 8'h02: isbox = 8'h6A; 8'h03: isbox = 8'hD5; 8'h04: isbox = 8'h30; 8'h05: isbox = 8'h36; 8'h06: isbox = 8'hA5; 8'h07: isbox = 8'h38;
            8'h08: isbox = 8'hBF; 8'h09: isbox = 8'h40; 8'h0A: isbox = 8'hA3; 8'h0B: isbox = 8'h9E; 8'h0C: isbox = 8'h81; 8'h0D: isbox = 8'hF3; 8'h0E: isbox = 8'hD7; 8'h0F: isbox = 8'hFB;
            8'h10: isbox = 8'h7C; 8'h11: isbox = 8'hE3; 8'h12: isbox = 8'h39; 8'h13: isbox = 8'h82; 8'h14: isbox = 8'h9B; 8'h15: isbox = 8'h2F; 8'h16: isbox = 8'hFF; 8'h17: isbox = 8'h87;
            8'h18: isbox = 8'h34; 8'h19: isbox = 8'h8E; 8'h1A: isbox = 8'h43; 8'h1B: isbox = 8'h44; 8'h1C: isbox = 8'hC4; 8'h1D: isbox = 8'hDE; 8'h1E: isbox = 8'hE9; 8'h1F: isbox = 8'hCB;
            8'h20: isbox = 8'h54; 8'h21: isbox = 8'h7B; 8'h22: isbox = 8'h94; 8'h23: isbox = 8'h32; 8'h24: isbox = 8'hA6; 8'h25: isbox = 8'hC2; 8'h26: isbox = 8'h23; 8'h27: isbox = 8'h3D;
            8'h28: isbox = 8'hEE; 8'h29: isbox = 8'h4C; 8'h2A: isbox = 8'h95; 8'h2B: isbox = 8'h0B; 8'h2C: isbox = 8'h42; 8'h2D: isbox = 8'hFA; 8'h2E: isbox = 8'hC3; 8'h2F: isbox = 8'h4E;
            8'h30: isbox = 8'h08; 8'h31: isbox = 8'h2E; 8'h32: isbox = 8'hA1; 8'h33: isbox = 8'h66; 8'h34: isbox = 8'h28; 8'h35: isbox = 8'hD9; 8'h36: isbox = 8'h24; 8'h37: isbox = 8'hB2;
            8'h38: isbox = 8'h76; 8'h39: isbox = 8'h5B; 8'h3A: isbox = 8'hA2; 8'h3B: isbox = 8'h49; 8'h3C: isbox = 8'h6D; 8'h3D: isbox = 8'h8B; 8'h3E: isbox = 8'hD1; 8'h3F: isbox = 8'h25;
            8'h40: isbox = 8'h72; 8'h41: isbox = 8'hF8; 8'h42: isbox = 8'hF6; 8'h43: isbox = 8'h64; 8'h44: isbox = 8'h86; 8'h45: isbox = 8'h68; 8'h46: isbox = 8'h98; 8'h47: isbox = 8'h16;
            8'h48: isbox = 8'hD4; 8'h49: isbox = 8'hA4; 8'h4A: isbox = 8'h5C; 8'h4B: isbox = 8'hCC; 8'h4C: isbox = 8'h5D; 8'h4D: isbox = 8'h65; 8'h4E: isbox = 8'hB6; 8'h4F: isbox = 8'h92;
            8'h50: isbox = 8'h6C; 8'h51: isbox = 8'h70; 8'h52: isbox = 8'h48; 8'h53: isbox = 8'h50; 8'h54: isbox = 8'hFD; 8'h55: isbox = 8'hED; 8'h56: isbox = 8'hB9; 8'h57: isbox = 8'hDA;
            8'h58: isbox = 8'h5E; 8'h59: isbox = 8'h15; 8'h5A: isbox = 8'h46; 8'h5B: isbox = 8'h57; 8'h5C: isbox = 8'hA7; 8'h5D: isbox = 8'h8D; 8'h5E: isbox = 8'h9D; 8'h5F: isbox = 8'h84;
            8'h60: isbox = 8'h90; 8'h61: isbox = 8'hD8; 8'h62: isbox = 8'hAB; 8'h63: isbox = 8'h00; 8'h64: isbox = 8'h8C; 8'h65: isbox = 8'hBC; 8'h66: isbox = 8'hD3; 8'h67: isbox = 8'h0A;
            8'h68: isbox = 8'hF7; 8'h69: isbox = 8'hE4; 8'h6A: isbox = 8'h58; 8'h6B: isbox = 8'h05; 8'h6C: isbox = 8'hB8; 8'h6D: isbox = 8'hB3; 8'h6E: isbox = 8'h45; 8'h6F: isbox = 8'h06;
            8'h70: isbox = 8'hD0; 8'h71: isbox = 8'h2C; 8'h72: isbox = 8'h1E; 8'h73: isbox = 8'h8F; 8'h74: isbox = 8'hCA; 8'h75: isbox = 8'h3F; 8'h76: isbox = 8'h0F; 8'h77: isbox = 8'h02;
            8'h78: isbox = 8'hC1; 8'h79: isbox = 8'hAF; 8'h7A: isbox = 8'hBD; 8'h7B: isbox = 8'h03; 8'h7C: isbox = 8'h01; 8'h7D: isbox = 8'h13; 8'h7E: isbox = 8'h8A; 8'h7F: isbox = 8'h6B;
            8'h80: isbox = 8'h3A; 8'h81: isbox = 8'h91; 8'h82: isbox = 8'h11; 8'h83: isbox = 8'h41; 8'h84: isbox = 8'h4F; 8'h85: isbox = 8'h67; 8'h86: isbox = 8'hDC; 8'h87: isbox = 8'hEA;
            8'h88: isbox = 8'h97; 8'h89: isbox = 8'hF2; 8'h8A: isbox = 8'hCF; 8'h8B: isbox = 8'hCE; 8'h8C: isbox = 8'hF0; 8'h8D: isbox = 8'hB4; 8'h8E: isbox = 8'hE6; 8'h8F: isbox = 8'h73;
            8'h90: isbox = 8'h96; 8'h91: isbox = 8'hAC; 8'h92: isbox = 8'h74; 8'h93: isbox = 8'h22; 8'h94: isbox = 8'hE7; 8'h95: isbox = 8'hAD; 8'h96: isbox = 8'h35; 8'h97: isbox = 8'h85;
            8'h98: isbox = 8'hE2; 8'h99: isbox = 8'hF9; 8'h9A: isbox = 8'h37; 8'h9B: isbox = 8'hE8; 8'h9C: isbox = 8'h1C; 8'h9D: isbox = 8'h75; 8'h9E: isbox = 8'hDF; 8'h9F: isbox = 8'h6E;
            8'hA0: isbox = 8'h47; 8'hA1: isbox = 8'hF1; 8'hA2: isbox = 8'h1A; 8'hA3: isbox = 8'h71; 8'hA4: isbox = 8'h1D; 8'hA5: isbox = 8'h29; 8'hA6: isbox = 8'hC5; 8'hA7: isbox = 8'h89;
            8'hA8: isbox = 8'h6F; 8'hA9: isbox = 8'hB7; 8'hAA: isbox = 8'h62; 8'hAB: isbox = 8'h0E; 8'hAC: isbox = 8'hAA; 8'hAD: isbox = 8'h18; 8'hAE: isbox = 8'hBE; 8'hAF: isbox = 8'h1B;
            8'hB0: isbox = 8'hFC; 8'hB1: isbox = 8'h56; 8'hB2: isbox = 8'h3E; 8'hB3: isbox = 8'h4B; 8'hB4: isbox = 8'hC6; 8'hB5: isbox = 8'hD2; 8'hB6: isbox = 8'h79; 8'hB7: isbox = 8'h20;
            8'hB8: isbox = 8'h9A; 8'hB9: isbox = 8'hDB; 8'hBA: isbox = 8'hC0; 8'hBB: isbox = 8'hFE; 8'hBC: isbox = 8'h78; 8'hBD: isbox = 8'hCD; 8'hBE: isbox = 8'h5A; 8'hBF: isbox = 8'hF4;
            8'hC0: isbox = 8'h1F; 8'hC1: isbox = 8'hDD; 8'hC2: isbox = 8'hA8; 8'hC3: isbox = 8'h33; 8'hC4: isbox = 8'h88; 8'hC5: isbox = 8'h07; 8'hC6: isbox = 8'hC7; 8'hC7: isbox = 8'h31;
            8'hC8: isbox = 8'hB1; 8'hC9: isbox = 8'h12; 8'hCA: isbox = 8'h10; 8'hCB: isbox = 8'h59; 8'hCC: isbox = 8'h27; 8'hCD: isbox = 8'h80; 8'hCE: isbox = 8'hEC; 8'hCF: isbox = 8'h5F;
            8'hD0: isbox = 8'h60; 8'hD1: isbox = 8'h51; 8'hD2: isbox = 8'h7F; 8'hD3: isbox = 8'hA9; 8'hD4: isbox = 8'h19; 8'hD5: isbox = 8'hB5; 8'hD6: isbox = 8'h4A; 8'hD7: isbox = 8'h0D;
            8'hD8: isbox = 8'h2D; 8'hD9: isbox = 8'hE5; 8'hDA: isbox = 8'h7A; 8'hDB: isbox = 8'h9F; 8'hDC: isbox = 8'h93; 8'hDD: isbox = 8'hC9; 8'hDE: isbox = 8'h9C; 8'hDF: isbox = 8'hEF;
            8'hE0: isbox = 8'hA0; 8'hE1: isbox = 8'hE0; 8'hE2: isbox = 8'h3B; 8'hE3: isbox = 8'h4D; 8'hE4: isbox = 8'hAE; 8'hE5: isbox = 8'h2A; 8'hE6: isbox = 8'hF5; 8'hE7: isbox = 8'hB0;
            8'hE8: isbox = 8'hC8; 8'hE9: isbox = 8'hEB; 8'hEA: isbox = 8'hBB; 8'hEB: isbox = 8'h3C; 8'hEC: isbox = 8'h83; 8'hED: isbox = 8'h53; 8'hEE: isbox = 8'h99; 8'hEF: isbox = 8'h61;
            8'hF0: isbox = 8'h17; 8'hF1: isbox = 8'h2B; 8'hF2: isbox = 8'h04; 8'hF3: isbox = 8'h7E; 8'hF4: isbox = 8'hBA; 8'hF5: isbox = 8'h77; 8'hF6: isbox = 8'hD6; 8'hF7: isbox = 8'h26;
            8'hF8: isbox = 8'hE1; 8'hF9: isbox = 8'h69; 8'hFA: isbox = 8'h14; 8'hFB: isbox = 8'h63; 8'hFC: isbox = 8'h55; 8'hFD: isbox = 8'h21; 8'hFE: isbox = 8'h0C; 8'hFF: isbox = 8'h7D;
        endcase
    endfunction

    function automatic logic [7:0] xt(input logic [7:0] b);
        return {b[6:0], 1'b0} ^ (b[7] ? 8'h1B : 8'h00);
    endfunction
    function automatic logic [7:0] gm(input logic [7:0] b, input logic [3:0] c);
        logic [7:0] r, p;
        r = 8'd0;  p = b;
        for (int k = 0; k < 4; k++) begin
            if (c[k]) r = r ^ p;
            p = xt(p);
        end
        return r;
    endfunction

    // State layout: column c is bits 127-32c down to 96-32c; row r of a column is bits 31-8r down to 24-8r.
    function automatic logic [7:0] sb_at(input logic [127:0] s, input int r, input int c);
        return s[127 - 32 * c - 8 * r -: 8];
    endfunction
    function automatic logic [127:0] sub_shift(input logic [127:0] s);   // SubBytes then ShiftRows
        logic [127:0] o;
        for (int c = 0; c < 4; c++)
            for (int r = 0; r < 4; r++)
                o[127 - 32 * c - 8 * r -: 8] = sbox(sb_at(s, r, (c + r) % 4));
        return o;
    endfunction
    function automatic logic [127:0] inv_shift_sub(input logic [127:0] s);  // InvShiftRows then InvSubBytes
        logic [127:0] o;
        for (int c = 0; c < 4; c++)
            for (int r = 0; r < 4; r++)
                o[127 - 32 * c - 8 * r -: 8] = isbox(sb_at(s, r, (c + 4 - r) % 4));
        return o;
    endfunction
    function automatic logic [127:0] mix(input logic [127:0] s);
        logic [127:0] o;
        logic [7:0] a0, a1, a2, a3;
        for (int c = 0; c < 4; c++) begin
            a0 = sb_at(s, 0, c);  a1 = sb_at(s, 1, c);  a2 = sb_at(s, 2, c);  a3 = sb_at(s, 3, c);
            o[127 - 32 * c -: 32] = {gm(a0, 2) ^ gm(a1, 3) ^ a2 ^ a3,
                                     a0 ^ gm(a1, 2) ^ gm(a2, 3) ^ a3,
                                     a0 ^ a1 ^ gm(a2, 2) ^ gm(a3, 3),
                                     gm(a0, 3) ^ a1 ^ a2 ^ gm(a3, 2)};
        end
        return o;
    endfunction
    function automatic logic [127:0] inv_mix(input logic [127:0] s);
        logic [127:0] o;
        logic [7:0] a0, a1, a2, a3;
        for (int c = 0; c < 4; c++) begin
            a0 = sb_at(s, 0, c);  a1 = sb_at(s, 1, c);  a2 = sb_at(s, 2, c);  a3 = sb_at(s, 3, c);
            o[127 - 32 * c -: 32] = {gm(a0, 14) ^ gm(a1, 11) ^ gm(a2, 13) ^ gm(a3, 9),
                                     gm(a0, 9) ^ gm(a1, 14) ^ gm(a2, 11) ^ gm(a3, 13),
                                     gm(a0, 13) ^ gm(a1, 9) ^ gm(a2, 14) ^ gm(a3, 11),
                                     gm(a0, 11) ^ gm(a1, 13) ^ gm(a2, 9) ^ gm(a3, 14)};
        end
        return o;
    endfunction
    function automatic logic [31:0] sub_word(input logic [31:0] w);
        return {sbox(w[31:24]), sbox(w[23:16]), sbox(w[15:8]), sbox(w[7:0])};
    endfunction

    // Round key for round r as a 128-bit value.
    function automatic logic [127:0] rkey(input logic [3:0] r);
        return {rk[4 * r], rk[4 * r + 1], rk[4 * r + 2], rk[4 * r + 3]};
    endfunction

    logic [31:0] prev, temp;
    always @(*) begin
        prev = rk[wi - 6'd1];
        if (wj == 0)
            temp = sub_word({prev[23:0], prev[31:24]}) ^ {rcon, 24'd0};
        else if (nk == 4'd8 && wj == 3'd4)
            temp = sub_word(prev);
        else
            temp = prev;
    end

    assign key_ready = state == IDLE && !out_valid;
    assign in_ready  = state == IDLE && !out_valid;

    always_ff @(posedge clk) begin
        if (rst) begin
            state     <= IDLE;
            out_valid <= 1'b0;
        end else begin
            if (out_valid && out_ready)
                out_valid <= 1'b0;
            case (state)
                IDLE: begin
                    if (key_valid && key_ready) begin
                        nk <= key_len == 2'd0 ? 4'd4 : key_len == 2'd1 ? 4'd6 : 4'd8;
                        nr <= key_len == 2'd0 ? 4'd10 : key_len == 2'd1 ? 4'd12 : 4'd14;
                        for (int i = 0; i < 8; i++)
                            rk[i] <= key[255 - 32 * i -: 32];
                        wi    <= key_len == 2'd0 ? 6'd4 : key_len == 2'd1 ? 6'd6 : 6'd8;
                        wj    <= 3'd0;
                        rcon  <= 8'h01;
                        state <= EXPAND;
                    end else if (in_valid && in_ready) begin
                        round <= 4'd1;
                        if (in_decrypt) begin
                            st    <= in_block ^ rkey(nr);
                            state <= DEC;
                        end else begin
                            st    <= in_block ^ rkey(4'd0);
                            state <= ENC;
                        end
                    end
                end
                EXPAND: begin
                    rk[wi] <= rk[wi - {2'd0, nk}] ^ temp;
                    if (wj == 3'(nk - 4'd1)) begin
                        wj <= 3'd0;
                        rcon <= xt(rcon);
                    end else begin
                        wj <= wj + 3'd1;
                    end
                    if (wi == 6'(4 * nr + 3))
                        state <= IDLE;
                    wi <= wi + 6'd1;
                end
                ENC: begin
                    if (round == nr) begin
                        out_block <= sub_shift(st) ^ rkey(round);
                        out_valid <= 1'b1;
                        state     <= IDLE;
                    end else begin
                        st    <= mix(sub_shift(st)) ^ rkey(round);
                        round <= round + 4'd1;
                    end
                end
                DEC: begin
                    if (round == nr) begin
                        out_block <= inv_shift_sub(st) ^ rkey(4'd0);
                        out_valid <= 1'b1;
                        state     <= IDLE;
                    end else begin
                        st    <= inv_mix(inv_shift_sub(st) ^ rkey(nr - round));
                        round <= round + 4'd1;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
