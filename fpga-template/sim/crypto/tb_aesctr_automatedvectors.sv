module tb_aes_ctr_automatedvectors();

    parameter string FILE = "/users/students/r1043512/beetle7/fpga-template/sim/crypto/ctr_vectors.txt";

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
    int total_tests = 0;
    int fail_count = 0;
    int block_count = 0;
    int block_fail = 0;

    // DUT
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

    // 100 MHz clock
    always #5 clk = ~clk; 

    // TASK: start a new CTR message with its own key and nonce
    task automatic start_session(
        input logic [127:0] k,
        input logic [127:0] n
        );

        // Wait until the previous message is completely finished
        while (busy !== 1'b0) begin
            @(negedge clk);
        end

        @(negedge clk);
        key = k;
        nonce_in = n;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
    endtask

    // TASK: send one block and check its ciphertext
    task automatic run_block(
        input logic [127:0] plaintext,
        input logic [127:0] expected,
        input logic is_last,
        input logic [4:0] valid_bytes,
        input int vec_id,
        input int blk_id,
        output logic correct
        );

        block_count++;

        // Wait until the input interface is ready
        while (data_in_ready !== 1'b1) begin
            @(negedge clk);
        end

        // Apply input data
        @(negedge clk);
        data_in= plaintext;
        data_in_valid = 1'b1;
        last_block = is_last;
        last_bytes = valid_bytes;

        // Wait for the input handshake
        do begin
            @(posedge clk);
        end while (!data_in_ready);

        // Remove input
        @(negedge clk);
        data_in_valid = 1'b0;
        last_block = 1'b0;
        data_in = 128'h0;

        // Wait for the output
        while (data_out_valid !== 1'b1) begin
            @(posedge clk);
        end

        #1;

        // Compare
        correct = (data_out === expected);
        if (!correct) begin
            block_fail++;
            $display("[MSG %0d, BLOCK %0d] FAILED | last=%0b bytes=%0d",
                     vec_id, blk_id, is_last, valid_bytes);
            $display("Expected: %h", expected);
            $display("Got: %h", data_out);
        end

        @(negedge clk);
    endtask

    // Main test sequence
    initial begin
        int file_handle;
        int items_read;
        logic [127:0] file_key;
        logic [127:0] nonce;
        logic [127:0] plaintext;
        logic [127:0] ciphertext_exp;
        int num_blocks;
        int last_block_byte_count;
        logic is_last_block;
        logic block_passed;
        logic message_passed;

        // 1. Initialise signals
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

        // 2. Open the vector file
        file_handle = $fopen(FILE, "r");
        if (file_handle == 0)
            $fatal(1, "Could not open '%s'",FILE);

        // 3. Release Reset
        #20;
        rst = 0;
        #20;

        $display("==============================================");
        $display("AES-CTR verification: %s", FILE);
        $display("==============================================");

        // 4. One loop iteration = one message from the file
        forever begin
            // Header line: key nonce blocks_in_message last_block_byte_count
            items_read = $fscanf(file_handle, "%h %h %d %d\n", file_key, nonce, num_blocks, last_block_byte_count);
            if (items_read != 4) break;

            total_tests++;
            message_passed = 1'b1;

            start_session(file_key, nonce);

            // Block lines: plaintext ciphertext
            for (int block_index = 0; block_index < num_blocks; block_index++) begin
                items_read = $fscanf(file_handle, "%h %h\n", plaintext, ciphertext_exp);
                if (items_read != 2)
                    $fatal(1, "File ended in the middle of message %0d", total_tests);

                is_last_block = (block_index == num_blocks - 1);

                run_block(plaintext, ciphertext_exp,
                          is_last_block,
                          is_last_block ? last_block_byte_count[4:0] : 5'd16,   // full blocks: 16 bytes
                          total_tests, block_index,
                          block_passed);

                if (!block_passed) message_passed = 1'b0;
            end

            if (!message_passed) begin
                fail_count++;
                $display("message %0d FAILED (key=%h nonce=%h, %0d blocks, last_bytes=%0d)",
                         total_tests, file_key, nonce,
                         num_blocks, last_block_byte_count);
            end

            if (total_tests % 100 == 0)
                $display("%0d messages done", total_tests);
        end

        $fclose(file_handle);

        // 5. Let the last message finish
        wait (busy == 1'b0);
        #20;

        // 6. Summary
        $display("");
        $display("==============================================");
        $display("AES-CTR VERIFICATION SUMMARY");
        $display("==============================================");
        $display("Messages : %0d tested, %0d failed", total_tests, fail_count);
        $display("Blocks : %0d tested, %0d failed", block_count, block_fail);
        $display("==============================================");

        if (total_tests == 0)
            $display("NO VECTORS READ");
        else if (fail_count == 0)
            $display("ALL TESTS PASSED");
        else
            $display("NOT ALL TESTS PASSED");

        $finish;
    end
endmodule