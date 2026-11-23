// AES-128 encryption core with a 32-bit datapath: one column of the state is processed per cycle.
module aes128_core_32bit (
    input logic clk,
    input logic rst,                // Active high reset (asynchronous)
    input logic start,
    input logic [127:0] key,
    input logic [127:0] data_in,
    output logic [127:0] data_out,
    output logic done
);

    // FSM States
    localparam IDLE = 2'b01;
    localparam ROUND = 2'b10;
    localparam DONE = 2'b11;

    // Current state and next state of the FSM
    logic [1:0] state, next_state;

    // Internal registers and controls
    logic [3:0] round_cnt;
    logic [1:0] col_cnt;
    logic [127:0] aes_block;
    logic [127:0] key_words;
    logic [127:0] ciphertext_reg;
    logic done_reg;

    logic [31:0] round_key_word;
    logic [31:0] column_out;
    logic [127:0] shifted_block;
    logic [127:0] shift_rows_out;
    logic [127:0] load_block;
    logic is_last_round;
    logic is_last_col;

    // Instantiate the Key Expansion Module
    key_expansion32 u_key_exp(
        .key_words(key_words),
        .first_word(col_cnt == 2'd0),
        .round(round_cnt),
        .key_word_out(round_key_word)
    );

    // Instantiate the 32-bit Round Datapath Module
    aes_round32 u_aes_round(
        .col_in(aes_block[127:96]),
        .round_key_word(round_key_word),
        .is_last_round(is_last_round),
        .col_out(column_out)
    );

    assign shifted_block = {aes_block[95:0], column_out};

    // ShiftRows for the next round
    aes_shiftrows u_shiftrows_round(
        .in(shifted_block),
        .out(shift_rows_out)
    );

    // Initial Round 0: AddRoundKey of the plaintext with master key
    aes_shiftrows u_shiftrows_load(
        .in(data_in ^ key),
        .out(load_block)
    );

    assign is_last_round = (round_cnt == 4'd10);
    assign is_last_col = (col_cnt == 2'd3);
    assign data_out = ciphertext_reg;
    assign done = done_reg;

    // FSM State Register
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end

    // Datapath
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            round_cnt <= 4'd1;
            col_cnt <= 2'd0;
            aes_block <= 128'h0;
            key_words <= 128'h0;
            ciphertext_reg <= 128'h0;
            done_reg <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    done_reg <= 1'b0;
                    if (start) begin
                        aes_block <= load_block;
                        key_words <= key;
                        round_cnt <= 4'd1;
                        col_cnt <= 2'd0;
                    end
                end

                ROUND: begin
                    key_words <= {key_words[95:0], round_key_word};
                    col_cnt <= col_cnt + 2'd1;

                    if (is_last_col && !is_last_round) begin
                        // Round finished: apply ShiftRows for the next round
                        aes_block <= shift_rows_out;
                        round_cnt <= round_cnt + 4'd1;
                    end else begin
                        aes_block <= shifted_block;
                    end
                end

                DONE: begin
                    ciphertext_reg <= aes_block;
                    done_reg <= 1'b1;
                end
            endcase
        end
    end

    // FSM Combinational Next-State Logic
    always_comb begin
        next_state = state;
        case (state)
            IDLE: begin
                if (start) begin
                    next_state = ROUND;
                end
            end

            ROUND: begin
                // Transition to DONE during the cycle in which the last column of round 10 is computed
                if (is_last_round && is_last_col) begin
                    next_state = DONE;
                end
            end

            DONE: begin
                next_state = IDLE;
            end

            default: next_state = IDLE;
        endcase
    end

endmodule

// Done goes high 42 cycles after start goes high:
// 1. 1 cycle is used to load the data and key
// 2. 10 rounds of AES are performed, each round takes 4 cycles (one per column)
// 3. The last cycle is used to output the ciphertext.
