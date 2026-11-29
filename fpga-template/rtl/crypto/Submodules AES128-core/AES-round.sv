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
// Reden kennen wrm het efficienter is om nog steeds mixcolumns te berekenen