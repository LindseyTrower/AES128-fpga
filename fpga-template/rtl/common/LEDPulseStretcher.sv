// name: LEDPulseStretcher
// purpose: Extend fast pulse inputs to visible duration for status LED indicators.
// methodology: Edge detector tracks rising edges; counter holds output high for configurable milliseconds.

`timescale 1ns / 1ps

module LEDPulseStretcher #(
    parameter int CLK_FREQ = 48_000_000,
    parameter real STRETCH_MS = 20.0 // 20ms blink duration
) (
    input  logic clk,
    input  logic reset,
    input  logic signal_in,  // The fast pulse to detect (active high)
    output logic led_out     // The stretched output
);

    // Calculate how many cycles to hold the LED high
    localparam int CYCLES = int'(CLK_FREQ * (STRETCH_MS / 1000.0));
    logic [$clog2(CYCLES):0] counter;
    logic active;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            counter <= '0;
            active <= 1'b0;
        end else begin
            if (signal_in) begin
                counter <= CYCLES[$clog2(CYCLES):0];
                active <= 1'b1;
            end else if (active) begin
                if (counter == 0) begin
                    active <= 1'b0;
                end else begin
                    counter <= counter - 1;
                end
            end
        end
    end

    assign led_out = active;

endmodule