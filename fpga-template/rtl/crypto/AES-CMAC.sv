module SubKey(
    input logic [127:0] L,      // Data_in from the aes_core (NIST SP 800-38B recommends to name this L)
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

// Tlen is 128 here so there is no need to truncate, if in the future 64 is chosen ipv 128 Tlen should be added as an input and the code should
// be adjusted accordingly
module MACverification(
    input logic [127:0] T_gen,  // Generated tag
    input logic [127:0] T_rec,  // Recieved tag
    output logic valid          // Flag indicating if T_gen and T_rec match 
);
    assign valid = (T_gen == T_rec);
endmodule

module MACGeneration #(parameter int MLen_W = 32)(
    input logic clk,
    input logic rst,                    // Active-high reset
    input logic start,                  // Pulse to initialize a new stream
    input logic [127:0] key,            // 128-bit master key
    input logic [MLen_W -1:0] MLen,     // The length of the message
    input logic [7:0] Tlen,             // The length of the tag (can just be 128 or can be 64, but then truncation of the MSB's is needed)
    
    input  logic blk_valid,
    output logic blk_ready,
    input  logic [127:0] blk_data,

    output logic T_valid,
    input  logic T_ready,
    output logic [127:0] T
);
    // FSM States
    localparam IDLE = 3'b000,
    localparam GEN_L = 3'b001,          // Encrypt 0^128 to generate L
    localparam PROCESS = 3'b010,        // Process intermediate blocks 1 to n-1
    localparam FINAL_BLOCK = 3'b011,    // Process final block (n) with padding & K1/K2
    localparam DONE = 3'b100            // Hold tag output until handshake

    // Current state and next state of the FSM    
    reg [1:0] state, next_state;

    // Signals for the aes128 core
    logic aes_start, aes_done;
    logic [127:0] aes_in, aes_out;

    // Signals for Subkey & BlockPrep
    logic [127:0] L, K1, K2;
    logic [127:0] M_out;
    logic [127:0] X_reg;    // Running chaining value (C_{i-1})
    
    // Block counting logic
    logic [MLen_W:0] total_blocks, block_counter;
    logic [4:0] last_bytes;
    logic is_last_block;

    // Calculate total blocks n and remaining bytes in the last block
    always_comb begin
        if (MLen == 0) begin
            total_blocks = 1;
            last_bytes = 0;
        end else begin
            total_blocks = (MLen + 15) / 16;
            last_bytes = ((MLen - 1) % 16) + 1;
        end
    end

    // 1. Instantiate the aes128 core
    aes128_core u_aes_core(
        .clk(clk),
        .rst(rst),
        .start(aes_start),
        .key(key),
        .data_in(aes_in),
        .data_out(aes_out),
        .done(aes_done)
    );

    // 2. Instatiate SubKey
    SubKey u_subkey(
        .L(),
        .K1(K1),
        .K2(K2)
    );

    // 3. Insantiate MACBlockPrep
    MACBlockPrep u_blockprep(
        .M(blk_data),
        .K1(K1),
        .K2(K2),
        .last(is_last_block),
        .bytes(last_bytes),
        .M_out(M_out)
    );
    
    // FSM Sequential Logic (Registers & Counters)
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            X_reg <= '0;
            block_counter <= '0;
            L <= '0;
            T <= '0;
        end else begin
            state <= next_state;

            case (state)
                IDLE: begin
                    block_counter <= 0;
                    if (start) begin
                        X_reg <= '0;        // C_0 = 0^128
                    end
                end

                GEN_L: begin
                    if (aes_done) begin
                        L <= aes_out;       // Encrypt C_0 = 0^128
                    end
                end

                PROCESS: begin
                    if (aes_done) begin
                        X_reg <= aes_out;   // Update running CBC value X = AES(K, X XOR M_i)
                    end
                    if (blk_valid && blk_ready) begin
                        block_counter <= block_counter + 1;
                    end
                end

                FINAL_BLOCK: begin
                    if (aes_done) begin
                        T <= aes_out;       // This is where you can apply truncation if Tlen is 64 for example you would do {aes_out[127:64], 63'b0}
                    end
                end
                
                default: ;
            endcase
        end
    end

// FSM Combinational Next-State Logic
    always @(*) begin
        next_state = state;
        aes_start = 1'b0;
        aes_in = '0;
        blk_ready = 1'b0;
        T_valid  = 1'b0;
        is_last_block = 1'b0;

        case (state)
            IDLE: begin
                if (start) begin
                    next_state = GEN_L;
                end
            end

            GEN_L: begin
                // Encrypt 128'h0 to generate L for subkeys
                aes_in = 128'h0;
                aes_start = 1'b1; // Trigger AES for zero block
                if (aes_done) begin
                    next_state = PROCESS;
                end
            end

            PROCESS: begin
                // Check if currently the last block is being handled
                if (block_counter == total_blocks - 1) begin
                    is_last_block = 1'b1;
                end else begin
                    is_last_block = 1'b0;
                end

                blk_ready = 1'b1; // Ready to accept message blocks

                if (blk_valid) begin
                    aes_start = 1'b1;
                    if (!is_last_block) begin
                        // Intermediate block: Y = X_reg XOR M_i
                        aes_in = X_reg ^ blk_data;
                    end else begin
                        // Final block: Y = M_out XOR X_reg
                        aes_in = X_reg ^ M_out;
                        next_state = FINAL_BLOCK;
                    end
                end
            end

            FINAL_BLOCK: begin
                // Wait for the final AES encryption to finish
                aes_start = 1'b0;
                if (aes_done) begin
                    next_state = DONE;
                end
            end

            DONE: begin
                T_valid = 1'b1;
                if (T_ready) begin
                    next_state = IDLE;
                end
            end

            default: next_state = IDLE;
        endcase
    end

endmodule