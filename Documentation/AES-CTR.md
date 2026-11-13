# Documentation for the CTR mode of operation

## 1. AES-CTR
The code for AES-CTR is the following:

```systemverilog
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
```


## 2. tb_aesctr
The code for the first testbench of AES-CTR is the following:

```systemverilog
`timescale 1ns / 1ps

module tb_aes_ctr();

    // Testbench signals
    reg clk;
    reg rst;
    reg start;
    reg [127:0] key;
    reg [127:0] nonce_in;
    
    // Input stream signals
    reg [127:0] data_in;
    reg data_in_valid;
    reg last_block;
    wire data_in_ready;
    
    // Output stream signals
    wire [127:0] data_out;
    wire data_out_valid;
    reg data_out_ready;
    wire busy;

    // Variable for selfchecking and a reference Array
    integer index = 0;
    integer errors = 0;
    reg [127:0] expected_ciphertext [0:2];

    // Instantiate the AES-CTR streaming wrapper
    aes_ctr u_dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .key(key),
        .nonce_in(nonce_in),
        .data_in(data_in),
        .data_in_valid(data_in_valid),
        .last_block(last_block),
        .data_in_ready(data_in_ready),
        .data_out(data_out),
        .data_out_valid(data_out_valid),
        .data_out_ready(data_out_ready),
        .busy(busy)
    );

    // 100 MHz Clock Generation (10ns period)
    always #5 clk = ~clk;

    // Monitor output stream
    always @(posedge clk) begin
        if (data_out_valid && data_out_ready) begin
            $display("[MONITOR] Block %0d:", index + 1);
            $display("Received: %h", data_out);
            $display("Expected: %h", expected_ciphertext[index]);
            
            if (data_out === expected_ciphertext[index]) begin
                $display("Status: PASS\n");
            end else begin
                $display("Status: FAIL\n");
                errors += 1;
            end
            
            index += 1;
        end
    end
    
    task send_block(input [127:0] blk_data, input is_last);
        begin
            data_in = blk_data;
            data_in_valid = 1'b1;
            last_block = is_last;

            // Wait until the clock edge where data_in_ready is asserted
            @(posedge clk);
            while (!data_in_ready) begin
                @(posedge clk);
            end

            // Keep inputs stable for one full cycle past the handshake edge 
            // before clearing them, preventing race conditions with the DUT sampling            
            @(posedge clk);
            data_in_valid = 1'b0;
            last_block = 1'b0;
            data_in = 128'h0;
        end
    endtask
    
    initial begin
        // 1. Initialize NIST SP 800-38A F.5.1 Expected Ciphertext Array
        expected_ciphertext[0] = 128'h874d6191b620e3261bef6864990db6ce;
        expected_ciphertext[1] = 128'h9806f66b7970fdff8617187bb9fffdff;
        expected_ciphertext[2] = 128'h5ae4df3edbd5d35e5b4f09020db03eab;

        // 2. Initialize Signals
        clk = 0;
        rst = 1;
        start = 0;
        key = 128'h2b7e151628aed2a6abf7158809cf4f3c;            // Standard NIST key
        nonce_in = 128'hf0f1f2f3f4f5f6f7f8f9fafbfcfdfeff;       // Initial Counter/Nonce
        data_in = 128'h0;
        data_in_valid = 0;
        last_block = 0;
        data_out_ready = 1;                                     // Always ready to consume output in this test

        // 3. Release Reset after 40ns
        #40;
        rst = 0;
        #20;

        $display("Starting multi-block AES-CTR stream test");
    
        // 4. Initialize Stream Session
        @(posedge clk);
        start = 1;                    // Pulse start to load nonce
        @(posedge clk);
        start = 0;                    // Drop start pulse
        

        // 5. Send Multi-block Stream using clean handshake task
        send_block(128'h6bc1bee22e409f96e93d7e117393172a, 1'b0); // Block 1
        send_block(128'hae2d8a571e03ac9c9eb76fac45af8e51, 1'b0); // Block 2
        send_block(128'h30c81c46a35ce411e5fbc1191a0a52ef, 1'b1); // Block 3 (Last Block)

        // 6. Wait for the pipeline to finish processing and return to IDLE
        wait(!busy);
        #50;

        // 7. Output Final Summary Report
        $display("===================================================");
        if (index == 3 && errors == 0) begin
            $display("PASS (All %0d blocks verified successfully)", index);
        end else begin
            $display("FAIL (%0d errors found across %0d blocks)", errors, index);
        end
        $display("===================================================\n");
        $finish;
    end

endmodule
```

