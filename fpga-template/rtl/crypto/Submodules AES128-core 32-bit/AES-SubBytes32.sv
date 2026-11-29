module aes_subword(
    input logic [31:0] in,
    output logic [31:0] out
);
    genvar i;
    generate
        for (i = 0; i < 4; i = i + 1) begin : sbox_gen
            aes_sbox u_sbox(
                .in(in[31 - i*8 : 24 - i*8]),
                .out(out[31 - i*8 : 24 - i*8])
            );
        end
    endgenerate
endmodule
