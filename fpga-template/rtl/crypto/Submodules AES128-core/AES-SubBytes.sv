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
