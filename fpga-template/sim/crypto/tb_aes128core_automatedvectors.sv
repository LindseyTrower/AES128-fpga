`timescale 1ns / 1ps

module tb_aes128_core_automatedvectors();

    parameter string FILE = "../../../../../sim/crypto/core_vectors.txt";

    // Testbench signals
    logic clk;
    logic rst;
    logic start;
    logic [127:0] key;
    logic [127:0] data_in;
    logic [127:0] data_out;
    logic done;

    // Statistics
    int total_tests = 0;
    int fail_count = 0;

    // DUT
    aes128_core_32bit u_dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .key(key),
        .data_in(data_in),
        .data_out(data_out),
        .done(done)
    );

    // 100 MHz clock
    always #5 clk = ~clk;

    // TASK: encrypt one block and check its ciphertext
    task automatic run_test(
        input logic [127:0] test_key,
        input logic [127:0] plaintext,
        input logic [127:0] expected,
        input int vec_id,
        output logic correct
        );

        // Wait until the previous operation is finished
        while (done !== 1'b0) begin
            @(negedge clk);
        end

        // Apply inputs and pulse start for one cycle
        @(negedge clk);
        key = test_key;
        data_in = plaintext;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;

        // Wait for the output
        @(posedge done);
        #1;

        // Compare
        correct = (data_out === expected);
        if (!correct) begin
            $display("[VECTOR %0d] FAILED", vec_id);
            $display("Key: %h", test_key);
            $display("Plaintext: %h", plaintext);
            $display("Expected: %h", expected);
            $display("Got: %h", data_out);
        end
    endtask

    // Main test sequence
    initial begin
        int file_handle;
        int items_read;
        logic [127:0] file_key;
        logic [127:0] plaintext;
        logic [127:0] ciphertext_exp;
        logic vector_passed;

        // 1. Initialise signals
        clk = 0;
        rst = 1;
        start = 0;
        key = 128'h0;
        data_in = 128'h0;

        // 2. Open the vector file
        file_handle = $fopen(FILE, "r");
        if (file_handle == 0)
            $fatal(1, "Could not open '%s'", FILE);

        // 3. Release Reset
        #20;
        rst = 0;
        #20;

        $display("==============================================");
        $display("AES-128 core (32-bit) verification: %s", FILE);
        $display("==============================================");

        // 4. One loop iteration = one line from the file: key plaintext ciphertext
        forever begin
            items_read = $fscanf(file_handle, "%h %h %h\n", file_key, plaintext, ciphertext_exp);
            if (items_read != 3)
                break;
            total_tests++;
            run_test(file_key, plaintext, ciphertext_exp, total_tests, vector_passed);
            if (!vector_passed)
                fail_count++;
        end

        $fclose(file_handle);
        #20;

        // 5. Summary
        $display("");
        $display("==============================================");
        $display("AES-128 CORE VERIFICATION SUMMARY");
        $display("==============================================");
        $display("Vectors : %0d tested, %0d failed", total_tests, fail_count);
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