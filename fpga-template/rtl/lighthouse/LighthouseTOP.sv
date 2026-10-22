`timescale 1ns / 1ps

// name: This is a reference, any change is allowed

module LighthouseTOP (
  	input  logic clk,
  	input  logic reset, // Active-high
  	
  	// FrontEnd sensor inputs (4 channels)
  	input logic [3:0] PD_d_in,
  	input logic [3:0] PD_envelope_in,
  	
  	output logic uart_tx_pin
);
    
  	// --- Internal Global Timer ---
  	logic [23:0] global_timestamp;
  	always_ff @(posedge clk or posedge reset) begin
  	 	if (reset) begin
  	 	 	global_timestamp <= 24'h0;
  	 	end else begin
  	 	 	global_timestamp <= global_timestamp + 1;
  	 	end
  	end

    // TEMPLATE OF PARALLEL INSTANTIATIONS
    /*
  	genvar i;
  	generate
  	 	for (i = 0; i < 4; i = i + 1) begin : generation_name
  	 	 	
  	 	 	module_name instance_name (
                .clk(clk),
                .reset(reset),
                
                .D_in(PD_d_in[i]),
                .envelope_in(PD_envelope_in[i]),
                .sensor_id(i[1:0]),
                .global_timestamp(global_timestamp)
                
                // ...
            );
  	 	 	
  	 	    // ...
  	 	    
  	 	end
  	endgenerate
    */
    
    // ...

endmodule