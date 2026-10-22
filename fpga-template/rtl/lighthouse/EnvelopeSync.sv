`timescale 1ns / 1ps

// name: EnvelopeSync
// purpose: Synchronize async envelope signal and generate rising/falling edge detection pulses.

module EnvelopeSync (
    input logic clk,
    input logic reset,
    input logic envelope_in,       // E-pin signal

    output logic envelope_sync,    // Synchronized, active-low envelope level
    output logic envelope_falling, // 1-cycle pulse on 1 -> 0 transition
    output logic envelope_rising   // 1-cycle pulse on 0 -> 1 transition
);

    logic s1, s2, s2_prev;

    // 2-stage synchronizer + 1-stage history for edge detection
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            s1 <= 1'b1;         
            s2 <= 1'b1;
            s2_prev <= 1'b1;
        end else begin
            s1 <= envelope_in;
            s2 <= s1;
            s2_prev <= s2;   
        end
    end

    // Assign outputs
    assign envelope_sync = s2; 
    assign envelope_falling = s2_prev && !s2;
    assign envelope_rising  = !s2_prev && s2;

endmodule