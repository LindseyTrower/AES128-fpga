`timescale 1ns/1ps

module aes_ctr (
    input wire clk,
    input wire rst,                     // Active-high reset
    input wire start,                   // Pulse to initialize a new stream
    input wire [127:0] key,             // 128-bit master key
    input wire [127:0] nonce_in,        // Initial counter/nonce(= number + once) block
    
    // Input Stream Interface
    input wire [127:0] data_in,         // Incoming data block
    input wire data_in_valid,           // flag/boolean indicating if valid data is present
    input wire last_block,              // flag/boolean indicating when it is the final block being sent
    output wire data_in_ready,          // Output that shows it's ready for the next block
    
    // Output Stream Interface
    output reg [127:0] data_out,        // The processed output and its valid flag 
    output reg data_out_valid,          
    input wire data_out_ready,          // Tells the wrapper its ready to accept the output
    output wire busy                    // Goes high when the wrapper is processing a stream
);

    // FSM State Parameters + current and next states
    // The size of the state is two bits cause there are 4 possible states
    parameter IDLE = 2'b00;
    parameter PROCESS = 2'b01;
    parameter WAIT_AES = 2'b10;
    parameter OUTPUT_DATA = 2'b11;

    reg [1:0] state;
    reg [1:0] next_state;

    