module invsubbytes(
    input logic [127:0] data_in,
    output logic [127:0] data_out
);
genvar i;
generate
    for(i; i<16; i++) begin: invsbox
        invsbox invsbox(
            .in(data_in[127 - i*8 -: 8]),
            .out(data_out[127 - i*8 -: 8])
        );
    end
endgenerate
endmodule