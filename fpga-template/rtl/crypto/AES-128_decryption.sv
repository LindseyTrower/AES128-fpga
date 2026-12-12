module aes128_decryption(
    input logic clk,
    input logic rst,                    // Active high reset (asynchronous)
    input logic start,
    input logic [127:0] key,
    input logic [127:0] data_in,
    output logic [127:0] data_out,
    output logic done
);
    // FSM States
    localparam IDLE = 2'b00;
    localparam KEY_EXP = 2'b01;
    localparam ROUND = 2'b10;
    localparam DONE = 2'b11;

    // Current state and next state of the FSM
    logic [1:0] state, next_state;

    // Internal registers and controls
    logic [3:0] round_cnt;
    logic [127:0] aes_block;
    logic [127:0] current_key;
    logic [127:0] plaintext;
    logic done_reg;

    logic [127:0] fwd_key;
    logic [127:0] round_key;
    logic [127:0] round_output;
    logic is_last;

    // Instantiate the forward key expansion to walk forwards
    key_expansion u_key_exp(
        .key_in(current_key),
        .round(round_cnt),
        .key_out(fwd_key)
    );

    // Instantiate Inverse Key Expansion Module, steps the round key back by one: K(r) -> K(r-1)
    invkey_expansion u_invkey_exp(
        .key_in(current_key),
        .round(round_cnt),
        .key_out(round_key)
    );

    // Instantiate Single Inverse Round Datapath Module
    invround u_invround(
        .data_in(aes_block),
        .round_key(round_key),
        .is_last_round(is_last),
        .data_out(round_output)
    );

    // Assert last round flag when counter reaches round 1 (the round that uses K0)
    assign is_last = (round_cnt == 4'd1);
    assign data_out = plaintext;
    assign done = done_reg;

    // FSM state register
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
            aes_block <= 128'h0;
            current_key <= 128'h0;
            plaintext <= 128'h0;
            done_reg <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    done_reg <= 1'b0;
                    if (start) begin
                        aes_block <= data_in;
                        current_key <= key;
                        round_cnt <= 4'd1;
                    end
                end

                KEY_EXP: begin
                    current_key <= fwd_key;
                    if (round_cnt == 4'd10) begin
                        aes_block <= aes_block ^ fwd_key;
                    end else begin
                        round_cnt <= round_cnt + 4'd1;
                    end
                end

                ROUND: begin
                    aes_block <= round_output;
                    current_key <= round_key;
                    // Only decrement round count if we haven't hit 1 yet
                    if (round_cnt > 4'd1) begin
                        round_cnt <= round_cnt - 4'd1;
                    end
                end

                DONE: begin
                    plaintext <= aes_block;
                    done_reg <= 1'b1;
                end
            endcase
        end
    end

    // FSM combinational next-state logic
    always_comb begin
        next_state = state;
        case (state)
            IDLE: begin
                if (start) begin
                    next_state = KEY_EXP;
                end
            end

            KEY_EXP: begin
                if (round_cnt == 4'd10) begin
                    next_state = ROUND;
                end
            end

            ROUND: begin
                if (round_cnt == 4'd1) begin
                    next_state = DONE;
                end
            end

            DONE: begin
                next_state = IDLE;
            end

            default: begin
                next_state = IDLE;
            end
        endcase
    end
endmodule

// Done goes high after 22 cycles:
// 1. 1 cycle to load the ciphertext and key
// 2. 10 cycles for the keys
// 3. 10 cycles for the 10 inverse rounds
// 4. 1 cycle to output the plaintext