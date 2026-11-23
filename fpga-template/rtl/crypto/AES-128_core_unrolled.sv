module aes128_core_unrolled (
    input logic clk,
    input logic rst,                // Active high reset (asynchronous)
    input logic start,
    input logic [127:0] key,
    input logic [127:0] data_in,
    output logic [127:0] data_out,
    output logic done
);

    // Internal registers
    logic busy;
    logic [127:0] aes_block;
    logic [127:0] master_key;
    logic [127:0] ciphertext_reg;
    logic done_reg;

    // Index r holds the state and round key after round r
    logic [127:0] round_output [0:10];
    logic [127:0] round_key [0:10];

    assign round_output[0] = aes_block;
    assign round_key[0] = master_key;

    genvar r;
    generate
        for (r = 1; r <= 10; r++) begin : round
            localparam logic [3:0] ROUND_NUM = r;

            key_expansion u_key_exp(
                .key_in(round_key[r-1]),
                .round(ROUND_NUM),
                .key_out(round_key[r])
            );

            aes_round u_aes_round(
                .state_in(round_output[r-1]),
                .round_key(round_key[r]),
                .is_last_round(r == 10),
                .state_out(round_output[r])
            );
        end
    endgenerate

    assign data_out = ciphertext_reg;
    assign done = done_reg;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            busy <= 1'b0;
            aes_block <= 128'h0;
            master_key <= 128'h0;
            ciphertext_reg <= 128'h0;
            done_reg <= 1'b0;
        end else begin
            done_reg <= 1'b0;

            if (busy) begin
                ciphertext_reg <= round_output[10];
                done_reg <= 1'b1;
                busy <= 1'b0;
            end else if (start) begin
                // Initial Round 0: AddRoundKey of the plaintext with master key
                aes_block <= data_in ^ key;
                master_key <= key;
                busy <= 1'b1;
            end
        end
    end

endmodule

// Done goes high 2 cycles after start goes high:
// 1. 1 cycle is used to load the data and key
// 2. All 10 rounds are done in 1 cycle