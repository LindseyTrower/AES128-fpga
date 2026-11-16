# Documentation for the shared AES core (128-bits)

## 1. S-box
The code for the S-box module has the following layout:

```systemverilog
module aes_sbox(
    input logic [7:0] in,
    output logic [7:0] out
);
   
    logic [7:0] sbox [0:255];

    initial begin           
        sbox[8'h00] = 8'h63; sbox[8'h01] = 8'h7c; sbox[8'h02] = 8'h77; sbox[8'h03] = 8'h7b;
        // ...
        // ...
        // ...
    end
endmodule
```
The S-box module takes an 8-bit input. The input is considered an element of the Galois field GF(2^8) definied modulo the irreducible polynomial x^8 + x^4 + x^3 + x + 1. The first step is the computation of the multiplicative inverse of the input in this field (with 0 mapped to 0). After this, this inverse is multiplied by a constant 8×8 binary matrix over GF(2^8) (affine transformation). In the last step it is XORed with the constant 0x63 (which is written as a bit-vector in NIST FIPS 197).
Instead of performing all of these operations each time the S-box is required, a look-up table (LUT) is used. In this case the LUT is called sbox which storesa 256 elements of 8-bit.
To save time on writing all of these 256 values an LLM, namely Gemini, was used to speed up the process. The values were found in table 4 of the NIST FIPS 197 (Advanced Encryption Standard) document.
An alternative to writing all of these values out, is a text file from which the values can be uploaded using $readmemh("sbox.hex", sbox).


## 2. SubBytes
The code for the SubBytes module is the following:

```systemverilog
// This is the first step of a round of AES,SubBytes
module aes_subbytes(
    input logic [127:0] in,
    output logic [127:0] out
);    
    genvar i;                                               
    generate                                                
        for (i = 0; i < 16; i = i + 1) begin : sbox_gen     // You create 16 copies of your S-box
            aes_sbox u_sbox (                               // You slice the 128-bit input into 16 bytes and do S-Box for each of the bytes
                .in(in[127 - i*8 : 120 - i*8]),
                .out(out[127 - i*8 : 120 - i*8])
            );
        end
    endgenerate
endmodule
```
The SubBytes module takes a 128-bit state as input. This input is split up into 16 bytes. The Sbox is computed for each one of the 16 bytes. The module uses a generate loop and creates 16 separate S-box instances that operate in parallel, one per state byte.
The expression [(127 - i*8) -: 8] means that it selects the bits starting from 127 - 8*i and continues downwards until there are 8 bits. For example, for i=0 this would be [127:120], for i=1 this would be [119:112], etc. This can also be written as [127 - i*8 : 120 - i*8], [(120 - i*8) +: 8] or [(15 - i)*8 +: 8], all of these notations are equivalent.

Note: The original notation inside the loop was [(127 - i*8) -: 8], seeing as this is a bit more confusing than [127 - i*8 : 120 - i*8] it was changed.


## 3. Shiftrows
The code for the ShiftRows module is the following:

```systemverilog
/*  The second step of a round of AES is ShiftRows
    The 16 bytes of the AES state are arranged as a 4x4 matrix of bytes, then the following operations are done: 
    Row 0: no shift, Row 1: shift left by 1, Row 2: shift left by  2, Row 3: shift left by 3.
*/
module aes_shiftrows(
    input logic [127:0] in,
    output logic [127:0] out
);
    assign out = {
        in[127:120], in[87:80], in[47:40], in[7:0],     // Column 0: bytes  0, 5, 10, 15
        in[95:88], in[55:48], in[15:8], in[103:96],     // Column 1: bytes  4, 9, 14, 3
        in[63:56], in[23:16], in[111:104], in[71:64],   // Column 2: bytes  8, 13, 2, 7
        in[31:24], in[119:112], in[79:72], in[39:32]    // Column 3: bytes  12, 1, 6, 11
    };
endmodule
```
The ShiftRows module uses the 16-byte state as its input. These bytes are organized in a 4×4 matrix, which is filled column-wise, as depicted in table 1. Each row is then rotated cyclically to the left according to its the row number. This means row 0 stays in place, row 1 is shifted left by 1 position, etc.
The tables below show where each byte is placed after the ShiftRows routine:

| | col 0 | col 1 | col 2 | col 3 |
|---|---|---|---|---|
| **row 0** | $s_{0,0}$ = byte 0 | $s_{0,1}$ = byte 4 | $s_{0,2}$ = byte 8 | $s_{0,3}$ = byte 12 |
| **row 1** | $s_{1,0}$ = byte 1 | $s_{1,1}$ = byte 5 | $s_{1,2}$ = byte 9 | $s_{1,3}$ = byte 13 |
| **row 2** | $s_{2,0}$ = byte 2 | $s_{2,1}$ = byte 6 | $s_{2,2}$ = byte 10 | $s_{2,3}$ = byte 14 |
| **row 3** | $s_{3,0}$ = byte 3 | $s_{3,1}$ = byte 7 | $s_{3,2}$ = byte 11 | $s_{3,3}$ = byte 15 |
Table 1: Before the ShiftRows

| | col 0 | col 1 | col 2 | col 3 |
|---|---|---|---|---|
| **row 0** | $s_{0,0}$ = byte 0 | $s_{0,1}$ = byte 4 | $s_{0,2}$ = byte 8 | $s_{0,3}$ = byte 12 |
| **row 1** | $s_{1,0}$ = byte 5 | $s_{1,1}$ = byte 9 | $s_{1,2}$ = byte 13 | $s_{1,3}$ = byte 1 |
| **row 2** | $s_{2,0}$ = byte 10 | $s_{2,1}$ = byte 14 | $s_{2,2}$ = byte 2 | $s_{2,3}$ = byte 6 |
| **row 3** | $s_{3,0}$ = byte 15 | $s_{3,1}$ = byte 3 | $s_{3,2}$ = byte 7 | $s_{3,3}$ = byte 11 |
Table 2: After ShiftRows


## 4. MixColumns
The code for the MixColumns module is the following:

```systemverilog
// The third step is MixColumns
module aes_mixcolumns(
    input logic [127:0] in,
    output logic [127:0] out
);
    /*  Helper function for Galois Field multiplication by 2 (xtime)
        In the Galois Field GF(2^8) modulo the polynomial x^8 + x^4 + x^3 + x + 1 multiplying by x is equivalent to multiplying by 2
        the conditional checks the Most Significant Bit (MSB) using a bitwise AND with 8'h80 (10000000b)
        (This gives a nonzero if the MSB is 1 and gives a zero if the MSB is 0 and then does the correct shift)
    
        XOR'ing with the 8'h1b is equivalent to doing modulo the irreducible polynomial
        x^8 + x^4 + x^3 + x + 1
    */
    function [7:0] xtime(input [7:0] b);
        xtime = (b & 8'b10000000) ? ((b << 1) ^ 8'h1b) : (b << 1);    
    endfunction

    /*  Helper function for mixing a 32-bit column word
        The matrix that is used in MixColumns is the following:
        [ 02 , 03 , 01 , 01 ]
        [ 01 , 02 , 03 , 01 ]
        [ 01 , 01 , 02 , 03 ]
        [ 03 , 01 , 01 , 02 ]
        
        The function uses the fact that multiplying by a number such as 1,2 or 3
        can be boiled down to certain bitwise operations:
        - Multiplying by 1 is equivalent to doing nothing (leaving the byte as is)
        - Multiplying by 2 is equivalent to using the xtime() function
        - Multiplying by 3 is equivalent to XOR'ing the byte with the xtime of the byte, cause 3 = 2 + 1 and addition in GF(2^8) is XOR
    */
    function [31:0] mix_column_word(input [31:0] col);
        logic [7:0] b0, b1, b2, b3;
        begin
            b0 = col[31:24];
            b1 = col[23:16];
            b2 = col[15:8];
            b3 = col[7:0];

            mix_column_word = {
                xtime(b0) ^ (xtime(b1) ^ b1) ^ b2 ^ b3, 
                b0 ^ xtime(b1) ^ (xtime(b2) ^ b2) ^ b3, 
                b0 ^ b1 ^ xtime(b2) ^ (xtime(b3) ^ b3),    
                (xtime(b0) ^ b0) ^ b1 ^ b2 ^ xtime(b3)      
            };
        end
    endfunction

    // Apply the function to all 4 columns
    assign out = {
        mix_column_word(in[127:96]),
        mix_column_word(in[95:64]),    
        mix_column_word(in[63:32]),
        mix_column_word(in[31:0])
    };
endmodule
```
In the MixColumns module each of the four columns of the state is treated as a vector of four bytes. This vector is multiplied with a fixed 4×4 matrix over GF(2^8). The matrix only has 1, 2 or 3. The multiplication with 2 is done using the xtime function. This function shifts the byte left by one and is then XORed with 0x1B if the MSB was set to 1. This is the equivalent to taking the result reduced modulo (x^8 + x^4 + x^3 + x + 1).
Note: This is not done in the last round of AES (why? idk)
The matrix that is used for MixColumns is given below:

$$
\begin{bmatrix}
02 & 03 & 01 & 01 \\
01 & 02 & 03 & 01 \\
01 & 01 & 02 & 03 \\
03 & 01 & 01 & 02
\end{bmatrix}
$$


## 5. AddRoundkey
The code for the AddRoundkey module is the following:

```systemverilog
// The final step in a round is AddRoundKey 
module aes_addroundkey(
    input logic [127:0] in,
    input logic [127:0] round_key,
    output logic [127:0] out
);
    assign out = in ^ round_key;        // XORs the 128-bit state with a 128-bit round key.
endmodule
```
The AddRoundKey module does a bitwise XOR of the 128-bit state with the 128-bit round key. This is the only step of AES that uses the key. This step is applied once before the first round, using the original key (masterkey). This is written inside the core. This is also the last step of each round. Herefore the round key derived from the KeyExpansion module is used. For more details, see [Step 6](#6-keyexpansion).


## 6. KeyExpansion
The code for the KeyExpansion module is the following:

```systemverilog
module key_expansion(
    input logic [127:0] key_in,             // The current round key, which for the first iteration is the master key
    input logic [3:0] round,                // The current round, ranging from 1 to 10 which is used for R_con (a round constant)
    output logic [127:0] key_out            // The output is the newly generated round key
);
    logic [31:0] w0, w1, w2, w3;
    
    assign w0 = key_in[127:96];             // For the key expansion NIST FIPS 197 tells you to divide your 128-bit input into 4   
    assign w1 = key_in[95:64];              // 32-bit words
    assign w2 = key_in[63:32];
    assign w3 = key_in[31:0];

    logic [31:0] temp;
    logic [31:0] rcon_val;
    logic [31:0] sub_word_out;
    logic [31:0] w0_next, w1_next, w2_next, w3_next;

    assign temp = {w3[23:0], w3[31:24]};    // RotWord, you rotate, so the first byte gets placed last

    // Passes each of the 4 bytes of the rotated word through four parallel instances of your aes_sbox module.
    // This introduces non-linearity into the key schedule
    aes_sbox sbox0(.in(temp[31:24]), .out(sub_word_out[31:24]));
    aes_sbox sbox1(.in(temp[23:16]), .out(sub_word_out[23:16]));   
    aes_sbox sbox2(.in(temp[15:8]), .out(sub_word_out[15:8]));
    aes_sbox sbox3(.in(temp[7:0]), .out(sub_word_out[7:0]));

    assign rcon_val = get_rcon(round);                      // This uses the function at the bottom of the module to get the round constant
                                                            // These can be found in the AES-documentation (NIST FIPS 197)
                                            
    assign w0_next = w0 ^ (sub_word_out ^ rcon_val);        // The round constants is XORed into the calculation.
          
    assign w1_next = w1 ^ w0_next;                          // Each new word is the word at the same position in the current key XORed with the 
    assign w2_next = w2 ^ w1_next;                          // previous word of the new key (w1_next = w1 ^ w0_next)
    assign w3_next = w3 ^ w2_next;

    assign key_out = {w0_next, w1_next, w2_next, w3_next};  // key_out is the concatenation of the 4 words

    function [31:0] get_rcon(input [3:0] r);                // This function is used to find the round constant in a specific round 
        case (r)                                            // It gets a 4-bit input, i.e. the number of the round and outputs the constant
            4'd1: get_rcon = 32'h01000000;                  // via a case statement
            4'd2: get_rcon = 32'h02000000;
            4'd3: get_rcon = 32'h04000000;
            4'd4: get_rcon = 32'h08000000;
            4'd5: get_rcon = 32'h10000000;
            4'd6: get_rcon = 32'h20000000;
            4'd7: get_rcon = 32'h40000000;
            4'd8: get_rcon = 32'h80000000;
            4'd9: get_rcon = 32'h1b000000;
            4'd10: get_rcon = 32'h36000000;
            default: get_rcon = 32'h00000000;
        endcase
    endfunction

endmodule
```
The key expansion module derives the 11 round keys, which will be used by the core, from the 128-bit master key. The key_expansion module performs one step of this schedule: from the current round key and the round number it computes the next round key. The 128-bit key is split into four 32-bit words w0, w1, w2 and w3. The word w3 is rotated left by one byte, this is known as RotWord. Each of the 4 bytes is then replaced by the SBox. This introduces non-linearity into the key schedule. The result is then XORed with the round constant Rcon and the first word w0. Each of the remaining three words is XORed with the word at the same position in the old key and the previous word of the new key. The round constants are the successive powers of x in GF(2^8), from 0x01 up to 0x36.

## 7. AES-Round
The code for 1 round of AES is the following:

```systemverilog
// This is the top level module for a round of AES
module aes_round(
    input logic [127:0] state_in,        // This is the current datablock
    input logic [127:0] round_key,       // This is the key, which is updated each round via the KEYEXPANSION
    input logic is_last_round,           // High on round 10, because MixColumns needs to be skipped in the last round
    output logic [127:0] state_out       // This is the trasnformed datablock which gets outputted 
);
    
    logic [127:0] sub_bytes_out;         // These are used as temporarty outputs after each of the steps
    logic [127:0] shift_rows_out;
    logic [127:0] mix_cols_out;
    logic [127:0] mix_cols_mux_out;

    // Step 1: SubBytes
    aes_subbytes u_subbytes(
        .in(state_in),
        .out(sub_bytes_out)
    );

    // Step 2: ShiftRows
    aes_shiftrows u_shiftrows(
        .in(sub_bytes_out),
        .out(shift_rows_out)
    );

    // Step 3: MixColumns
    aes_mixcolumns u_mixcolumns(
        .in(shift_rows_out),
        .out(mix_cols_out)
    );

    // A conditional is used to check if we are at the last round, because in the last round MicColumns is skipped
    assign mix_cols_mux_out = is_last_round ? shift_rows_out : mix_cols_out;

    // Step 4: AddRoundKey
    aes_addroundkey u_addroundkey(
        .in(mix_cols_mux_out),
        .round_key(round_key),
        .out(state_out)
    );

endmodule
```
The aes_round module combines SubBytes, ShiftRows, MixColumns and AddRoundKey for one round of AES. In the final round MixColumns is skipped, which is implemented with a 128-bit multiplexer controlled by the is_last_round flag.


## 8. AES core
The code for the AES core is the following:

```systemverilog
/* 
Topmodule aes128_core:
    input logic clk:
        - This is the system clock signal
        - This drives the sequential logic and state transitions of the core on
          every rising edge (of the clock (posedge))
    input logic rst:
        - This is an active high reset (asynchronous)
        - This is used to return the core back to its initial/idle state
    input logic start:
        - Pulse high to begin encryption so a new 10-round of AES commences
    input logic [127:0] key:
        - This is the 128 bit master key which gets expanded into roundkeys by the 
          key expansion module
    input logic [127:0] data_in:
        - This is just your input data
    output logic [127:0] data_out:
        - This is your data after the encryption sequence has finished
    output logic done:
        - This goes high when the encryption is complete, the data is ready on
          data_out      
*/

module aes128_core (
    input logic clk,
    input logic rst,
    input logic start,
    input logic [127:0] key,
    input logic [127:0] data_in,
    output logic [127:0] data_out,
    output logic done
);

    // FSM States
    localparam IDLE = 2'b01;
    localparam ROUND = 2'b10;
    localparam DONE = 2'b11;

    // Current state and next state of the FSM    
    logic [1:0] state, next_state;

    // Internal registers and controls
    logic [3:0] round_cnt;
    logic [127:0] aes_block; // Stores the 128-bit data block being encrypted
    logic [127:0] current_key;
    logic [127:0] ciphertext_reg;
    logic done_reg;

    logic [127:0] round_key;
    logic [127:0] round_output;
    logic is_last;

    // Instantiate Key Expansion Module
    key_expansion u_key_exp(
        .key_in(current_key),
        .round(round_cnt),
        .key_out(round_key)
    );

    // Instantiate Single Round Datapath Module
    aes_round u_aes_round(
        .state_in(aes_block),
        .round_key(round_key),
        .is_last_round(is_last),
        .state_out(round_output)
    );

    // Assert last round flag when counter reaches round 10
    assign is_last = (round_cnt == 4'd10);
    assign data_out = ciphertext_reg;
    assign done = done_reg;

    // FSM Sequential Logic (Registers & Counters)
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            round_cnt <= 4'd1;
            aes_block <= 128'h0;
            current_key <= 128'h0;
            ciphertext_reg <= 128'h0;
            done_reg <= 1'b0;
        end else begin
            state <= next_state;

            case (state)
                IDLE: begin
                    done_reg <= 1'b0;
                    if (start) begin
                        // Initial Round 0: AddRoundKey of the plaintext with master key
                        // This avoids needing to make multiple multiplexers in AES round to bypass everything except AddRoundKey
                        aes_block <= data_in ^ key;
                        current_key <= key;
                        round_cnt <= 4'd1;
                    end
                end

                ROUND: begin
                    aes_block <= round_output;
                    current_key <= round_key;
                    // Only increment round count if we haven't hit 10 yet
                    if (round_cnt < 4'd10) begin
                        round_cnt <= round_cnt + 4'd1;
                    end
                end

                DONE: begin
                    ciphertext_reg <= aes_block;
                    done_reg <= 1'b1;
                end
            endcase
        end
    end

    // FSM Combinational Next-State Logic
    always_comb begin
        next_state = state;
        case (state)
            IDLE: begin
                if (start) begin
                    next_state = ROUND;
                end
            end

            ROUND: begin
                // Transition to DONE during the cycle in which round 10 is computed
                if (round_cnt == 4'd10) begin
                    next_state = DONE;
                end
            end

            DONE: begin
                next_state = IDLE;
            end

            default: next_state = IDLE;
        endcase
    end

endmodule

// Done goes high 12 cycles after start goes high:
// 1. 1 cycle is used to load the data and key
// 2. 10 rounds of AES are performed
// 3. The last cycle is used to output the ciphertext.
```
The aes128_core module is the top level of the AES-128 encryption. This core uses an iterative architecture, this means that a single instance of aes_round and key_expansion are reused for all ten rounds. So per clock cycle only 1 round is computed. An FSM with three states is used to control the process.
The first state of the FSM is IDLE. Here the core waits for the start pulse. When this arrives, the plaintext is XORed with the master key which is then stored and the round counter is set to 1.
The second state of the FSM is ROUND. Here the key expansion module derives the round key and the aes_round module does 1 round. The new data and key are stored in registers while the counter increments. When round hits 10 the FSM then moves to DONE.
The final state of the FSM is DONE. Here the result is copied into an output register and the done output is set to 1.
The design has an active-high asynchronous reset. 
The iterative approach reduces hardware resource usage by reusing a single AES round and key expansion module across all 10 rounds. This requires ten clock cycles for the actual encryption. Extra cycles are also needed for the initial AddRoundKey operation and the completion of the FSM.

The core has been verified against a NIST test-vector, namely NIST SP 800-38A, Appendix F.1.1.