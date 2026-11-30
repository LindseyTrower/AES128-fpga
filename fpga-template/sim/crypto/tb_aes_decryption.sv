`timescale 1ns / 1ps

module tb_aes_decryption_core();

    // Signals for the DUT
    logic clk;
    logic rst;
    logic start;
    logic [127:0] key;
    logic [127:0] data_in;
    logic [127:0] data_out;
    logic done;

    // The cipher key of the current test vector
    logic [127:0] cipher_key;

    // Statistics
    integer pass_count;
    integer fail_count;
    integer total_tests;

    // Instantiate the device under test
    aes128_decryption uut(
        .clk(clk),
        .rst(rst),
        .start(start),
        .key(key),
        .data_in(data_in),
        .data_out(data_out),
        .done(done)
    );

    logic [127:0] tb_round_key [0:10];
    assign tb_round_key[0] = cipher_key;

    genvar r;
    generate
        for (r = 1; r <= 10; r++) begin
            localparam logic [3:0] ROUND_NUM = r;
            key_expansion u_key_exp(
                .key_in(tb_round_key[r-1]),
                .round(ROUND_NUM),
                .key_out(tb_round_key[r])
            );
        end
    endgenerate

    assign key = tb_round_key[10];

    // Clock Generation: 100 MHz (10ns period)
    always #5 clk = ~clk;

    // TASK: Apply inputs, start decryption and check output
    task run_test(
        input [127:0] test_key,
        input [127:0] ciphertext,
        input [127:0] expected_plaintext
    );
    begin
        total_tests = total_tests + 1;

        // Wait until the previous operation is finished
        while (done !== 1'b0)
            @(negedge clk);

        // Apply test inputs and pulse start
        @(negedge clk);
        cipher_key = test_key;
        data_in = ciphertext;
        start = 1;
        @(negedge clk);
        start = 0;

        // Wait until decryption is completed
        @(posedge done);
        #1;

        // Compare output
        if (data_out === expected_plaintext) begin
            $display("[TEST %0d] PASSED", total_tests);
            pass_count = pass_count + 1;
        end
        else begin
            $display("[TEST %0d] FAILED | Expected: %h | Got: %h",
                     total_tests, expected_plaintext, data_out);
            fail_count = fail_count + 1;
        end
        #20;
    end
    endtask

    initial begin
        // 1. Initialize Signals
        clk = 0;
        rst = 1;
        start = 0;
        cipher_key = 128'h0;
        data_in = 128'h0;

        pass_count = 0;
        fail_count = 0;
        total_tests = 0;

        // Release Reset
        #20;
        rst = 0;
        #20;

        $display("==============================================");
        $display("Starting AES-128 Decryption Core Verification");
        $display("==============================================");

        // Vectors are (cipher key, ciphertext, expected plaintext): the encryption
        // core's vectors run in reverse.

        // TEST VECTOR 1: NIST SP 800-38A Appendix F.1.2 (ECB-AES128.Decrypt), Block #1
        run_test(
            128'h2b7e151628aed2a6abf7158809cf4f3c,
            128'h3ad77bb40d7a3660a89ecaf32466ef97,
            128'h6bc1bee22e409f96e93d7e117393172a
        );

        // TEST VECTOR 2: NIST SP 800-38A Appendix F.1.2 (ECB-AES128.Decrypt), Block #2
        run_test(
            128'h2b7e151628aed2a6abf7158809cf4f3c,
            128'hf5d3d58503b9699de785895a96fdbaaf,
            128'hae2d8a571e03ac9c9eb76fac45af8e51
        );

        // TEST VECTOR 3: NIST SP 800-38A Appendix F.1.2 (ECB-AES128.Decrypt), Block #3
        run_test(
            128'h2b7e151628aed2a6abf7158809cf4f3c,
            128'h43b1cd7f598ece23881b00e3ed030688,
            128'h30c81c46a35ce411e5fbc1191a0a52ef
        );

        // TEST VECTOR 4: NIST SP 800-38A Appendix F.1.2 (ECB-AES128.Decrypt), Block #4
        run_test(
            128'h2b7e151628aed2a6abf7158809cf4f3c,
            128'h7b0c785e27e8ad3f8223207104725dd4,
            128'hf69f2445df4f9b17ad2b417be66c3710
        );

        // Summary
        $display("");
        $display("==============================================");
        $display("AES-128 DECRYPTION VERIFICATION SUMMARY");
        $display("==============================================");
        $display("Total Tests : %0d", total_tests);
        $display("Passed : %0d", pass_count);
        $display("Failed : %0d", fail_count);
        $display("==============================================");

        if (fail_count == 0)
            $display("ALL TESTS PASSED!");
        else
            $display("SOME TESTS FAILED!");
        $finish;
    end
endmodule
