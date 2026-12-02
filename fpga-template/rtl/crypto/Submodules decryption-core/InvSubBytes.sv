module invsubbytes(
    input logic [127:0] in,
    output logic [127:0] out
);
    genvar i;
    generate
        for(i=0; i<16; i++) begin: invsbox
            invsbox invsbox(
                .in(in[127 - i*8 -: 8]),
                .out(out[127 - i*8 -: 8])
            );
        end
    endgenerate
endmodule