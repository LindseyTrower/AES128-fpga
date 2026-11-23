// This is the first step of a round of AES,SubBytes
module aes_subbytes(
    input logic [127:0] in,
    output logic [127:0] out
);    
    genvar i;                                               
    generate                                                
        for (i = 0; i < 16; i = i + 1) begin : sbox_gen
            aes_sbox u_sbox(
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
    input logic [127:0] in,
    output logic [127:0] out
);
    assign out = {
        in[127:120], in[87:80], in[47:40], in[7:0],
        in[95:88], in[55:48], in[15:8], in[103:96],
        in[63:56], in[23:16], in[111:104], in[71:64],
        in[31:24], in[119:112], in[79:72], in[39:32]
    };
endmodule


// The third step is MixColumns
module aes_mixcolumns(
    input logic [127:0] in,
    output logic [127:0] out
);
    //  Helper function for Galois Field multiplication by 2 (xtime)
    function [7:0] xtime(input [7:0] b);
        xtime = (b & 8'b10000000) ? ((b << 1) ^ 8'h1b) : (b << 1);    
    endfunction

    //  Helper function for mixing a 32-bit column word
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


// The final step in a round is AddRoundKey 
module aes_addroundkey(
    input logic [127:0] in,
    input logic [127:0] round_key,
    output logic [127:0] out
);
    assign out = in ^ round_key;        // XORs the 128-bit state with a 128-bit round key.
endmodule

// This is the top level module for a round of AES
module aes_round(
    input logic [127:0] state_in,
    input logic [127:0] round_key,
    input logic is_last_round,
    output logic [127:0] state_out
);
    
    logic [127:0] sub_bytes_out;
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