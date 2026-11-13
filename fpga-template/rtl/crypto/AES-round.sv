// This is the first step of a round of AES,SubBytes
module aes_subbytes(
    input wire [127:0] in,
    output wire [127:0] out
);    
    genvar i;                                               
    generate                                                // Elaboration-time loop index, creates no hardware itself
        for (i = 0; i < 16; i = i + 1) begin : sbox_gen     // You create 16 copies of your S-box
            aes_sbox u_sbox (                               // You slice the 128-bit input into 16 bytes and do S-Box for each of the bytes
                .in(in[127 - i*8 : 120 - i*8]),
                .out(out[127 - i*8 : 120 - i*8])
            );
        end
    endgenerate
endmodule


/*  The second step of a round of AES is ShiftRows
    The 16 bytes of the AES state are arranged as a 4x4 matrix of bytes, then the following operations are done: 
    Row 0: no shift, Row 1: shift left by 1, Row 2: shift left by  2, Row 3: shift left by 3.
*/
module aes_shiftrows(
    input wire [127:0] in,
    output wire [127:0] out
);
    assign out = {
        in[127:120], in[87:80], in[47:40], in[7:0],     // Column 0: bytes  0, 5, 10, 15
        in[95:88], in[55:48], in[15:8], in[103:96],     // Column 1: bytes  4, 9, 14, 3
        in[63:56], in[23:16], in[111:104], in[71:64],   // Column 2: bytes  8, 13, 2, 7
        in[31:24], in[119:112], in[79:72], in[39:32]    // Column 3: bytes  12, 1, 6, 11
    };
endmodule


// The third step is MixColumns
module aes_mixcolumns(
    input wire [127:0] in,
    output wire [127:0] out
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
        reg [7:0] b0, b1, b2, b3;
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


// The final step in a round is AddRoundKey 
module aes_addroundkey(
    input wire [127:0] in,
    input wire [127:0] round_key,
    output wire [127:0] out
);
    assign out = in ^ round_key;        // XORs the 128-bit state with a 128-bit round key.
endmodule

// This is the top level module for a round of AES
module aes_round(
    input wire [127:0] state_in,        // This is the current datablock
    input wire [127:0] round_key,       // This is the key, which is updated each round via the KEYEXPANSION
    input wire is_last_round,           // High on round 10, because MixColumns needs to be skipped in the last round
    output wire [127:0] state_out       // This is the trasnformed datablock which gets outputted 
);
    
    wire [127:0] sub_bytes_out;         // These wires are used as temporarty outputs after each of the steps
    wire [127:0] shift_rows_out;
    wire [127:0] mix_cols_out;
    wire [127:0] mix_cols_mux_out;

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

    // A conditional is used to check if we are at the last round, because this step is skipped in the last round
    assign mix_cols_mux_out = is_last_round ? shift_rows_out : mix_cols_out;

    // Step 4: AddRoundKey
    aes_addroundkey u_addroundkey(
        .in(mix_cols_mux_out),
        .round_key(round_key),
        .out(state_out)
    );

endmodule
