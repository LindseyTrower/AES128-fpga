/* 
Topmodule aes128_core:
    input logic clk:
        - This is the system clock signal
        - This drives the sequential logic and state transitions of the core on
          every rising edge (of the clock (posedge))
    input logic rst:
        - This is an active high reset (asynchronous)
        - This is used to return the core back to its initial/idle state
    input logic start:
        - Pulse high to begin encryption so a new 10-round of AES commences
    input logic [127:0] key:
        - This is the 128 bit master key which gets expanded into roundkeys by the 
          key expansion module
    input logic [127:0] data_in:
        - This is just your input data
    output logic [127:0] data_out:
        - This is your data after the encryption sequence has finished
    output logic done:
        - This goes high when the encryption is complete, the data is ready on
          data_out      
*/

module aes128_core (
    input logic clk,
    input logic rst,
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
    logic [127:0] aes_block; // Stores the 128-bit data block being encrypted
    logic [127:0] current_key;
    logic [127:0] ciphertext_reg;
    logic done_reg;

    logic [127:0] round_key;
    logic [127:0] round_output;
    logic is_last;

    // Instantiate Key Expansion Module
    key_expansion u_key_exp(
        .key_in(current_key),
        .round(round_cnt),
        .key_out(round_key)
    );

    // Instantiate Single Round Datapath Module
    aes_round u_aes_round(
        .state_in(aes_block),
        .round_key(round_key),
        .is_last_round(is_last),
        .state_out(round_output)
    );

    // Assert last round flag when counter reaches round 10
    assign is_last = (round_cnt == 4'd10);
    assign data_out = ciphertext_reg;
    assign done = done_reg;

    // FSM Sequential Logic (Registers & Counters)
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            round_cnt <= 4'd1;
            aes_block <= 128'h0;
            current_key <= 128'h0;
            ciphertext_reg <= 128'h0;
            done_reg <= 1'b0;
        end else begin
            state <= next_state;

            case (state)
                IDLE: begin
                    done_reg <= 1'b0;
                    if (start) begin
                        // Initial Round 0: AddRoundKey of the plaintext with master key
                        // This avoids needing to make multiple multiplexers in AES round to bypass everything except AddRoundKey
                        aes_block <= data_in ^ key;
                        current_key <= key;
                        round_cnt <= 4'd1;
                    end
                end

                ROUND: begin
                    aes_block <= round_output;
                    current_key <= round_key;
                    // Only increment round count if we haven't hit 10 yet
                    if (round_cnt < 4'd10) begin
                        round_cnt <= round_cnt + 4'd1;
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
                // Transition to DONE during the cycle in which round 10 is computed
                if (round_cnt == 4'd10) begin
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

// Done goes high 12 cycles after start goes high:
// 1. 1 cycle is used to load the data and key
// 2. 10 rounds of AES are performed
// 3. The last cycle is used to output the ciphertext.