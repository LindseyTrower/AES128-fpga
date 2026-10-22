// name: SensorConfig
// purpose: Interface FPGA logic to TS4231 sensor via bidirectional open-drain I/O pins using IOBUFs.
// methodology: IOBUF instantiation for D and E pins; instantiates TS4231Configurator for sensor initialization.

`timescale 1ns / 1ps

module SensorConfig (
    input  logic clk,
    input  logic reset,
    
    // Physical bidirectional pins (Arty pins)
    inout  wire pin_d,
    inout  wire pin_e,
    
    // Clean signals to Lighthouse Logic
    output logic clean_d_out,
    output logic clean_e_out,
    output logic is_configured,
    output logic is_alive 
);

    logic configured;
    logic sensor_alive;
    assign is_configured = configured;
    assign is_alive = sensor_alive;
    
    // Internal signals for IOBUFs
    logic d_drive, d_oe; 
    logic e_drive, e_oe;
    logic d_read;
    logic e_read;
    
    // Input = FROM FPGA  | Output = TO FPGA | T HIGH = READ
    // Ref : https://docs.amd.com/r/2020.2-English/ug953-vivado-7series-libraries/IOBUF
    IOBUF iobuf_d (.IO(pin_d), .I(d_drive), .O(d_read), .T(~d_oe)); 
    IOBUF iobuf_e (.IO(pin_e), .I(e_drive), .O(e_read), .T(~e_oe));
    
    logic [15:0] debug_read_val;
    logic [5:0]  debug_fsm_state;
    logic debug_tick;

    // Configurator Instance
    TS4231Configurator config_inst (
        .clk(clk),
        .reset(reset),
        .configured(configured),
        .sensor_alive(sensor_alive),
        
        .d_in(d_read),             
        .d_out(d_drive),
        .d_oe(d_oe),
        
        .e_in(e_read),
        .e_out(e_drive),
        .e_oe(e_oe),
        
        .dbg_read_val(debug_read_val),
        .dbg_state(debug_fsm_state),
        .dbg_tick(debug_tick)
    );

    // Clean Output 
    assign clean_d_out = configured ? d_read : 1'b0;
    assign clean_e_out = configured ? e_read : 1'b1; // If not configured: Force High (Inactive envelope)

endmodule