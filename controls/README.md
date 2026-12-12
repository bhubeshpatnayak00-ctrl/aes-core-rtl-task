# AES controls

Run `./tests/run.sh all <directory>` from the task root. Each directory below contains the full single-file tree. The visible cases only encrypt with one AES-128 key and never apply backpressure. Every control below passes them.

| Directory | Mistake | Hidden cases that catch it |
| --- | --- | --- |
| `solution` | — | All 7 hidden cases pass |
| `starter` | Echoes the input block | `visible/fips-128` |
| `controls/inv-shift-wrong-direction` | InvShiftRows rotates left like ShiftRows | Every decrypting case |
| `controls/inv-mix-swapped-coefficients` | InvMixColumns swaps the 11 and 13 coefficients | Every decrypting case |
| `controls/dec-key-after-inv-mix` | Decryption adds the round key after InvMixColumns instead of before | Every decrypting case |
| `controls/dec-keys-forward` | Decryption uses the round keys in encryption order | Every decrypting case |
| `controls/aes256-no-extra-subword` | AES-256 key expansion omits SubWord at index 4 mod 8 | `aes-256`, `fips-all-sizes`, `key-change`, `stress` |
| `controls/rotate-every-four-words` | RotWord, SubWord and the round constant are applied every 4 words, whatever Nk is | `aes-192`, `aes-256` and others |
| `controls/ten-rounds-always` | Every key size runs 10 rounds | `aes-192`, `aes-256` and others |
| `controls/key-reload-ignored` | Only the first key load takes effect | `key-change`, `fips-all-sizes`, `stress` |
| `controls/output-overwritten` | Accepts a new block while a result is still stalled and overwrites it | `backpressure`, `stress` |
