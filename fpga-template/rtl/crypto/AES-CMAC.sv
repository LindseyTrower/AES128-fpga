module SubKey(
    input logic [127:0] L,      // CIPH_K(0^128), encryption of an all-zero block (NIST SP 800-38B)
    output logic [127:0] K1,    // Subkey 1
    output logic [127:0] K2     // Subkey 2
);
    // Generate subkeys K1 and K2 based on the AES output
    assign K1 = (L[127] == 0) ? (L << 1) : ((L << 1)^128'h87);     // 128'h87 or R_b
    assign K2 = (K1[127] == 0) ? (K1 << 1) : ((K1 << 1)^128'h87); 
endmodule

module MACBlockPrep(
    input logic [127:0] M,      // The current block of the message
    input logic [127:0] K1,     // Subkey 1
    input logic [127:0] K2,     // Subkey 2
    input logic last,           // Flag if this is the final (in)complete block
    input logic [4:0] bytes,    // Valid bytes in the last block ranging from 0 to 16
    output logic [127:0] M_out  // The block to XOR into the running value C(i-1) before the AES call
);
    logic [127:0] padded;
    always_comb begin
        for (int i = 0; i < 16; i++) begin
            if (i < bytes) begin
                padded[127-8*i -: 8] = M[127-8*i -: 8];
            end
            else if (i == bytes) begin 
                padded[127-8*i -: 8] = 8'h80;
            end
            else begin
                padded[127-8*i -: 8] = 8'h00;
            end
        end

        if (!last) begin
            M_out = M;
        end
        else if(bytes >= 16) begin
            M_out = K1 ^ M;             // complete block
        end
        else begin
            M_out = K2 ^ padded;        // incomplete block
        end
    end
endmodule

// Tlen is 128 here so there is no need to truncate, if in the future 64 is chosen instead of 128, Tlen should be added as an input and the code should
// be adjusted accordingly
module MACVerification(
    input logic [127:0] T_gen,  // Generated tag
    input logic [127:0] T_rec,  // Received tag
    output logic valid          // Flag indicating if T_gen and T_rec match 
);
    assign valid = (T_gen == T_rec);
endmodule

module MACGeneration #(parameter int MLen_W = 32)(      // Mlen is in bytes
    input logic clk,
    input logic rst,                    // Active-high reset (asynchronous)
    input logic start,
    input logic [127:0] key,
    input logic [MLen_W -1:0] MLen,     // In bytes
    input logic [7:0] Tlen,             // The length of the tag (can just be 128 or can be 64, but then truncation must be applied (keeping the MSBs))
                                        // (Currently unused, may be needed in the future)
    
    input logic blk_valid,
    output logic blk_ready,
    input logic [127:0] blk_data,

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
    logic [MLen_W-1:0] MLen_reg;

    // Block counting logic
    logic [MLen_W:0] total_blocks, block_counter;
    logic [4:0] last_bytes;
    logic is_last_block;

    // Calculate total blocks n and remaining bytes in the last block
    always_comb begin
        if (MLen_reg == 0) begin
            total_blocks = 1;
            last_bytes = 0;
        end else begin
            total_blocks = (MLen_reg + 15) / 16;
            last_bytes = ((MLen_reg - 1) % 16) + 1;
        end
    end

    assign blk_ready = (state == PROCESS);
    assign is_last_block = (block_counter == total_blocks - 1);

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
        .last(is_last_block),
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
            key_reg <= '0;
            X_reg <= '0;
            MLen_reg <= '0;
            block_counter <= '0;
            L <= '0;
            T <= '0;
            T_valid <= 1'b0;
            aes_start <= 1'b0;
            aes_in <= '0;
        end else begin
            aes_start <= 1'b0;

            case (state)
                IDLE: begin
                    T_valid <= 1'b0;
                    block_counter <= 0;
                    if (start) begin
                        key_reg <= key;
                        MLen_reg <= MLen;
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
                        block_counter <= block_counter + 1;
                    end
                end

                WAIT_AES: begin
                    if (aes_done) begin
                        if (block_counter == total_blocks) begin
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
                    if (block_counter == total_blocks) begin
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