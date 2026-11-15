`timescale 1ns / 1ps

module tb_aes_ctr();

    // Testbench signals
    logic clk;
    logic rst;
    logic start;
    logic [127:0] key;
    logic [127:0] nonce_in;
    
    // Input stream signals
    logic [127:0] data_in;
    logic data_in_valid;
    logic last_block;
    logic [4:0] last_bytes;
    logic data_in_ready;
    
    // Output stream signals
    logic [127:0] data_out;
    logic data_out_valid;
    logic data_out_ready;
    logic busy;

    // Variable for selfchecking and a reference Array
    integer index = 0;
    integer errors = 0;
    logic [127:0] expected_ciphertext [0:2];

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
        .last_bytes(last_bytes),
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
    
    task send_block(input [127:0] blk_data, input is_last, input [4:0] bytes);
        begin
            data_in = blk_data;
            data_in_valid = 1'b1;
            last_block = is_last;
            last_bytes = bytes;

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
            last_bytes = 5'b10000;
            data_in = 128'h0;
        end
    endtask
    
    initial begin
        // 1. Initialize NIST SP 800-38A F.5.1 Expected Ciphertext Array
        expected_ciphertext[0] = 128'h874d6191b620e3261bef6864990db6ce;
        expected_ciphertext[1] = 128'h9806f66b7970fdff8617187bb9fffdff;
        expected_ciphertext[2] = 128'h5ae4df3edbd5d35e5b4f09020d000000;     // The last 3 bytes are set to 000000 cause only 13 bytes were valid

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
        send_block(128'h6bc1bee22e409f96e93d7e117393172a, 1'b0, 5'b10000); // Block 1
        send_block(128'hae2d8a571e03ac9c9eb76fac45af8e51, 1'b0, 5'b10000); // Block 2
        send_block(128'h30c81c46a35ce411e5fbc1191a0a52ef, 1'b1, 5'b01101); // Block 3 (Last Block and incomplete (only 13 valid bytes))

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