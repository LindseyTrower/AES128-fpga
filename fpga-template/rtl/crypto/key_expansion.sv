module key_expansion(
    input logic [127:0] key_in,             // The current round key, which for the first iteration is the master key
    input logic [3:0] round,                // The current round, ranging from 1 to 10 which is used for R_con (a round constant)
    output logic [127:0] key_out
);

    logic [31:0] w0, w1, w2, w3;
    
    assign w0 = key_in[127:96];
    assign w1 = key_in[95:64];
    assign w2 = key_in[63:32];
    assign w3 = key_in[31:0];

    logic [31:0] temp;
    logic [31:0] rcon_val;
    logic [31:0] sub_word_out;
    logic [31:0] w0_next, w1_next, w2_next, w3_next;

    assign temp = {w3[23:0], w3[31:24]};    // RotWord, you rotate, so the first byte gets placed last

    // The four bytes of temp are passed through the S-box to produce sub_word_out
    aes_sbox sbox0(.in(temp[31:24]), .out(sub_word_out[31:24]));
    aes_sbox sbox1(.in(temp[23:16]), .out(sub_word_out[23:16]));   
    aes_sbox sbox2(.in(temp[15:8]), .out(sub_word_out[15:8]));
    aes_sbox sbox3(.in(temp[7:0]), .out(sub_word_out[7:0]));

    // Get the round constant
    assign rcon_val = get_rcon(round);

    // Get the next round key                                  
    assign w0_next = w0 ^ (sub_word_out ^ rcon_val);
    assign w1_next = w1 ^ w0_next;
    assign w2_next = w2 ^ w1_next;
    assign w3_next = w3 ^ w2_next;
    assign key_out = {w0_next, w1_next, w2_next, w3_next};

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