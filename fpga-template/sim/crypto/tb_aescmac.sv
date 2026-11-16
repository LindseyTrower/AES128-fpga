`timescale 1ns/1ps

module tb_MACGeneration;

    // Parameters
    parameter int MLen_W = 32;

    // Testbench Signals
    logic clk;
    logic rst;
    logic start;
    logic [127:0] key;
    logic [MLen_W-1:0] MLen;
    logic [7:0] Tlen;
    
    logic blk_valid;
    logic blk_ready;
    logic [127:0] blk_data;

    logic T_valid;
    logic T_ready;
    logic [127:0] T;

    // Instantiate the DUT (Device Under Test)
    MACGeneration #(.MLen_W(MLen_W)) u_dut(
        .clk(clk),
        .rst(rst),
        .start(start),
        .key(key),
        .MLen(MLen),
        .Tlen(Tlen),
        .blk_valid(blk_valid),
        .blk_ready(blk_ready),
        .blk_data(blk_data),
        .T_valid(T_valid),
        .T_ready(T_ready),
        .T(T)
    );

    // Clock Generation: 10ns period (100 MHz)
    always #5 clk = ~clk;

    // Task to feed a single block into the stream with handshaking
    task send_block(input [127:0] block_data);
        begin
            blk_data = block_data;
            blk_valid = 1'b1;
            
            // Wait until the DUT accepts the block (blk_ready is high)
            @(posedge clk);
            while (!blk_ready) begin
                @(posedge clk);
            end
            
            @(posedge clk);
            blk_valid = 1'b0; // Drop valid after transfer
            blk_data = '0;
        end
    endtask

    // Reusable test execution task
    task run_test(
        input string test_name,
        input logic [127:0] test_key,
        input int test_mlen,
        input logic [127:0] blocks [],
        input logic [127:0] expected_tag
    );
        int num_blocks;
        int i;
        begin
            $display("\n--------------------------------------------------");
            $display("[%0t ns] Starting Test: %s", $time, test_name);
            $display("[%0t ns] Message Length (MLen) = %0d bytes", $time, test_mlen);

            // Initialize test inputs
            key = test_key;
            MLen = test_mlen;
            Tlen = 128;
            start = 1'b0;
            blk_valid = 1'b0;
            blk_data = '0;
            T_ready = 1'b0;

            // Apply Start Pulse
            @(posedge clk);
            start = 1'b1; 
            @(posedge clk);
            start = 1'b0;

            // Calculate total blocks needed (safe for non-zero lengths)
            num_blocks = (test_mlen + 15) / 16;

            // Stream message blocks
            for (i = 0; i < num_blocks; i++) begin
                send_block(blocks[i]);
            end

            // Wait for T_valid from the FSM
            @(posedge clk);
            while (!T_valid) begin
                @(posedge clk);
            end

            $display("[%0t ns] Generated Tag (T) = 0x%032h", $time, T);
            $display("[%0t ns] Expected Tag = 0x%032h", $time, expected_tag);

            // Verify against expected NIST vector
            if (T === expected_tag) begin
                $display("[PASS] %s MATCHED SUCCESSFULLY!", test_name);
            end else begin
                $error("[FAIL] %s MISMATCHED!", test_name);
            end

            // Acknowledge tag receipt to return FSM to IDLE
            @(posedge clk);
            T_ready = 1'b1;
            @(posedge clk);
            T_ready = 1'b0;

            // Buffer cycles before next test
            repeat(5) @(posedge clk);
        end
    endtask

    // Main Test Stimulus
    initial begin
        // Initialize signals
        clk = 0;
        rst = 1;
        start = 0;
        key = '0;
        MLen = 0;
        Tlen = 128;
        blk_valid = 0;
        blk_data = '0;
        T_ready = 0;

        // Apply Reset
        #20;
        rst = 0;
        #20;

        // Optional Debug Monitor Fork for AES core triggers
        fork
            begin
                forever begin
                    @(posedge clk);
                    if (u_dut.aes_start) begin
                        $display("[%0t ns] [AES DEBUG] Starting AES encryption. data_in = 0x%032h", $time, u_dut.aes_in);
                    end
                    if (u_dut.aes_done) begin
                        $display("[%0t ns] [AES DEBUG] AES finished! aes_out = 0x%032h", $time, u_dut.aes_out);
                    end
                end
            end
        join_none;
        
        // ---------------------------------------------------------
        // NIST SP 800-38B / RFC 4493 Shared Test Key:
        // K = 2b7e151628aed2a6abf7158809cf4f3c
        // ---------------------------------------------------------

        // Test Vector 1: Single Full Block Message (Len = 16 bytes)
        // Message M = 6bc1bee22e409f96e93d7e117393172a
        begin
            logic [127:0] block_array[1];
            block_array[0] = 128'h6bc1bee22e409f96e93d7e117393172a;

            run_test(
                "NIST SP 800-38B Example 2 (Len = 16)",
                128'h2b7e151628aed2a6abf7158809cf4f3c,
                16,
                block_array,
                128'h070a16b46b4d4144f79bdd9dd04a287c
            );
        end

        // Test Vector 2: Multi-Block Message (Len = 40 bytes -> 3 blocks: 2 full, 1 partial)
        // Message M = 6bc1bee22e409f96e93d7e117393172a ae2d8a571e03ac9c9eb76fac45af8e51 30c81c46a35ce411
        begin
            logic [127:0] block_array[3];
            block_array[0] = 128'h6bc1bee22e409f96e93d7e117393172a;
            block_array[1] = 128'hae2d8a571e03ac9c9eb76fac45af8e51;
            block_array[2] = 128'h30c81c46a35ce4110000000000000000; // Padded via MACBlockPrep

            run_test(
                "NIST SP 800-38B Example 3 (Len = 40, Multi-Block)",
                128'h2b7e151628aed2a6abf7158809cf4f3c,
                40,
                block_array,
                128'hdfa66747de9ae63030ca32611497c827
            );
        end

        $display("\n==================================================");
        $display("=== All Testbench Vectors Completed Successfully ===");
        $display("==================================================");
        $finish;
    end

endmodule