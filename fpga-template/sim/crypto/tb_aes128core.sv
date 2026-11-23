`timescale 1ns / 1ps

module tb_aes128_core #(parameter int CORE = 0)();      // 0: aes128_core (FSM-based), 1: aes128_core_unrolled (fully unrolled), 2: aes128_core_32bit (32-bit datapath)

    // Signals for the DUT
    logic clk;
    logic rst;
    logic start;
    logic [127:0] key;
    logic [127:0] data_in;
    logic [127:0] data_out;
    logic done;

    integer pass_count;
    integer fail_count;
    integer total_tests;

    // Instantiate the Unit Under Test (UUT)
    generate
        if (CORE == 1) begin : dut
            aes128_core_unrolled uut(
                .clk(clk),
                .rst(rst),
                .start(start),
                .key(key),
                .data_in(data_in),
                .data_out(data_out),
                .done(done)
            );
        end else if (CORE == 2) begin : dut
            aes128_core_32bit uut(
                .clk(clk),
                .rst(rst),
                .start(start),
                .key(key),
                .data_in(data_in),
                .data_out(data_out),
                .done(done)
            );
        end else begin : dut
            aes128_core uut(
                .clk(clk),
                .rst(rst),
                .start(start),
                .key(key),
                .data_in(data_in),
                .data_out(data_out),
                .done(done)
            );
        end
    endgenerate

    // Clock Generation: 100 MHz (10ns period)
    always #5 clk = ~clk;

    // TASK: Apply inputs, start encryption and check output
    task run_test(
        input [127:0] test_key,
        input [127:0] plaintext,
        input [127:0] expected_ciphertext
    );
    begin
        total_tests = total_tests + 1;

        // Wait until the previous operation is finished
        while (done !== 1'b0)
            @(negedge clk);

        // Apply test inputs
        @(negedge clk);
        key = test_key;
        data_in = plaintext;
        start = 1;

        // Deactivate start after one clock cycle
        @(negedge clk);
        start = 0;

        // Wait until encryption is completed
        @(posedge done);
        #1; // Stabilization delay

        // Compare output
        if (data_out === expected_ciphertext) begin
            $display("[TEST %0d] PASSED", total_tests);
            pass_count = pass_count + 1;
        end
        else begin
            $display("[TEST %0d] FAILED | Expected: %h | Got: %h",
                     total_tests, expected_ciphertext, data_out);
            fail_count = fail_count + 1;
        end

        // Brief gap before the next test
        #20;

    end
    endtask

    initial begin
        // 1. Initialize Signals
        clk = 0;
        rst = 1;
        start = 0;
        key = 128'h0;
        data_in = 128'h0;

        pass_count = 0;
        fail_count = 0;
        total_tests = 0;

        // Apply Reset
        #20;
        rst = 0;
        #20;

        $display("==============================================");
        $display("Starting Multi-Vector AES-128 Core Verification");
        $display("Core under test: %s", (CORE == 1) ? "aes128_core_unrolled" :
                                        (CORE == 2) ? "aes128_core_32bit" : "aes128_core");
        $display("==============================================");


        // TEST VECTOR 1: NIST SP 800-38A Appendix F.1.1
        run_test(
            128'h2b7e151628aed2a6abf7158809cf4f3c,
            128'h6bc1bee22e409f96e93d7e117393172a,
            128'h3ad77bb40d7a3660a89ecaf32466ef97
        );


        // TEST VECTOR 2: NIST SP 800-38A Appendix F.1.2
        run_test(
            128'h2b7e151628aed2a6abf7158809cf4f3c,
            128'hae2d8a571e03ac9c9eb76fac45af8e51,
            128'hf5d3d58503b9699de785895a96fdbaaf
        );


        // TEST VECTOR 3: NIST SP 800-38A Appendix F.1.3
        run_test(
            128'h2b7e151628aed2a6abf7158809cf4f3c,
            128'h30c81c46a35ce411e5fbc1191a0a52ef,
            128'h43b1cd7f598ece23881b00e3ed030688
        );


        // TEST VECTOR 4: NIST SP 800-38A Appendix F.1.4
        run_test(
            128'h2b7e151628aed2a6abf7158809cf4f3c,
            128'hf69f2445df4f9b17ad2b417be66c3710,
            128'h7b0c785e27e8ad3f8223207104725dd4
        );


        // TEST VECTOR 5: All-zero key and plaintext
        run_test(
            128'h00000000000000000000000000000000,
            128'h00000000000000000000000000000000,
            128'h66e94bd4ef8a2c3b884cfa59ca342b2e
        );


        // TEST VECTOR 6: Zero key and all-ones plaintext
        run_test(
            128'h00000000000000000000000000000000,
            128'hffffffffffffffffffffffffffffffff,
            128'h3f5b8cc9ea855a0afa7347d23e8d664e
        );


        // TEST VECTOR 7: All-ones key and zero plaintext
        run_test(
            128'hffffffffffffffffffffffffffffffff,
            128'h00000000000000000000000000000000,
            128'ha1f6258c877d5fcd8964484538bfc92c
        );


        // TEST VECTOR 8: All-ones key and plaintext
        run_test(
            128'hffffffffffffffffffffffffffffffff,
            128'hffffffffffffffffffffffffffffffff,
            128'hbcbf217cb280cf30b2517052193ab979
        );


        // TEST VECTOR 9: Incrementing key and zero plaintext
        run_test(
            128'h000102030405060708090a0b0c0d0e0f,
            128'h00000000000000000000000000000000,
            128'hc6a13b37878f5b826f4f8162a1c8d879
        );


        // TEST VECTOR 10: Zero key and incrementing plaintext
        run_test(
            128'h00000000000000000000000000000000,
            128'h000102030405060708090a0b0c0d0e0f,
            128'h7aca0fd9bcd6ec7c9f97466616e6a282
        );


        // TEST VECTOR 11: Alternating bits
        run_test(
            128'haaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa,
            128'h55555555555555555555555555555555,
            128'h5a7efe3965060f8f531935f9efb7bfc5
        );


        // TEST VECTOR 12: Single high bit
        run_test(
            128'h80000000000000000000000000000000,
            128'h80000000000000000000000000000000,
            128'hc689647194719ec2f8af7d186ca3ba7c
        );


        // Final verification summary
        $display("");
        $display("==============================================");
        $display("AES-128 VERIFICATION SUMMARY");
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
