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
            $display("[OUTPUT] Received Ciphertext Block: %h at time %0t ns", data_out, $time);
        end
    end
    
    task send_block(input [127:0] blk_data, input is_last);
        begin
            @(posedge clk);
            data_in = blk_data;
            data_in_valid = 1'b1;
            last_block = is_last;

            // Hold until clock edge where handshake completes
            @(posedge clk);
            while (!(data_in_valid && data_in_ready)) begin
                @(posedge clk);
            end

            // Keep inputs stable for one full cycle past the handshake edge 
            // before clearing them, preventing race conditions with the DUT sampling            @(posedge clk);
            data_in_valid = 1'b0;
            last_block = 1'b0;
            data_in = 128'h0;
        end
    endtask
    
    initial begin
        // 1. Initialize Signals
        clk = 0;
        rst = 1;
        start = 0;
        key = 128'h2b7e151628aed2a6abf7158809cf4f3c;            // Standard NIST key
        nonce_in = 128'h000102030405060708090a0b0c0d0e0f;       // Initial Counter / Nonce
        data_in = 128'h0;
        data_in_valid = 0;
        last_block = 0;
        data_out_ready = 1;                                     // Always ready to consume output in this test

        // 2. Release Reset after 40ns
        #40;
        rst = 0;
        #20;

        $display("Starting multi-block AES-CTR stream test");
    
        // 3. Initialize Stream Session
        @(posedge clk);
        start = 1;                    // Pulse start to load nonce
        @(posedge clk);
        start = 0;                    // Drop start pulse
        

        // 4. Send Multi-block Stream using clean handshake task
        send_block(128'h6bc1bee22e409f96e93d7e117393172a, 1'b0); // Block 1
        send_block(128'hae2d8a571e03ac9c9eb76fac45af8e51, 1'b0); // Block 2
        send_block(128'h30c81c46a35ce411e5fbc1191a0a52ef, 1'b1); // Block 3 (Last Block)

        // 5. Wait for the pipeline to finish processing and return to IDLE
        wait(!busy);
        #50;

        $display("Multi-block stream test completed successfully at %0t ns!", $time);
        $finish;
    end

endmodule