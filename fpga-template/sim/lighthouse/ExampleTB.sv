`timescale 1ns / 1ps
// https://digilent.com/reference/programmable-logic/guides/simulation
// https://chipverify.com/verilog/verilog-syntax

// Import headers
`include "Polynomials.vh"

module ExampleTB;
    
    // Parameters
    localparam CLK_PERIOD = 20.833;  // (ns) 48MHz
    // ...
    
    // Useful tasks
    task automatic calculate_lfsr;
  	 	input [4:0]   poly_select;
  	 	input [16:0]  start_state;
  	 	input [16:0]  iterations;
  	 	output [16:0] end_state;

  	 	logic [16:0] current_state;
  	 	logic [16:0] next_state;
  	 	logic [16:0] masked_state;
  	 	logic   	 feedback_bit;

  	 	current_state = start_state;

  	 	for (int i = 0; i < iterations; i = i + 1) begin
  	 	 	masked_state = current_state & POLYNOMIALS[poly_select];
  	 	 	feedback_bit = ^masked_state;
  	 	 	next_state = {current_state[15:0], feedback_bit};
  	 	 	current_state = next_state;
  	 	end
  	 	end_state = current_state;
  	endtask
  	// ...
  	
  	// Signals
  	reg clk;
  	reg reset;
  	// ...
  	
  	always #(CLK_PERIOD/2) clk = ~clk;
  	
  	// DUT
  	/*
  	module_name dut(
  	     // ...
  	);
  	*/
  	
  	// Actual simulation
  	initial begin
  	   // ...
  	end
  	
endmodule
