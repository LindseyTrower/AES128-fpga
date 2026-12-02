module invround(
    input logic [127:0] data_in,
    input logic [127:0] round_key,
    input logic is_last_round,
    output logic [127:0] data_out
);
    logic [127:0] invsub_bytes_out;
    logic [127:0] invshift_rows_out;
    logic [127:0] addroundkey_out;
    logic [127:0] invmix_columns_out;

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

    // Step 3: InvAddRoundKey (the same as AddroundKey)
    aes_addroundkey u_invaddroundkey(
        .in(invshift_rows_out),
        .round_key(round_key),
        .out(addroundkey_out)
    );

    // Step 4: InvMixColumns
    invmixcolumns u_invmixcolumns(
        .in(addroundkey_out),
        .out(invmix_columns_out)
    );

    // A conditional is used to check if we are at the last round, because in the last round InvMicColumns is skipped
    assign data_out = is_last_round ? addroundkey_out : invmix_columns_out;
endmodule