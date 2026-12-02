`timescale 1ns/1ps

module tb_MACBlockPrep;
    logic [127:0] M;
    logic [127:0] K1, K2;
    logic last;
    logic [4:0] bytes;
    logic [127:0] M_out;

    // Instantiate MACBlockPrep
    MACBlockPrep u_dut (
        .M(M),
        .K1(K1),
        .K2(K2),
        .last(last),
        .bytes(bytes),
        .M_out(M_out)
    );

    initial begin
        $display("=== Starting MACBlockPrep Unit Test ===");
        
        // Subkeys for testing
        K1 = 128'h11111111111111111111111111111111;
        K2 = 128'h22222222222222222222222222222222;
        M = 128'hAABBCCDDEEFF00112233445566778899;

        // Test Case 1: Non-last block, M gets passed straight through
        last = 1'b0;
        bytes = 16;
        #10;
        $display("Test 1 (Intermediate Block): M_out = 0x%h (Expected: M)", M_out);
        assert(M_out == M) else $error("Test 1 Failed!");

        // Test Case 2: Complete final block (last = 1, bytes = 16) => M XOR K1
        last = 1'b1;
        bytes = 16;
        #10;
        $display("Test 2 (Complete Final Block): M_out = 0x%h", M_out);
        assert(M_out == (M ^ K1)) else $error("Test 2 Failed!");

        // Test Case 3: Incomplete final block (last = 1, bytes = 5) => padded XOR K2
        last = 1'b1;
        bytes = 5; // Only first 5 bytes of M are valid
        #10;
        $display("Test 3 (Incomplete Final Block): M_out = 0x%h", M_out);
        assert(M_out == 128'h8899eeffcca222222222222222222222) else $error("Test 3 failed!");  
        $finish;
    end
endmodule