`timescale 1ns / 1ps

// name: TS4231Configurator
// purpose: Initialize TS4231 Lighthouse sensor via I2C-like protocol on open-drain pins.
// methodology: State machine implements bit-level I2C operations; shifts configuration word and monitors responses.

module TS4231Configurator (
    input  logic clk,           // 48 MHz
    input  logic reset,
    
    // Physical Interface
    input  logic d_in,
    output logic d_out,
    output logic d_oe,          
    input  logic e_in,
    output logic e_out,
    output logic e_oe,

    // Status
    output logic configured,    
    output logic sensor_alive,
    
    // DEBUG PORTS 
    output logic [15:0] dbg_read_val,
    output logic [5:0]  dbg_state,
    output logic dbg_tick
);

    localparam CFG_WORD = 16'h392B;
    localparam TICK_MAX = 48; // 10us @ 48MHz
    
    logic tick;
    logic [8:0] tick_cnt; 
    
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            tick_cnt <= 0;
            tick <= 0;
        end else begin
            if (tick_cnt == TICK_MAX) begin
                tick_cnt <= 0;
                tick <= 1;
            end else begin
                tick_cnt <= tick_cnt + 1;
                tick <= 0;
            end
        end
    end

    // Internal Registers 
    logic [15:0] delay_cnt;
    logic [15:0] shift_reg;
    logic [4:0]  bit_idx;
    logic [15:0] read_val;
    logic r_configured, r_alive;

    // FSM State 
    typedef enum logic [5:0] {
        ST_BOOT, START, ST_WIG_1, ST_WIG_2, ST_WIG_3, ST_WIG_4, ST_WIG_5, ST_WAIT_WAKE, 
        ST_WR_SETUP_1, ST_WR_SETUP_2, ST_WR_SETUP_3, ST_WR_BIT, ST_WR_CLKH, ST_WR_CLKL,
        ST_WR_STOP_1, ST_WR_STOP_2, ST_WR_STOP_3, ST_WR_FLOAT,
        ST_RD_SETUP_0, ST_RD_SETUP_1, ST_RD_SETUP_2, ST_RD_SETUP_3, ST_RD_SETUP_4, ST_RD_SETUP_5, ST_RD_SETUP_6,
        ST_RD_CLKH, ST_RD_SAMP, ST_RD_CLKL,
        ST_RD_STOP_1, ST_RD_STOP_2, ST_RD_STOP_3, ST_RD_FLOAT,
        ST_EXIT_SETUP, ST_EXIT_E_LO, ST_EXIT_D_LO, ST_EXIT_E_HI, ST_EXIT_FLOAT,
        ST_VERIFY, ST_DONE, ST_RETRY
    } state_t;

    state_t state;
    
    // Connect Debug Outputs
    assign dbg_read_val = read_val;
    assign dbg_tick = tick;
    assign dbg_state = state;
    
    // Output
    assign configured = r_configured;
    assign sensor_alive = r_alive;
    
    // --- FSM ---
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= ST_BOOT;
            delay_cnt <= 10000; 
            shift_reg <= 0; bit_idx <= 0; read_val <= 0;
            r_configured <= 0; r_alive <= 0;
        end else if (tick) begin
            if (delay_cnt > 0) delay_cnt <= delay_cnt - 1;
            case (state)
                ST_BOOT: begin if (delay_cnt == 0) state <= START; end
                START: state <= ST_WIG_1; 
                ST_WIG_1: state <= ST_WIG_2; 
                ST_WIG_2: state <= ST_WIG_3; 
                ST_WIG_3: state <= ST_WIG_4; 
                ST_WIG_4: state <= ST_WIG_5; 
                ST_WIG_5: begin state <= ST_WAIT_WAKE; delay_cnt <= 100; end

                ST_WAIT_WAKE: begin if (delay_cnt == 0) state <= ST_WR_SETUP_1; end

                // Write Config
                ST_WR_SETUP_1: state <= ST_WR_SETUP_2; 
                ST_WR_SETUP_2: state <= ST_WR_SETUP_3;
                ST_WR_SETUP_3: begin shift_reg <= CFG_WORD; bit_idx <= 14; state <= ST_WR_BIT; end
                ST_WR_BIT:    state <= ST_WR_CLKH;
                ST_WR_CLKH:   state <= ST_WR_CLKL;
                ST_WR_CLKL:   begin
                    if (bit_idx == 0) state <= ST_WR_STOP_1;
                    else begin bit_idx <= bit_idx - 1; state <= ST_WR_BIT; end
                end

                ST_WR_STOP_1: state <= ST_WR_STOP_2;
                ST_WR_STOP_2: state <= ST_WR_STOP_3;
                ST_WR_STOP_3: state <= ST_WR_FLOAT;
                ST_WR_FLOAT:  state <= ST_RD_SETUP_0; 

                // Read Config
                ST_RD_SETUP_0: state <= ST_RD_SETUP_1; 
                ST_RD_SETUP_1: state <= ST_RD_SETUP_2; 
                ST_RD_SETUP_2: state <= ST_RD_SETUP_3; 
                ST_RD_SETUP_3: state <= ST_RD_SETUP_4; 
                ST_RD_SETUP_4: state <= ST_RD_SETUP_5; 
                ST_RD_SETUP_5: state <= ST_RD_SETUP_6; 
                ST_RD_SETUP_6: begin bit_idx <= 13; read_val <= 0; state <= ST_RD_CLKH; r_alive <= 1; end
                
                ST_RD_CLKH:    state <= ST_RD_SAMP;
                ST_RD_SAMP:    begin read_val <= {read_val[14:0], d_in}; state <= ST_RD_CLKL; end
                ST_RD_CLKL:    begin
                    if (bit_idx == 0) state <= ST_RD_STOP_1; 
                    else begin bit_idx <= bit_idx - 1; state <= ST_RD_CLKH; end
                end
                
                ST_RD_STOP_1: state <= ST_RD_STOP_2;
                ST_RD_STOP_2: state <= ST_RD_STOP_3;
                ST_RD_STOP_3: state <= ST_RD_FLOAT;
                ST_RD_FLOAT:  state <= ST_EXIT_SETUP;

                // Exit Sequence
                ST_EXIT_SETUP: state <= ST_EXIT_E_LO;
                ST_EXIT_E_LO:  state <= ST_EXIT_D_LO;
                ST_EXIT_D_LO:  state <= ST_EXIT_E_HI;
                ST_EXIT_E_HI:  state <= ST_EXIT_FLOAT;
                ST_EXIT_FLOAT: begin state <= ST_VERIFY; delay_cnt <= 10; end

                // Verify
                ST_VERIFY: begin
                    if (read_val[13:0] == CFG_WORD[13:0]) begin
                        if (delay_cnt == 0) begin r_configured <= 1; state <= ST_DONE; end
                    end else begin
                        delay_cnt <= 100; 
                        r_configured <= 0; r_alive <= 0; state <= ST_RETRY;
                    end
                end
                ST_DONE: ; 
                ST_RETRY: if (delay_cnt == 0) state <= ST_WIG_1;
                default: state <= ST_BOOT;
            endcase
        end
    end
    
    // --- Output ---
    always_comb begin
        d_out = 0; d_oe = 0; e_out = 0; e_oe = 0;
        case (state)
            ST_BOOT: begin d_oe = 0; e_oe = 0; end
            START:    begin e_out = 0; e_oe = 1; end 
            ST_WIG_1: begin e_out = 1; e_oe = 1; end 
            ST_WIG_2: begin e_out = 0; e_oe = 1; end 
            ST_WIG_3: begin e_out = 1; e_oe = 1; end 
            ST_WIG_4: begin d_out = 0; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_WIG_5: begin d_out = 1; d_oe = 1; e_out = 1; e_oe = 1; end
            
            ST_WAIT_WAKE: begin d_oe = 0; e_oe = 0; end 

            ST_WR_SETUP_1: begin d_out = 1; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_WR_SETUP_2: begin d_out = 0; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_WR_SETUP_3: begin e_out = 0; e_oe = 1; d_out = 0; d_oe = 1; end 
            ST_WR_BIT:   begin d_out = shift_reg[bit_idx]; d_oe = 1; e_out = 0; e_oe = 1; end 
            ST_WR_CLKH:  begin d_out = shift_reg[bit_idx]; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_WR_CLKL:  begin d_out = shift_reg[bit_idx]; d_oe = 1; e_out = 0; e_oe = 1; end 

            ST_WR_STOP_1: begin d_out = 0; d_oe = 1; e_out = 0; e_oe = 1; end 
            ST_WR_STOP_2: begin d_out = 0; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_WR_STOP_3: begin d_out = 1; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_WR_FLOAT:  begin d_oe = 0; e_oe = 0; end 

            ST_RD_SETUP_0: begin d_out = 1; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_RD_SETUP_1: begin d_out = 0; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_RD_SETUP_2: begin d_out = 0; d_oe = 1; e_out = 0; e_oe = 1; end 
            ST_RD_SETUP_3: begin d_out = 1; d_oe = 1; e_out = 0; e_oe = 1; end 
            ST_RD_SETUP_4: begin d_out = 1; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_RD_SETUP_5: begin d_oe = 0; e_out = 1; e_oe = 1; end 
            ST_RD_SETUP_6: begin d_oe = 0; e_out = 0; e_oe = 1; end 

            ST_RD_CLKH:  begin d_oe = 0; e_out = 1; e_oe = 1; end 
            ST_RD_SAMP:  begin d_oe = 0; e_out = 1; e_oe = 1; end 
            ST_RD_CLKL:  begin d_oe = 0; e_out = 0; e_oe = 1; end 
            
            ST_RD_STOP_1: begin d_out = 0; d_oe = 1; e_out = 0; e_oe = 1; end 
            ST_RD_STOP_2: begin d_out = 0; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_RD_STOP_3: begin d_out = 1; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_RD_FLOAT:  begin d_oe = 0; e_oe = 0; end 
            
            ST_EXIT_SETUP: begin d_out = 1; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_EXIT_E_LO:  begin d_out = 1; d_oe = 1; e_out = 0; e_oe = 1; end 
            ST_EXIT_D_LO:  begin d_out = 0; d_oe = 1; e_out = 0; e_oe = 1; end 
            ST_EXIT_E_HI:  begin d_out = 0; d_oe = 1; e_out = 1; e_oe = 1; end 
            ST_EXIT_FLOAT: begin d_oe = 0; e_oe = 0; end 

            ST_DONE, ST_VERIFY: begin d_oe = 0; e_oe = 0; end 
        endcase
    end
endmodule