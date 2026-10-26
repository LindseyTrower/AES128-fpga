module aes_round (
    input  wire [127:0] state_in,       // This is the current datablock
    input  wire [127:0] round_key,      // This is the key, which is updated each round via the KEYEXPANSION
    input  wire is_last_round,          // High on round 10, because MixColumns needs to be skipped in the last round
    output wire [127:0] state_out       // This is the trasnformed datablock which gets outputted 
);
    
    wire [127:0] sub_bytes_out;         // These wires are used as temporarty outputs after each of the steps
    wire [127:0] shift_rows_out;
    wire [127:0] mix_cols_out;
    
    // This is the first step of a round of AES,SubBytes
    
    genvar i;                                               // A generate is the SystemVerilog equivalent of a for-loop in Pyhton or C
    generate                                                // the variable i is a compile time integer used in for the loop
        for (i = 0; i < 16; i = i + 1) begin : sbox_gen     // You creat 16 copies of your S-box
            aes_sbox u_sbox (                               // You slice the 128-bit input into 16 bytes and do S-Box for each of the bytes
                .in  (state_in[(127 - i*8) -: 8]),
                .out (sub_bytes_out[(127 - i*8) -: 8])
            );
        end
    endgenerate

    /*  The second step of a round of AES is ShiftRows
        The 16 bytes of the AES state are arranged as a 4x4 matrix of bytes, then the following operations are done: 
        Row 0: no shift, Row 1: shift left by 1, Row 2: shift left by  2, Row 3: shift left by 3.
    */
    assign shift_rows_out = {
        sub_bytes_out[127:120], sub_bytes_out[87:80], sub_bytes_out[47:40], sub_bytes_out[7:0],     
        sub_bytes_out[95:88], sub_bytes_out[55:48], sub_bytes_out[15:8], sub_bytes_out[103:96],  
        sub_bytes_out[63:56], sub_bytes_out[23:16], sub_bytes_out[111:104], sub_bytes_out[71:64],   
        sub_bytes_out[31:24], sub_bytes_out[119:112], sub_bytes_out[79:72], sub_bytes_out[39:32]    
    };
    
    // The third step is MixColumns
    assign mix_cols_out = is_last_round ? shift_rows_out : {    // Firstly a conditional is used to check if we are at the last round
        mix_column_word(shift_rows_out[127:96]),                // because this step is skipped in the last round
        mix_column_word(shift_rows_out[95:64]),     
        mix_column_word(shift_rows_out[63:32]),
        mix_column_word(shift_rows_out[31:0])
    };

    // The final step in a round is AddRoundKey 
    assign state_out = mix_cols_out ^ round_key;    // The only things that happens is that the output from MixColumns gets XORed with the roundkey


    /*  Helper function for Galois Field multiplication by 2 (xtime)
        In the Galois Field GF(2^8) multiplying by x is equivalent to multiplying by 2
        the conditional checks the Most Significant Bit (MSB) using a bitwise AND with 8'h80 (10000000b).    // This gives 1 if the MSB is 1 and gives 0 if the MSB is 0 and then does the correct shift
    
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
        - Multiplying by 3 is equivalent to XOR'ing the byte with the xtime of the byte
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

endmodule