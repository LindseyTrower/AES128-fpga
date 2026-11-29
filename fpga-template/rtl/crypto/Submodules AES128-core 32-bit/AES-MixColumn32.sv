module aes_mixcolumn32(
    input logic [31:0] in,
    output logic [31:0] out
);
    //  Helper function for Galois Field multiplication by 2 (xtime)
    function [7:0] xtime(input [7:0] b);
        xtime = (b & 8'b10000000) ? ((b << 1) ^ 8'h1b) : (b << 1);
    endfunction

    logic [7:0] b0, b1, b2, b3;

    assign b0 = in[31:24];
    assign b1 = in[23:16];
    assign b2 = in[15:8];
    assign b3 = in[7:0];

    assign out = {
        xtime(b0) ^ (xtime(b1) ^ b1) ^ b2 ^ b3,
        b0 ^ xtime(b1) ^ (xtime(b2) ^ b2) ^ b3,
        b0 ^ b1 ^ xtime(b2) ^ (xtime(b3) ^ b3),
        (xtime(b0) ^ b0) ^ b1 ^ b2 ^ xtime(b3)
    };
endmodule
