# Beetle7 - Crypto module

Authenticated decryption of waypoint messages on an Arty S7-50 FPGA, using AES-CMAC & AES-CTR.

## 1. Overview
The SWIPT module sends an encrypted waypoint message & a tag over UART to an Arty S7-50 FPGA. Then the Crypto module uses AES-CMAC to compute the expected tag and compares it with the received tag. If the tags don't match the message will be dropped. If the tags do match the message will be decrypted using AES-CTR. Finally the plaintext is forwarded to the ANC module (Pico 2) and they will determine the next shortest/quickest path.

## 2. Position in the project

![alt text](/Integration%20plan%20(LH)/SO&IP.drawio.png "Zoomed in SLD")

The flow of the data is as follows: UART_RX -> CMAC verification -> CTR decryption -> UART_TX

## 3. Modules

### 3.1 AES128

The core which will be used in the car is the 32-bit one, one column is computed per cycle.
- **FSM:** IDLE -> ROUND -> DONE

### 3.2 AES-CTR

AES-CTR is used for decryption.
- **FSM:** IDLE -> PROCESS -> WAIT_AES -> OUTPUT_DATA

### 3.3 AES-CMAC

AES-CMAC is used to verify authenticity and uses the following submodules:
- **SubKey:** derives K1 & K2 from L = AES_K(0^128)
- **MACBlockPrep:** XORing with K1 for a full last block or paddding and then XORing with K2 for an incomplete last block
- **MACGeneration:** CBC-MAC chain, which produces a tag
- **MACVerification:** compares computed tag with the received tag

## 4. Verification

The following testbenches were made to verify the correctness of code:

| Testbench | DUT | Vectors |
|---|---|---|
| `tb_aes128_core` | `aes128_core`, `aes128_core_unrolled`, `aes128_core_32bit` (chosen with `CORE`) | SP 800-38A F.1.1 |
| `tb_aes128_core_automatedvectors` | `aes128_core_32bit` | Generated with Python |
| `tb_key_expansion` | `key_expansion` | FIPS-197 A.1 |
| `tb_aes_decryption_core` | `aes128_decryption` | SP 800-38A F.1.2 |
| `tb_aes_ctr` | `aes_ctr` | SP 800-38A F.5.1 (multi-block) |
| `tb_aes_ctr_automatedvectors` | `aes_ctr` | Generated with Python |
| `tb_MACGeneration` | `MACGeneration` | SP 800-38B examples 1–4 |
| `tb_SubKey` | `SubKey` | Hand-made (MSB 0 and MSB 1) |
| `tb_MACBlockPrep` | `MACBlockPrep` | Hand-made (non-last, full and partial last block) |

## 5. AES architecture comparison 
| Architecture | LUTs | FFs | Fmax (MHz) | Cycles/block | Throughput (Mbit/s) |
|---|---|---|---|---|---|
| Iterative (128-bit) | 1320 | 329 | 189 | 12 | 2014 |
| Unrolled | 9448 | 386 | 20 | 2 | 1302 |
| 32-bit datapath | 674 | 404 | 222 | 42 | 678 |
 
**Chosen for the car:** 32-bit datapath, because it takes up the smallest area on the FPGA. A maximal throughput isn't needed because messages arrive only occasionally.