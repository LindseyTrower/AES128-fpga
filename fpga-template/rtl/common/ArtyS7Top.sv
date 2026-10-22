`timescale 1ns / 1ps

// name: ArtyS7Top
// purpose: Board-level integration: clock generation, sensor I/O interfaces, LED status, and processing pipeline instantiation.

module ArtyS7Top (
    // Board clock and reset
    input  logic clk_in,
    input  logic reset_in,
    
    // TS4231 sensor pins (managed by SensorConfig)
    (* io_buffer_type = "none" *) inout  logic [3:0] PD_d,
  	(* io_buffer_type = "none" *) inout  logic [3:0] PD_envelope,
     
    // IO: UART (BAUD_RATE = 230400) 
    // SWIPT UART towards SWIPT MODULE
    input  logic SWIPT_uart_rx_out,
    output logic SWIPT_uart_tx_out,
    
    // CRYPTO UART towards host
    input  logic CRYPTO_uart_rx_out,
    output logic CRYPTO_uart_tx_out,
    
    // LH UART TX towards host
    output logic LH_uart_tx_out,
    
    // LH Sensors Debug LEDs
    output logic [3:0] led 
);
    
    // Useful Signals
    logic clk_48m;
    logic clk_locked;
    logic reset_sync;
    
    // SENSORS SIGNALS
    logic [3:0]  sensor_cfg_status;
    logic [3:0]  sensor_alive_status;
    logic        any_sensor_active;
    logic        LH_uart_active;
    logic [25:0] blink_counter;
    logic        blink_slow;
    logic        led_rx_stretched;
    logic        led_tx_stretched;
    
    clk_wiz_48M clock_wiz_inst
    (
      .clk_in1(clk_in),           // Board Clock
      .reset(reset_in),           // External reset
      .clk_out1(clk_48m),         // 48MHz output (core clock)
      .locked(clk_locked)         // Clock stable indicator
    );
    
    always_ff @(posedge clk_48m or posedge reset_in) begin
      if (reset_in) begin
        reset_sync    <= 1'b1;
        blink_counter <= '0;
      end else begin
        reset_sync    <= !clk_locked;
        blink_counter <= blink_counter + 1;
      end
    end
    
    assign blink_slow = blink_counter[24];
    
    logic [3:0] d_clean;
    logic [3:0] e_clean;

    // Config the sensors and connect them
    genvar i;
    generate
        for (i = 0; i < 4; i++) begin : sensor_io
            SensorConfig sensor_cfg_inst (
                .clk(clk_48m),
                .reset(reset_sync),
                .pin_d(PD_d[i]),
                .pin_e(PD_envelope[i]),
                .clean_d_out(d_clean[i]),
                .clean_e_out(e_clean[i]),
                .is_configured(sensor_cfg_status[i]),
                .is_alive(sensor_alive_status[i])
            );
        end
    endgenerate

    // -------------------------------------
    // LH Module
    /*
    LighthouseTOP instance_name (
      .clk(clk_48m),        
      .reset(reset_sync),   
      
      .PD_d_in(d_clean),
      .PD_envelope_in(e_clean),
    
      .uart_tx_pin(LH_uart_tx_out),
    );
    */
    
    // -------------------------------------
    // CRYPTO Module
    /*
    module_name instance_name (
      .clk(clk_48m),        
      .reset(reset_sync),   
      
      .in_uart_rx(SWIPT_uart_rx_out),
      .in_uart_tx(SWIPT_uart_tx_out),
        
      .out_uart_rx(CRYPTO_uart_rx_out),
      .out_uart_tx(CRYPTO_uart_tx_out),
    );
    */
    
    // -------------------------------------
    // Visual Debug
    
    // Detect Activity
    assign any_sensor_active = |(~e_clean);
    // UART TX is Idle High. Invert to see if it is '0'.
    assign LH_uart_active = ~LH_uart_tx_out;

    // Stretch Pulses (20ms visibility)
    LEDPulseStretcher #(.STRETCH_MS(20)) rx_vis (
        .clk(clk_48m), 
        .reset(reset_sync),
        .signal_in(any_sensor_active), 
        .led_out(led_rx_stretched)
    );
    
    LEDPulseStretcher #(.STRETCH_MS(20)) tx_vis (
        .clk(clk_48m), 
        .reset(reset_sync),
        .signal_in(LH_uart_active), 
        .led_out(led_tx_stretched)
    );

    // LED 0: ON = Sensors powered on
    assign led[0] = (&sensor_alive_status) ? 1'b1 : (|sensor_alive_status) ? blink_slow : 1'b0;
    // LED 1: ON = All Configured 
    assign led[1] = (&sensor_cfg_status) ? 1'b1 : (|sensor_cfg_status) ? blink_slow : 1'b0;
    // LED 2: Blink = Sensor Data Received
    assign led[2] = led_rx_stretched;
    // LED 3: Blink = LH UART Data sent
    assign led[3] = led_tx_stretched;
    
endmodule