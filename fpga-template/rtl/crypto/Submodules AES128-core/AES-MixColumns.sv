// The third step is MixColumns
module aes_mixcolumns(
    input logic [127:0] in,
    output logic [127:0] out
);
    //  Helper function for Galois Field multiplication by 2 (xtime)
    function [7:0] xtime(input [7:0] b);
        xtime = (b & 8'b10000000) ? ((b << 1) ^ 8'h1b) : (b << 1);    
    endfunction

    //  Helper function for mixing a 32-bit column word
    function [31:0] mix_column_word(input [31:0] col);
        logic [7:0] b0, b1, b2, b3;
        begin
            b0 = col[31:24];
            b1 = col[23:16];
            b2 = col[15:8];
            b3 = col[7:0];

            mix_column_word = {
                xtime(b0) ^ (xtime(b1) ^ b1) ^ b2 ^ b3, 
                b0 ^ xtime(b1) ^ (xtime(b2) ^ b2) ^ b3, 
                b0 ^ b1 ^ xtime(b2) ^ (xtime(b3) ^ b3),    
                (xtime(b0) ^ b0) ^ b1 ^ b2 ^ xtime(b3)      
            };
        end
    endfunction

    // Apply the function to all 4 columns
    assign out = {
        mix_column_word(in[127:96]),
        mix_column_word(in[95:64]),    
        mix_column_word(in[63:32]),
        mix_column_word(in[31:0])
    };
endmodule
