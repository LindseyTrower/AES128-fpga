// The final step in a round is AddRoundKey 
module aes_addroundkey(
    input logic [127:0] in,
    input logic [127:0] round_key,
    output logic [127:0] out
);
    assign out = in ^ round_key;        // XORs the 128-bit state with a 128-bit round key.
endmodule
