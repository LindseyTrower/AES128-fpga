module aes_ctr (
    input logic clk,
    input logic rst,                    // Active-high reset (asynchronous)
    input logic start,
    input logic [127:0] key,
    input logic [127:0] nonce_in,       // Initial counter block (nonce = number used once)
    
    input logic [127:0] data_in,
    input logic data_in_valid,
    input logic last_block,
    input logic [4:0] last_bytes,
    output logic data_in_ready,
    
    output logic [127:0] data_out,
    output logic data_out_valid,
    input logic data_out_ready,
    output logic busy
);

    // FSM State Parameters + current and next states
    localparam IDLE = 2'b00;
    localparam PROCESS = 2'b01;
    localparam WAIT_AES = 2'b10;
    localparam OUTPUT_DATA = 2'b11;

    // Current state and next state of the FSM    
    logic [1:0] state, next_state;

    // Internal registers
    logic [127:0] ctr_reg;
    logic [127:0] key_reg;
    logic [127:0] data_buffered;        // Temporary holders of the incoming data block when the AES-core is working
    logic last_buffered;
    logic [4:0] bytes_buffered;
    logic [127:0] mask;                 // Byte mask built from bytes_buffered, 8'hFF for a valid byte and 8'h00 for an unused one

    // Signals from the AES-128 core
    logic aes_start;
    logic [127:0] aes_data_in;
    logic [127:0] aes_data_out;
    logic aes_done;

    // Instantiate the verified (against SP 800-38A vectors) AES-128 core
    aes128_core_32bit u_aes_core(
        .clk(clk),
        .rst(rst),
        .start(aes_start),
        .key(key_reg),
        .data_in(aes_data_in),
        .data_out(aes_data_out),
        .done(aes_done)
    );

    assign busy = (state != IDLE);
    assign data_in_ready = (state == PROCESS);

    // Mask generation
    always_comb begin
        mask = 128'h0;
        for (int i = 0; i < 16; i++) begin
            if (i < bytes_buffered) begin
                mask[127 - i*8 -: 8] = 8'hFF;
            end
        end
    end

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
            ctr_reg <= 128'h0;
            data_buffered <= 128'h0;
            last_buffered <= 1'b0;
            bytes_buffered <= 5'b10000;
            data_out <= 128'h0;
            data_out_valid  <= 1'b0;
            aes_start <= 1'b0;
            aes_data_in <= 128'h0;
            key_reg <= 128'h0;
        end else begin
            aes_start <= 1'b0;                              // Default to 0, only set to 1 in PROCESS state when data is valid
            case (state)
                IDLE: begin
                    data_out_valid <= 1'b0;
                    if (start) begin
                        ctr_reg <= nonce_in;                // Load the initial counter
                        key_reg <= key;
                    end
                end

                PROCESS: begin
                    if (data_in_valid && data_in_ready) begin
                        data_buffered <= data_in;           // Save the incoming block
                        last_buffered <= last_block;        // Save the final flag

                        // Only the final block can be partial, every other block uses all 16 bytes
                        if (last_block && (last_bytes != 5'b10000)) begin
                            bytes_buffered <= last_bytes;
                        end else begin
                            bytes_buffered <= 5'b10000;
                        end

                        aes_start <= 1'b1;                  
                        aes_data_in <= ctr_reg;             // Feed current counter to AES                  
                    end
                end

                WAIT_AES: begin
                    if (aes_done) begin
                        data_out <= (aes_data_out ^ data_buffered) & mask;
                        data_out_valid <= 1'b1;
                        ctr_reg <= ctr_reg + 1'b1;
                    end
                end

                OUTPUT_DATA: begin
                    if (data_out_ready) begin
                        data_out_valid <= 1'b0;             // handshake done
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

            WAIT_AES: begin         // Waits for aes_done, about 42 cycles after aes_start
                if (aes_done) begin
                    next_state = OUTPUT_DATA;
                end
            end

            OUTPUT_DATA: begin      // This state handles the downstream handshake, 
                                    // It waits until the receiver is ready to accept the output block.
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