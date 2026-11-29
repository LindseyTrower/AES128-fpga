module key_expansion32(
    input logic [127:0] key_words,
    input logic first_word,
    input logic [3:0] round,
    output logic [31:0] key_word_out        // w[i]
);

    logic [31:0] w_prev4;                   // w[i-4]
    logic [31:0] w_prev1;                   // w[i-1]
    logic [31:0] rot_word;
    logic [31:0] sub_word_out;
    logic [31:0] temp;

    assign w_prev4 = key_words[127:96];
    assign w_prev1 = key_words[31:0];

    assign rot_word = {w_prev1[23:0], w_prev1[31:24]};     // RotWord, you rotate, so the first byte gets placed last

    // The four bytes of rot_word are passed through the S-box
    aes_subword u_subword(
        .in(rot_word),
        .out(sub_word_out)
    );

    assign temp = first_word ? (sub_word_out ^ get_rcon(round)) : w_prev1;
    assign key_word_out = w_prev4 ^ temp;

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

// This is a really confusing module, definitlity needs another look at