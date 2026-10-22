`timescale 1ns / 1ps

// name: LFSR_engine
// purpose: Combinational polynomial feedback computation - compute next state for given LFSR polynomial.
// methodology: Parallel XOR feedback using polynomial tap masks; outputs next 17-bit state from current state.

`include "Polynomials.vh"

module LFSR_engine (
    input  logic [16:0] current_state,
    input  logic [4:0]  poly_select,
    output logic [16:0] next_state
);

    logic [16:0] masked_state;
    logic feedback_bit;

    always_comb begin
        // Step 1: Apply polynomial mask (select tap positions)
        masked_state = current_state & POLYNOMIALS[poly_select];
        // Step 2: XOR reduction of ALL masked bits 
        feedback_bit = ^masked_state;
        // Step 3: Shift LEFT and insert feedback at LSB
        next_state = {current_state[15:0], feedback_bit};
    end
endmodule