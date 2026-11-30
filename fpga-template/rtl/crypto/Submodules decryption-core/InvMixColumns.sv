module invmixcolumns(
    input logic [127:0] in,
    output logic [127:0] out
);
    // Helper function for Galois Field multiplication by 2 (xtime)
    function [7:0] xtime(input [7:0] b);
        xtime = (b & 8'b10000000) ? ((b << 1) ^ 8'h1b) : (b << 1);
    endfunction

    function [7:0] mul9(input [7:0] b);
        mul9 = xtime(xtime(xtime(b))) ^ b;
    endfunction

    function [7:0] mulb(input [7:0] b);
        mulb = xtime(xtime(xtime(b))) ^ xtime(b) ^ b;
    endfunction

    function [7:0] muld(input [7:0] b);
        muld = xtime(xtime(xtime(b))) ^ xtime(xtime(b)) ^ b;
    endfunction

    function [7:0] mule(input [7:0] b);
        mule = xtime(xtime(xtime(b))) ^ xtime(xtime(b)) ^ xtime(b);
    endfunction

    // Helper function for inverse-mixing a 32-bit column word
    function [31:0] inv_mix_column_word(input [31:0] col);
        logic [7:0] b0, b1, b2, b3;
        begin
            b0 = col[31:24];
            b1 = col[23:16];
            b2 = col[15:8];
            b3 = col[7:0];

            inv_mix_column_word = {
                mule(b0) ^ mulb(b1) ^ muld(b2) ^ mul9(b3),
                mul9(b0) ^ mule(b1) ^ mulb(b2) ^ muld(b3),
                muld(b0) ^ mul9(b1) ^ mule(b2) ^ mulb(b3),
                mulb(b0) ^ muld(b1) ^ mul9(b2) ^ mule(b3)
            };
        end
    endfunction

    // Apply the function to all 4 columns
    assign out = {
        inv_mix_column_word(in[127:96]),
        inv_mix_column_word(in[95:64]),
        inv_mix_column_word(in[63:32]),
        inv_mix_column_word(in[31:0])
    };
endmodule