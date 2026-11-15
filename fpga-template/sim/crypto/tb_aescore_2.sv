`timescale 1ns / 1ps

module tb_aes128_core2();

    logic clk;
    logic rst;
    logic start;
    logic [127:0] key;
    logic [127:0] data_in;
    logic [127:0] data_out;
    logic done;

    // Instantiate the Unit Under Test (UUT)
    aes128_core uut(
        .clk(clk),
        .rst(rst),
        .start(start),
        .key(key),
        .data_in(data_in),
        .data_out(data_out),
        .done(done)
    );

    // Clock Generation: 100 MHz (10ns period)
    always #5 clk = ~clk;

    initial begin
        // 1. Initialize Signals
        clk = 0;
        rst = 1;
        start = 0;
        key = 128'h0;
        data_in = 128'h0;

        // Apply Reset
        #20;
        rst = 0;
        #20;

        $display("Starting Multi-Vector AES-128 Core Verification");

        // TEST VECTOR 1: NIST SP 800-38A Appendix F.1.1
        @(negedge clk);
        key = 128'h2b7e151628aed2a6abf7158809cf4f3c;
        data_in = 128'h6bc1bee22e409f96e93d7e117393172a;
        start = 1;
        
        @(negedge clk);
        start = 0;

        @(posedge done);
        #1; // Stabilization delay

        if (data_out === 128'h3ad77bb40d7a3660a89ecaf32466ef97) begin
            $display("[TEST 1] PASSED");
        end else begin
            $display("[TEST 1] FAILED | Got: %h", data_out);
        end
        #20; // Brief gap before next test


        // TEST VECTOR 2: NIST SP 800-38A Appendix F.1.2
        @(negedge clk);
        key = 128'h2b7e151628aed2a6abf7158809cf4f3c;
        data_in = 128'hae2d8a571e03ac9c9eb76fac45af8e51;
        start = 1;
        
        @(negedge clk);
        start = 0;

        @(posedge done);
        #1;

        if (data_out === 128'hf5d3d58503b9699de785895a96fdbaaf) begin
            $display("[TEST 2] PASSED");
        end else begin
            $display("[TEST 2] FAILED | Got: %h", data_out);
        end
        #20;


        // TEST VECTOR 3: Custom / Edge Case (e.g., All Zeros)
        @(negedge clk);
        key = 128'h00000000000000000000000000000000;
        data_in = 128'h00000000000000000000000000000000;
        start = 1;
        
        @(negedge clk);
        start = 0;

        @(posedge done);
        #1;

        if (data_out === 128'h66e94bd4ef8a2c3b884cfa59ca342b2e) begin
            $display("[TEST 3] PASSED");
        end else begin
            $display("[TEST 3] FAILED | Got: %h", data_out);
        end
        
        $display("All test sequences completed.");
        $finish;
    end

endmodule