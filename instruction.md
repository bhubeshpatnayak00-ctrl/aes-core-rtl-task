# AES core with key expansion

Implement `starter/src/aes_core.sv` without changing its ports. It encrypts and decrypts single 128-bit blocks with AES (FIPS 197) for 128-, 192- and 256-bit keys, and expands keys itself.

**Byte order.** Block byte i is `in_block[127-8i:120-8i]`, so byte 0 is the most significant. Byte i fills the state at row i mod 4 and column i div 4, as in FIPS 197. Output blocks use the same order. Key byte i is `key[255-8i:248-8i]`. A 128-bit key uses bytes 0 to 15, a 192-bit key bytes 0 to 23, and a 256-bit key bytes 0 to 31. `key_len` 0, 1 and 2 select 128, 192 and 256 bits.

**Handshakes.** Each interface transfers at a rising edge when its valid and ready are both high.

- A key transfer on `key_valid`/`key_ready` replaces the current key.
- A block transfer on `in_valid`/`in_ready` encrypts `in_block`, or decrypts it when `in_decrypt` is high. It uses the key most recently transferred before the block. The testbench always loads a key before the first block.
- Each block produces one result on `out_valid`/`out_ready`, in the order the blocks were accepted. Once `out_valid` is high, `out_valid` and `out_block` must stay unchanged until the result transfers.

**Timing**, measured while `out_ready` is held high:

- A block's result must be valid within 32 cycles after the block transfers.
- After any transfer, the core must accept the next key or block within 80 cycles.

Reset is synchronous and active high, and leaves `out_valid` low. Inputs are held stable while waiting for ready.

Submit synthesizable SystemVerilog in the specified file. Run `./tests/run.sh visible ./starter` from the task root with Icarus Verilog.
