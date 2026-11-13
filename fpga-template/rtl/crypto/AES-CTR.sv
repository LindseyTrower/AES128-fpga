`timescale 1ns/1ps

module aes_ctr (
    input wire clk,
    input wire rst,                     // Active-high reset
    input wire start,                   // Pulse to initialize a new stream
    input wire [127:0] key,             // 128-bit master key
    input wire [127:0] nonce_in,        // Initial counter/nonce(= number + once) block
    
    // Input Stream Interface
    input wire [127:0] data_in,         // Incoming data block
    input wire data_in_valid,           // flag (boolean) indicating if valid data is present
    input wire last_block,              // flag (boolean) indicating when it is the final block being sent
    output wire data_in_ready,          // Output that shows it's ready for the next block
    
    // Output Stream Interface
    output reg [127:0] data_out,        // The processed output and its valid flag 
    output reg data_out_valid,          
    input wire data_out_ready,          // Tells the wrapper its ready to accept the output
    output wire busy                    // Goes high when the wrapper is processing a stream
);

    // FSM State Parameters + current and next states
    // The size of the state is two bits cause there are 4 possible states
    localparam IDLE = 2'b00;
    localparam PROCESS = 2'b01;
    localparam WAIT_AES = 2'b10;
    localparam OUTPUT_DATA = 2'b11;

    // FSM state register and next-state signal
    reg [1:0] state, next_state;

    // Internal registers
    reg [127:0] ctr_reg;                // Keeps track of the active counter value
    reg [127:0] data_buffered;          // Temporary holders of the incoming data block when the AES-core is working
    reg last_buffered;

    // Signals from the AES-128 core
    reg aes_start;
    reg [127:0] aes_data_in;
    wire [127:0] aes_data_out;
    wire aes_done;

    // Instantiate the verified AES-128 core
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
    // State Register, every time the clock ticks or reset goes high it updates the 
    // current state to the next state
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end

    // Datapath Registers
    always @(posedge clk or posedge rst) begin
        // All internal registers are forced to 0 if reset goes high
        if (rst) begin
            ctr_reg <= 128'h0;
            data_buffered <= 128'h0;
            last_buffered <= 1'b0;
            data_out <= 128'h0;
            data_out_valid  <= 1'b0;
            aes_start <= 1'b0;
            aes_data_in <= 128'h0;
        end else begin
            // Debug to watch the flag changes:
            // $display("[FSM DEBUG] Time: %0t | State: %0d | aes_done: %b | data_out_valid: %b", 
            //    $time, state, aes_done, data_out_valid);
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
                        aes_start <= 1'b1;
                        aes_data_in <= ctr_reg;             // Feed current counter to AES                  
                    end
                end

                // Inside your Datapath Registers block:
                WAIT_AES: begin
                    if (aes_done) begin
                        data_out <= aes_data_out ^ data_buffered;   // CTR mode: XOR input data with the AES keystream
                        data_out_valid <= 1'b1;                     // Output that signals the data is ready
                        ctr_reg <= ctr_reg + 1'b1;                  // Increment the counter ONCE for the next block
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
    always @(*) begin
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

            WAIT_AES: begin         // The 10 rounds of AES are running here
                if (aes_done) begin
                    next_state = OUTPUT_DATA;
                end
            end

            OUTPUT_DATA: begin      // This state handles the downstream handshake, 
                                    // It waits until the receiver is ready to accept the ciphertext.
                if (data_out_ready) begin
                    if (last_buffered) begin
                        next_state = IDLE;      // If this was the last block, it's done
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