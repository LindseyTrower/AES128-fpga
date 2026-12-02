`timescale 1ns/1ps

module tb_SubKey;
    logic [127:0] L;
    logic [127:0] K1, K2;

    // Instantiate SubKey
    SubKey u_dut (
        .L(L),
        .K1(K1),
        .K2(K2)
    );

    initial begin
        // Test Case 1: L's MSB = 0 (should just shift left by 1)
        L = 128'h00000000000000000000000000000001; // MSB is 0
        #10;
        assert(K1 == 128'h2 && K2 == 128'h4) else $error("Test 1 failed!");
        $display("Test 1 (MSB=0):");
        $display("L = 0x%h", L);
        $display("K1 = 0x%h (Expected: 0x2)", K1);

        // Test Case 2: L's MSB = 1 (should shift left and XOR with 0x87)
        L = 128'h80000000000000000000000000000000; // MSB is 1
        #10;
        assert(K1 == 128'h87 && K2 == 128'h10e) else $error("Test 2 failed!");
        $display("Test 2 (MSB=1):");
        $display("L = 0x%h", L);
        $display("K1 = 0x%h (Expected: shifted & XORed)", K1);
        $display("K2 = 0x%h", K2);

        $finish;
    end
endmodule