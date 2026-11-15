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
        // If you change your testbench inputs (key, data_in, start) at the exact same microsecond as the rising edge,you cause a setup/hold time 
        // violation (Gemini)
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