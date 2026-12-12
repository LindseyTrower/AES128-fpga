// Tlen is 128 here so there is no need to truncate, if in the future 64 is chosen instead of 128, Tlen should be added as an input and the code should
// be adjusted accordingly
module MACVerification(
    input logic [127:0] T_gen,  // Generated tag
    input logic [127:0] T_rec,  // Received tag
    output logic valid          // Flag indicating if T_gen and T_rec match 
);
    assign valid = (T_gen == T_rec);
endmodule