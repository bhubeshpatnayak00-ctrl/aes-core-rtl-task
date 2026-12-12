# Reference

The state is held as four 32-bit columns with row 0 in the most significant byte. That matches the FIPS 197 byte order and the key-schedule word layout, so AddRoundKey is a plain 128-bit XOR with words 4r to 4r+3 of the schedule.

- **Key expansion** writes the key words, then computes one schedule word per cycle: up to 60 words for AES-256, inside the 80-cycle limit. A counter tracks the word index modulo Nk. Every Nk-th word gets RotWord, SubWord and the round constant. The round constant doubles in GF(2⁸) at each use, so it reaches `1B` and `36` for AES-128. AES-256 also applies SubWord, without rotation, when the index modulo 8 is 4.
- **Encryption** does one full round per cycle: SubBytes and ShiftRows, then MixColumns except in the last round, then AddRoundKey.
- **Decryption** runs the straightforward inverse cipher, one round per cycle. It starts with round key Nr, then InvShiftRows, InvSubBytes, AddRoundKey with round keys Nr−1 down to 1, and InvMixColumns. The final round has no InvMixColumns and uses round key 0.

The longest block takes Nr + 1 = 15 cycles. Keys and blocks are accepted only when the core is idle and the output register is empty, so a stalled result is never overwritten.

The S-box tables were generated from the GF(2⁸) inverse and affine map (`sbox[53] = ED`, as in FIPS 197). The expected results come from OpenSSL's AES through pyca/cryptography. That oracle reproduces the FIPS 197 Appendix C vectors for all three key sizes.

From the task root run `./tests/run.sh all ./solution`. This example's replacement directory contains the complete single-file candidate tree.
