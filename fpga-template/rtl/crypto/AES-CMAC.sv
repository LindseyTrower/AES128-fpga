module MACGeneration (
    input logic clk,
    input logic rst,                    // Active-high reset (asynchronous)
    input logic start,
    input logic [127:0] key,
    input logic [7:0] Tlen,             // The length of the tag (can just be 128 or can be 64, but then truncation must be applied (keeping the MSBs))
                                        // (Currently unused, may be needed in the future)
    input logic blk_valid,
    output logic blk_ready,
    input logic [127:0] blk_data,

    input logic last_block,             // High if it is the last block
    input logic [4:0] last_bytes,       // Valid bytes in the final block (0 to 16)

    output logic T_valid,
    input logic T_ready,
    output logic [127:0] T
);
    // FSM States
    localparam IDLE = 3'b000;
    localparam GEN_L = 3'b001;
    localparam PROCESS = 3'b010;
    localparam WAIT_AES = 3'b011;
    localparam DONE = 3'b100;

    // Current state and next state of the FSM    
    logic [2:0] state, next_state;

    // Signals from the AES128-core
    logic aes_start, aes_done;
    logic [127:0] aes_in, aes_out;

    // Signals for Subkey & BlockPrep
    logic [127:0] L, K1, K2;
    logic [127:0] M_out;
    logic [127:0] X_reg;
    logic [127:0] key_reg;
    logic last_buffered;

    assign blk_ready = (state == PROCESS);

    // 1. Instantiate the aes128 core
    aes128_core_32bit u_aes_core(
        .clk(clk),
        .rst(rst),
        .start(aes_start),
        .key(key_reg),
        .data_in(aes_in),
        .data_out(aes_out),
        .done(aes_done)
    );

    // 2. Instantiate SubKey
    SubKey u_subkey(
        .L(L),
        .K1(K1),
        .K2(K2)
    );

    // 3. Instantiate MACBlockPrep
    MACBlockPrep u_blockprep(
        .M(blk_data),
        .K1(K1),
        .K2(K2),
        .last(last_block),
        .bytes(last_bytes),
        .M_out(M_out)
    );
    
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
            key_reg <= 128'h0;
            X_reg <= 128'h0;
            last_buffered <= 1'b0;
            L <= 128'h0;
            T <= 128'h0;
            T_valid <= 1'b0;
            aes_start <= 1'b0;
            aes_in <= 128'h0;
        end else begin
            aes_start <= 1'b0;

            case (state)
                IDLE: begin
                    T_valid <= 1'b0;
                    if (start) begin
                        key_reg <= key;
                        X_reg <= 128'h0;        // C_0 = 0^128
                        aes_in <= 128'h0;
                        aes_start <= 1'b1;
                    end
                end

                GEN_L: begin
                    if (aes_done) begin
                        L <= aes_out;       // L = CIPH_K(0^128)
                    end
                end

                PROCESS: begin
                    if (blk_valid && blk_ready) begin
                        aes_in <= X_reg ^ M_out;
                        aes_start <= 1'b1;
                        last_buffered <= last_block;
                    end
                end

                WAIT_AES: begin
                    if (aes_done) begin
                        if (last_buffered) begin
                            T <= aes_out;       // All blocks processed so capture Tag
                                                // This is where you can apply truncation if Tlen is 64 for example you would do {aes_out[127:64], 64'b0}
                            T_valid <= 1'b1;
                        end else begin
                            X_reg <= aes_out;   // Update running CBC value X = AES(K, X XOR M_i)
                        end
                    end
                end

                DONE: begin
                    if (T_ready) begin
                        T_valid <= 1'b0;        // handshake done
                    end
                end

                default: ;
            endcase
        end
    end

// FSM Combinational Next-State Logic
    always_comb begin
        next_state = state;

        case (state)
            IDLE: begin
                if (start) begin
                    next_state = GEN_L;
                end
            end

            GEN_L: begin
                if (aes_done) begin
                    next_state = PROCESS;
                end
            end

            PROCESS: begin
                if (blk_valid && blk_ready) begin
                    next_state = WAIT_AES;
                end
            end

            WAIT_AES: begin
                if (aes_done) begin
                    if (last_buffered) begin
                        next_state = DONE;
                    end else begin
                        next_state = PROCESS;
                    end
                end
            end

            DONE: begin
                if (T_ready) begin
                    next_state = IDLE;
                end
            end

            default: next_state = IDLE;
        endcase
    end
endmodule