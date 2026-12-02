`timescale 1ns/1ps

module tb_MACGeneration;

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

    // Instantiate the DUT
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
    task send_block(input logic [127:0] block_data);
    begin
        @(negedge clk);
        blk_data = block_data;
        blk_valid = 1'b1;

        do @(posedge clk);
        while (!blk_ready);

        @(negedge clk);
        blk_valid = 1'b0;
        blk_data = '0;
    end
    endtask

    // Reusable test execution task
    task run_test(
        input logic [127:0] test_key,
        input int test_mlen,
        input logic [127:0] blocks [],
        input logic [127:0] expected_tag
    );
        int num_blocks;
        int i;
        begin
            $display("\n--------------------------------------------------");
            $display("[%0t ns] Starting Test", $time);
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
            @(negedge clk);
            start = 1'b1; 
            @(negedge clk);
            start = 1'b0;

            // Number of blocks to send: an empty message still sends 1 block
            num_blocks = (test_mlen == 0) ? 1 : (test_mlen + 15) / 16;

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
                $display("[PASS]");
            end else begin
                $error("[FAIL]");
            end

            // Acknowledge tag receipt to return FSM to IDLE
            @(negedge clk);
            T_ready = 1'b1;
            @(negedge clk);
            T_ready = 1'b0;

            // Buffer cycles before next test
            repeat(5) @(negedge clk);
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

        // Release Reset
        #20;
        rst = 0;
        #20;

        // Test Vector 1: A single full block message of 16 bytes
        // Message M = 6bc1bee22e409f96e93d7e117393172a
        // Masterkey K = 2b7e151628aed2a6abf7158809cf4f3c
        begin
            logic [127:0] message_blocks[1];
            message_blocks[0] = 128'h6bc1bee22e409f96e93d7e117393172a;

            run_test(
                128'h2b7e151628aed2a6abf7158809cf4f3c,
                16,
                message_blocks,
                128'h070a16b46b4d4144f79bdd9dd04a287c
            );
        end

        // Test Vector 2: Multi-Block Message (Len = 40 bytes => 3 blocks, of which 2 full and 1 partial (8 bytes))
        // Message M = 6bc1bee22e409f96e93d7e117393172a ae2d8a571e03ac9c9eb76fac45af8e51 30c81c46a35ce411
        // Masterkey K = 2b7e151628aed2a6abf7158809cf4f3c

        begin
            logic [127:0] message_blocks[3];
            message_blocks[0] = 128'h6bc1bee22e409f96e93d7e117393172a;
            message_blocks[1] = 128'hae2d8a571e03ac9c9eb76fac45af8e51;
            message_blocks[2] = 128'h30c81c46a35ce4110000000000000000;

            run_test(
                128'h2b7e151628aed2a6abf7158809cf4f3c,
                40,
                message_blocks,
                128'hdfa66747de9ae63030ca32611497c827
            );
        end

        // Test Vector 3: Empty message (MLen = 0)
        begin
            logic [127:0] message_blocks[1];
            message_blocks[0] = '0;

            run_test(
                128'h2b7e151628aed2a6abf7158809cf4f3c,
                0,
                message_blocks,
                128'hbb1d6929e95937287fa37d129b756746
            );
        end

        // Test Vector 4: 4 full blocks
        begin
            logic [127:0] message_blocks[4];
            message_blocks[0] = 128'h6bc1bee22e409f96e93d7e117393172a;
            message_blocks[1] = 128'hae2d8a571e03ac9c9eb76fac45af8e51;
            message_blocks[2] = 128'h30c81c46a35ce411e5fbc1191a0a52ef;
            message_blocks[3] = 128'hf69f2445df4f9b17ad2b417be66c3710;

            run_test(
                128'h2b7e151628aed2a6abf7158809cf4f3c,
                64,
                message_blocks,
                128'h51f0bebf7e3b9d92fc49741779363cfe
            );
        end
        $finish;
    end
endmodule