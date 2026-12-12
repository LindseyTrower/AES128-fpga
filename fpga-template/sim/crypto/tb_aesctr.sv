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

    // Statistics
    integer pass_count;
    integer fail_count;
    integer total_tests;

    // Instantiate the AES-CTR device under test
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
    
    // TASK: Send one input block and verify its ciphertext
    task run_test(
        input [127:0] plaintext,
        input [127:0] expected_ciphertext,
        input logic is_last,
        input [4:0] valid_bytes
    );
    begin
        total_tests = total_tests + 1;

        // Wait until the input interface is ready
        while (data_in_ready !== 1'b1)
            @(negedge clk);

        // Apply input data
        @(negedge clk);
        data_in = plaintext;
        data_in_valid = 1'b1;
        last_block = is_last;
        last_bytes = valid_bytes;

        // Wait for input handshake (data_in_ready drops once the block is accepted)
        while (data_in_ready !== 1'b0)
            @(negedge clk);

        // Deactivate input valid
        @(negedge clk);
        data_in_valid = 1'b0;
        last_block = 1'b0;
        data_in = 128'h0;

        // Wait until output is valid
        while (data_out_valid !== 1'b1)
            @(negedge clk);

        // Compare output
        if (data_out === expected_ciphertext) begin
            $display("[TEST %0d] PASSED", total_tests);
            pass_count = pass_count + 1;
        end
        else begin
            $display("[TEST %0d] FAILED | Expected: %h | Got: %h",
                     total_tests, expected_ciphertext, data_out);
            fail_count = fail_count + 1;
        end

        // Brief gap before next test
        #10;

    end
    endtask

    initial begin
        // 1. Initialize Signals
        clk = 0;
        rst = 1;
        start = 0;
        key = 128'h0;
        nonce_in = 128'h0;
        data_in = 128'h0;
        data_in_valid = 0;
        last_block = 0;
        last_bytes = 0;
        data_out_ready = 1;

        pass_count = 0;
        fail_count = 0;
        total_tests = 0;

        // 2. Release Reset
        #20;
        rst = 0;
        #20;

        $display("==============================================");
        $display("Starting Multi-Block AES-CTR Verification");
        $display("==============================================");


        // 3. Initialize AES-CTR Session
        @(negedge clk);
        key = 128'h2b7e151628aed2a6abf7158809cf4f3c;
        nonce_in = 128'hf0f1f2f3f4f5f6f7f8f9fafbfcfdfeff;
        start = 1;
        @(negedge clk);
        start = 0;

        // 4. NIST SP 800-38A Appendix F.5.1
        // AES-CTR Multi-Block Test

        // TEST 1: First full block
        run_test(
            128'h6bc1bee22e409f96e93d7e117393172a,
            128'h874d6191b620e3261bef6864990db6ce,
            1'b0,
            5'b10000
        );


        // TEST 2: Second full block
        run_test(
            128'hae2d8a571e03ac9c9eb76fac45af8e51,
            128'h9806f66b7970fdff8617187bb9fffdff,
            1'b0,
            5'b10000
        );

        // TEST 3: Final partial block (13 valid bytes)
        run_test(
            128'h30c81c46a35ce411e5fbc1191a0a52ef,
            128'h5ae4df3edbd5d35e5b4f09020d000000,
            1'b1,
            5'b01101
        );

        // 5. Wait for AES-CTR to finish
        while (busy !== 1'b0)
            @(negedge clk);
        #20;

        // 6. Summary
        $display("");
        $display("==============================================");
        $display("AES-CTR VERIFICATION SUMMARY");
        $display("==============================================");
        $display("Total Tests : %0d", total_tests);
        $display("Passed : %0d", pass_count);
        $display("Failed : %0d", fail_count);
        $display("==============================================");

        if (fail_count == 0 && pass_count == total_tests)
            $display("ALL TESTS PASSED!");
        else
            $display("SOME TESTS FAILED!");
        $finish;
    end
endmodule