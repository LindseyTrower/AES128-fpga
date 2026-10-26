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

        // 2. Release Reset after 20ns
        #20;
        rst = 0;
        #20;

        $display("Starting multi-block AES-CTR stream test");

        // STREAM TRANSACTION: Send 3 Blocks
        @(posedge clk);
        start = 1;                                          // Pulse start to load nonce

        // --- BLOCK 1 ---
        @(posedge clk);
        start = 0;                                          // Drop start pulse
        data_in = 128'h6bc1bee22e409f96e93d7e117393172a;    // Plaintext block 1
        data_in_valid = 1;
        last_block = 0;                                     // Not the last block yet

        // Wait for handshake completion on block 1
        wait(data_in_ready); 
        @(posedge clk);

        // --- BLOCK 2 ---
        data_in = 128'hae2d8a571e03ac9c9eb76fac45af8e51;   // Plaintext block 2
        data_in_valid = 1;
        last_block = 0;                                     // Not the last block yet

        @(posedge clk);
        wait(data_in_ready);
        @(posedge clk);

        // --- BLOCK 3 (Final Block) ---
        data_in = 128'h30c81c46a35ce411e5fbc1191a0a52ef;    // Plaintext block 3
        data_in_valid = 1;
        last_block = 1;                                     // FLAG: This is the final block!

        @(posedge clk);
        wait(data_in_ready);
        
        // Clear input signals after stream acceptance
        @(posedge clk);
        data_in_valid = 0;
        last_block = 0;
        data_in = 0;

        // Wait for the pipeline to finish processing the last block
        wait(!busy);
        #50;

        $display("Multi-block stream test completed successfully!");
        $finish;
    end

endmodule