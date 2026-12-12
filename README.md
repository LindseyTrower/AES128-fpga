# Beetle7 - Crypto module

Authenticated decryption of waypoint messages on an Arty S7-50 FPGA, using AES-CMAC & AES-CTR.

## 1. Overview
The SWIPT module sends an encrypted waypoint message & a tag over UART to an Arty S7-50 FPGA. Then the Crypto module uses AES-CMAC to compute the expected tag and compares it with the received tag. If the tags don't match the message will be dropped. If the tags do match the message will be decrypted using AES-CTR. Finally the plaintext is forwarded to the ANC module (Pico 2) and they will determine the next shortest/quickest path.

## 2. Position in the project

![alt text](/Integration%20plan%20(LH)/SO&IP.drawio.png "Zoomed in SLD")

The flow of the data is as follows: UART_RX -> CMAC verification -> CTR decryption -> UART_TX

## 3. Modules

### 3.1 AES128

The original core is iterative based, one round is computed per cycle.
- **FSM:** IDLE -> ROUND -> DONE

### 3.1 AES-CTR

AES-CTR is used for decryption.
- **FSM:** IDLE -> PROCESS -> WAIT_AES -> DONE

### 3.3 AES-CMAC

AES-CMAC is used to verify authenticity and uses the following submodules:
- **SubKey:** derives K1 & K2 from L = AES_K(0^128)
- **MACBlockPrep:** padding or XORing with K1 or K2 for the last block
- **MACGeneration:** CBC-MAC chain, which produces a tag
- **MACVerification:** compares computed tag with the received tag

## 4. Verification

The following testbenches were made to verify the correctness of code:

| Testbench | DUT | Vectors |
|---|---|---|
| `tb_aes128_core` | `aes128_core` | FIPS-197 C.1 & SP 800-38A F.1.1 |
| `tb_aes_ctr` | `aes_ctr` | SP 800-38A F.5.1 (multi-block) |
| `tb_MACGeneration` | `tb_MACGeneration` | SP 800-38B examples 1–4 |
| `automated_testvectors.py` | `aes128_core` & `aes_ctr` | Generated with Python |

## 5. AES architecture comparison 
| Architecture | LUTs | FFs | Fmax (MHz) | Cycles/block | Throughput (Mbit/s) |
|---|---|---|---|---|---|
| Iterative (128-bit) | 1320 | 329 | 189 | 12 | 2014 |
| Unrolled | 9448 | 386 | 20 | 2 | 1303 |
| 32-bit datapath | 674 | 404 | 222 | 42 | 678 |
 
**Chosen for the car:** 32-bit datapath, because it takes up the smallest area on the FPGA. A maximal throughput isn't needed because messages arrive only occasionally.