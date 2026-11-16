module aes_ctr (
    input logic clk,                    // System clock
    input logic rst,                    // Active-high reset (asynchronous)
    input logic start,                  // One-cycle pulse, only accepted in IDLE
    input logic [127:0] key,            // 128-bit master key
    input logic [127:0] nonce_in,       // Initial counter block (nonce = number used once)
    
    // Input Stream Interface
    input logic [127:0] data_in,        // Block to process, sampled when data_in_valid && data_in_ready
    input logic data_in_valid,          // flag (boolean) indicating if data_in holds a valid block of data
    input logic last_block,             // flag (boolean) indicating when it is the final block being sent
    input logic [4:0] last_bytes,       // Number of valid bytes in the last block (1-16) 
    output logic data_in_ready,         // Output that shows it can accept the next block (PROCESS)
    
    // Output Stream Interface
    output logic [127:0] data_out,      // The processed output and its valid flag 
    output logic data_out_valid,        // High when data_out is valid that the reciever hasnt accepted yet
    input logic data_out_ready,         // It can accept a block of data this cycle
    output logic busy                   // Goes high when the wrapper is processing a stream (state != IDLE)
);

    // FSM State Parameters + current and next states
    // The size of the state is two bits cause there are 4 possible states
    localparam IDLE = 2'b00;
    localparam PROCESS = 2'b01;
    localparam WAIT_AES = 2'b10;
    localparam OUTPUT_DATA = 2'b11;

    // FSM state register and next-state signal
    logic [1:0] state, next_state;

    // Internal registers
    logic [127:0] ctr_reg;              // Keeps track of the active counter value
    logic [127:0] data_buffered;        // Temporary holders of the incoming data block when the AES-core is working
    logic last_buffered;
    logic [4:0] bytes_buffered;         // Number of valid bytes in the buffered block, 16 for every block except a partial last one
    logic [127:0] mask;                 // Byte mask built from bytes_buffered, 8'hFF for a valid byte and 8'h00 for an unused one

    // Signals from the AES-128 core
    logic aes_start;
    logic [127:0] aes_data_in;
    logic [127:0] aes_data_out;
    logic aes_done;

    // Instantiate the verified (against SP 800-38A vectors) AES-128 core
    aes128_core u_aes_core(
        .clk(clk),
        .rst(rst),
        .start(aes_start),
        .key(key),
        .data_in(aes_data_in),
        .data_out(aes_data_out),
        .done(aes_done)
    );

    assign busy = (state != IDLE);
    assign data_in_ready = (state == PROCESS);

    // Mask generation
    // The first bytes_buffered bytes, starting at the most significant byte data[127:120],
    // get 8'hFF and the remaining bytes get 8'h00. For a full block the mask is all ones,
    // so XORing would do nothing.
    always_comb begin
        mask = 128'h0;
        for (int i = 0; i < 16; i++) begin
            if (i < bytes_buffered) begin
                mask[127 - i*8 -: 8] = 8'hFF;
            end
        end
    end

    // Updates the state on the rising clock edge
    // Reset forces IDLE immediately.
    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end

    // Datapath Registers
    always_ff @(posedge clk or posedge rst) begin
        // All internal registers are forced to 0 if reset goes high
        if (rst) begin
            ctr_reg <= 128'h0;
            data_buffered <= 128'h0;
            last_buffered <= 1'b0;
            bytes_buffered <= 5'b10000;
            data_out <= 128'h0;
            data_out_valid  <= 1'b0;
            aes_start <= 1'b0;
            aes_data_in <= 128'h0;
        end else begin
            aes_start <= 1'b0;                              // Default to 0, only set to 1 in PROCESS state when data is valid
            case (state)

                IDLE: begin
                    data_out_valid <= 1'b0;
                    if (start) begin
                        ctr_reg <= nonce_in;                // Load the initial counter
                    end
                end

                /*
                    It checks if both data_in_valid (from the sender) and data_in_ready (from the FSM) are true
                    Once that handshake succeeds on a clock edge, it buffers the incoming data block into data_buffered
                    and saves whether this is the last_block of the stream.
                */
                PROCESS: begin
                    if (data_in_valid && data_in_ready) begin
                        data_buffered <= data_in;           // Save the incoming block
                        last_buffered <= last_block;        // Save the final flag

                        // Only the final block can be partial, every other block uses all 16 bytes (for a full block last_bytes will be all zeros)
                        if (last_block && (last_bytes != 5'b10000)) begin
                            bytes_buffered <= last_bytes;
                        end else begin
                            bytes_buffered <= 5'd16;
                        end

                        aes_start <= 1'b1;                  
                        aes_data_in <= ctr_reg;             // Feed current counter to AES                  
                    end
                end

                WAIT_AES: begin
                    if (aes_done) begin
                        data_out <= (aes_data_out ^ data_buffered) & mask;  // CTR mode: XOR input data with the AES keystream
                        data_out_valid <= 1'b1;                             // Output that signals the data is ready
                        ctr_reg <= ctr_reg + 1'b1;                          // 128-bit incrementer wraps at 2^128
                    end
                end

                OUTPUT_DATA: begin
                    if (data_out_ready) begin
                        data_out_valid <= 1'b0;   // handshake done
                    end
                end
            endcase
        end
    end

    // Next State Logic
    always_comb begin
        next_state = state;

        case (state)

            IDLE: begin             // Stays here until start pulses high
                if (start) begin
                    next_state = PROCESS;
                end
            end

            PROCESS: begin          // The wrapper is ready to accept a block of data
                if (data_in_valid && data_in_ready) begin
                    next_state = WAIT_AES;
                end
            end

            WAIT_AES: begin         // Waits for aes_done, about 12 cycles after aes_start
                if (aes_done) begin
                    next_state = OUTPUT_DATA;
                end
            end

            OUTPUT_DATA: begin      // This state handles the downstream handshake, 
                                    // It waits until the receiver is ready to accept the ciphertext.
                if (data_out_ready) begin
                    if (last_buffered) begin
                        next_state = IDLE;      // Last block accepted by the receiver: return to IDLE
                    end else begin
                        next_state = PROCESS;   // If there are still blocks left, it continues 
                    end
                end
            end

            default: begin          // The fallback state is IDLE
                next_state = IDLE;
            end
        endcase
    end
endmodule