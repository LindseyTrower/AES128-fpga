module aes_round32(
    input logic [31:0] col_in,
    input logic [31:0] round_key_word,
    input logic is_last_round,
    output logic [31:0] col_out
);

    logic [31:0] sub_bytes_out;
    logic [31:0] mix_col_out;
    logic [31:0] mix_col_mux_out;

    // Step 1: SubBytes
    aes_subword u_subbytes(
        .in(col_in),
        .out(sub_bytes_out)
    );

    // Step 2: ShiftRows is done in the core

    // Step 3: MixColumns (one column)
    aes_mixcolumn32 u_mixcolumn(
        .in(sub_bytes_out),
        .out(mix_col_out)
    );

    // MixColumns is skipped in the last round
    assign mix_col_mux_out = is_last_round ? sub_bytes_out : mix_col_out;

    // Step 4: AddRoundKey with one word of the round key
    assign col_out = mix_col_mux_out ^ round_key_word;
endmodule
