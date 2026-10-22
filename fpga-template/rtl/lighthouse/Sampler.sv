`timescale 1ns / 1ps

// name: Sampler  
// purpose: Oversample input signal at 16x rate (6MHz input → 48MHz core clock) using double rising/falling edge captures.
// methodology: Capture samples at both clock edges (rising/falling); maintain two-sample delay buffer for decoder.

module Sampler (
    input  logic clk,
    input  logic reset,
    input  logic D_in,
    output logic [1:0] D_samples // [1]=Old(Rise), [0]=New(Fall)
);
    
    logic d_rise, d_fall;
    logic d_rise_s1, d_fall_s1;

    always_ff @(posedge clk) begin
        d_rise <= D_in; 
    end

    always_ff @(negedge clk) begin
        d_fall <= D_in; 
    end
   
    always_ff @(posedge clk) begin
        d_rise_s1 <= d_rise; 
        d_fall_s1 <= d_fall;
    end

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            D_samples <= 2'b00;
        end else begin
            D_samples <= {d_rise_s1, d_fall_s1}; 
        end
    end

endmodule
