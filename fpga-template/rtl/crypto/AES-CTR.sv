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

    // Temporary registers that hold the current and the next state
    reg [1:0] state, next_state;

    // Internal registers
    reg [127:0] ctr_reg;                // Keeps track of the active counter value
    reg [127:0] data_buffered;          // Temporary holders of tge incoming data block when the AES-core is working
    reg last_buffered;

    // Signals from the AES-128 core
    reg aes_start;
    reg [127:0] aes_data_in;
    wire [127:0] aes_data_out;
    wire aes_done;

    // Instantiate the verified AES-128 core
    aes128_core u_aes_core (
        .clk(clk),
        .rst(rst),
        .start(aes_start),
        .key(key),
        .data_in(aes_data_in),
        .data_out(aes_data_out),
        .done(aes_done)
    );

    assign busy = (state != IDLE);
    assign data_in_ready = (state == IDLE) || (state == PROCESS);
    // State Register, every time the clock ticks or reset goes high it updates the 
    // current state to the next state
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
        end else begin
            state <= next_state;
        end
    end
endmodule