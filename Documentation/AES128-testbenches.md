# Documentation for the testbenches for the shared AES core (128-bits)

## 1. tb_key_expansion
The code for the testbench for the key expansion module is the following:

```systemverilog
`timescale 1ns / 1ps

module tb_key_expansion();

    logic [127:0] key_in;
    logic [3:0] round;
    logic [127:0] key_out;

    // Instantiate the Unit Under Test (UUT)
    key_expansion uut(
        .key_in(key_in),
        .round(round),
        .key_out(key_out)
    );

    integer i;

    initial begin
        // Initialize with the official NIST FIPS-197 Master Key (Round 0)
        key_in = 128'h2b7e151628aed2a6abf7158809cf4f3c;
        $display("Master Key (Round 0): %h", key_in);
        // Loop through rounds 1 to 10 iteratively
        for (i = 1; i <= 10; i = i + 1) begin
            round = i;
            #10; // Small delay for combinatorial propagation
            
            $display("Round %0d Key: %h", i, key_out);
            
            // Feed the current round key back as input to generate the next one
            key_in = key_out; 
        end
        #20;
        $finish;
    end
endmodule
```
The testbench instantiates the key expansion module. It initializes the simulation using the official NIST FIPS-197 master key for Round 0 and logs it to the console. A for loop then iterates through rounds 1 to 10. In each iteration, the current round key is fed back as the input (key_in = key_out) and the resulting round key is displayed. The console logs confirmed that the module produces the expected NIST-compliant outputs.
This is a manual testbench, as in you need to manually check whether the output is as expected. An automated tesbench can be implemented using asserts or if-else which would display correct if the output is as expected.


## 2. tb_aescore
The code for the testbench of the AES128-core is the following:

```systemverilog
`timescale 1ns / 1ps

module tb_aes128_core();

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

    // Clock Generation: 100 MHz 
    always #5 clk = ~clk;                       // (#5 means 5ns high and 5ns low => 10 ns period)

    // Every round (1 through 10) gets tracked
    initial begin
        integer i;
        wait (uut.state == 2'b10);              // Wait until the FSM enters the ROUND state (state == 2'b10)
        for (i = 1; i <= 10; i = i + 1) begin
            #1; // Small delay for register stabilization after clock edge (to avoid the race condition) (Gemini)
            $display("Round %0d | State: %h | Key: %h", uut.round_cnt, uut.aes_block, uut.current_key);
            @(posedge clk); // After dissplaying the round information, wait for the next clock edge to proceed to the next round
        end
    end

    initial begin
        // Initialize Signals
        clk = 0;
        rst = 1;
        start = 0;
        key = 128'h0;
        data_in = 128'h0;

        // Apply Reset
        #20;
        rst = 0;
        #20;

       // Apply inputs and pulse start for exactly one clock cycle
       // If you change your testbench inputs (key, data_in, start) at the exact same microsecond as the rising edge, you cause a setup/hold time violation (Gemini)
        @(negedge clk);                                     
        key = 128'h2b7e151628aed2a6abf7158809cf4f3c;        // Official NIST Test Vector (NIST SP 800-38A, Appendix F.1.1)
        data_in = 128'h6bc1bee22e409f96e93d7e117393172a;
        start = 1;
        @(negedge clk);
        start = 0;                                          
        @(posedge done);                                    // Wait until 'done' signal goes high
        #1;                                                 // Small stabilization delay

        // Check against expected NIST ciphertext (NIST SP 800-38A, Appendix F.1.1)
        if (data_out === 128'h3ad77bb40d7a3660a89ecaf32466ef97) begin
            $display("PASS");
        end else begin
            $display("FAIL");
        end

        #50;
        $finish;
    end

endmodule
```
The testbench instantiates the aes128_core module. A 100 MHz clock (10 ns period) is made, cause it is required to drive the sequential logic and FSM. The testbench execution is split into two concurrent initial blocks.
In the first one progress of the encryption is tracked. It waits until the FSM is in the ROUND state and then, each round, prints the round counter, the current data block (state) and the current round key.
In the second one the signals are initialized and then the reset is done. After that, the NIST SP 800-38A (Appendix F.1.1) test vector is loaded. The inputs are applied at the falling edge of the clock. so there is no race between testbench and DUT. This was a recommondation from Claude when reviewing the code of this testbench. The start signal is pulsed for 1 clock cycle, after that the testbench waits for the rising edge of the core's done signal. Finally, the data_out is checked against the expected result.

## 3. tb_aescore_2
The code for the second testbench for the AES core is the following: 

```systemverilog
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
```
Where the previous testbench (tb_aescore), which only sent a single block, this testbench sends multiple test vectors in a row to test that sending multiple blocks in a row causes no issues. For this 2 standard test vectors from the NIST SP 800-38A document were taken (Appendix F.1.1 and F.1.2) aswell as an 'edge-case' consisting of zeros for both thekey and the block.