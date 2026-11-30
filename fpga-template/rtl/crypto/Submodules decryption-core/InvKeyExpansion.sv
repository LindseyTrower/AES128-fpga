module invkey_expansion(
    input  logic [127:0] key_in,
    input  logic [3:0] round,
    output logic [127:0] key_out
);
    logic [31:0] w0, w1, w2, w3;
    logic [31:0] p0, p1, p2, p3;
    logic [31:0] temp, sub_word_out;

    assign {w0, w1, w2, w3} = key_in;

    assign p3 = w3 ^ w2;
    assign p2 = w2 ^ w1;
    assign p1 = w1 ^ w0;
    assign temp = {p3[23:0], p3[31:24]};

    aes_sbox s0(.in(temp[31:24]), .out(sub_word_out[31:24]));
    aes_sbox s1(.in(temp[23:16]), .out(sub_word_out[23:16]));
    aes_sbox s2(.in(temp[15:8]), .out(sub_word_out[15:8]));
    aes_sbox s3(.in(temp[7:0]), .out(sub_word_out[7:0]));

    assign p0 = w0 ^ sub_word_out ^ get_rcon(round);
    assign key_out = {p0, p1, p2, p3};

    function [31:0] get_rcon(input [3:0] r);                // This function is used to find the round constant in a specific round 
        case (r)
            4'd1: get_rcon = 32'h01000000;
            4'd2: get_rcon = 32'h02000000;
            4'd3: get_rcon = 32'h04000000;
            4'd4: get_rcon = 32'h08000000;
            4'd5: get_rcon = 32'h10000000;
            4'd6: get_rcon = 32'h20000000;
            4'd7: get_rcon = 32'h40000000;
            4'd8: get_rcon = 32'h80000000;
            4'd9: get_rcon = 32'h1b000000;
            4'd10: get_rcon = 32'h36000000;
            default: get_rcon = 32'h00000000;
        endcase
    endfunction

endmodule