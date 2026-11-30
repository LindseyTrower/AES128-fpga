module invround(
    input logic [127:0] data_in,
    input logic [127:0] round_key,
    input logic is_last_round
    output logic [127:0] data_out
);
    logic [127:0] invsub_bytes_out;
    logic [127:0] invshift_rows_out;
    logic [127:0] invmix_cols_out;
    logic [127:0] invmix_cols_mux_out;

    // Step 1: InvSubBytes
    invsubbytes u_invsubbytes(
        .in(data_in),
        .out(invsub_bytes_out)
    );

    // Step 2: InvShiftRows
    invshiftrows u_invshiftrows(
        .in(invsub_bytes_out),
        .out(invshift_rows_out)
    );

    // Step 3: MixColumns
    invmixcolumns u_invmixcolumns(
        .in(invshift_rows_out),
        .out(invmix_cols_out)
    );

    // A conditional is used to check if we are at the last round, because in the last round MicColumns is skipped
    assign invmix_cols_mux_out = is_last_round ? invshift_rows_out : invmix_cols_out;

    // Step 4: InvAddRoundKey
    aes_addroundkey u_invaddroundkey(
        .in(invmix_cols_mux_out),
        .round_key(round_key),
        .out(data_out)
    );
endmodule