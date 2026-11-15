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
        // Initialize with the official NIST FIPS-197 Master Key, Appendix A.1 (Round 0)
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