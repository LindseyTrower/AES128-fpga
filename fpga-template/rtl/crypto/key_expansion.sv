module key_expansion(
    input logic [127:0] key_in,             // The current round key, which for the first iteration is the master key
    input logic [3:0] round,                // The current round, ranging from 1 to 10 which is used for R_con (a round constant)
    output logic [127:0] key_out            // The output is the newly generated round key
);

    logic [31:0] w0, w1, w2, w3;
    
    assign w0 = key_in[127:96];             // For the key expansion NIST FIPS 197 tells you to divide your 128-bit input into 4   
    assign w1 = key_in[95:64];              // 32-bit words
    assign w2 = key_in[63:32];
    assign w3 = key_in[31:0];

    logic [31:0] temp;
    logic [31:0] rcon_val;
    logic [31:0] sub_word_out;
    logic [31:0] w0_next, w1_next, w2_next, w3_next;

    assign temp = {w3[23:0], w3[31:24]};    // RotWord, you rotate, so the first byte gets placed last

    // Passes each of the 4 bytes of the rotated word through four parallel instances of your aes_sbox module.
    // This introduces non-linearity into the key schedule
    aes_sbox sbox0(.in(temp[31:24]), .out(sub_word_out[31:24]));
    aes_sbox sbox1(.in(temp[23:16]), .out(sub_word_out[23:16]));   
    aes_sbox sbox2(.in(temp[15:8]), .out(sub_word_out[15:8]));
    aes_sbox sbox3(.in(temp[7:0]), .out(sub_word_out[7:0]));

    assign rcon_val = get_rcon(round);                      // This uses the function at the bottom of the module to get the round constant
                                                            // These can be found in the AES-documentation (NIST FIPS 197)
                                            
    assign w0_next = w0 ^ (sub_word_out ^ rcon_val);        // The round constants is XORed into the calculation.
          
    assign w1_next = w1 ^ w0_next;                          // Each new word is the word at the same position in the current key XORed with the 
    assign w2_next = w2 ^ w1_next;                          // previous word of the new key (w1_next = w1 ^ w0_next)
    assign w3_next = w3 ^ w2_next;

    assign key_out = {w0_next, w1_next, w2_next, w3_next};  // key_out is the concatenation of the 4 words

    function [31:0] get_rcon(input [3:0] r);                // This function is used to find the round constant in a specific round 
        case (r)                                            // It gets a 4-bit input, i.e. the number of the round and outputs the constant
            4'd1: get_rcon = 32'h01000000;                  // via a case statement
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