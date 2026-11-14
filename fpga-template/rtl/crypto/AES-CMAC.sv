module SubKey(
    input logic [127:0] L,      // Data_in from the aes_core (NIST SP 800-38B recommends to name this L)
    output logic [127:0] K1,    // Subkey 1
    output logic [127:0] K2     // Subkey 2
);
    // Generate subkeys K1 and K2 based on the AES output
    assign K1 = (L[127] == 0) ? (L << 1) : ((L << 1)^128'h87);     // 128'h87 or R_b
    assign K2 = (K1[127] == 0) ? (K1 << 1) : ((K1 << 1)^128'h87); 
endmodule

module MACBlockPrep(
    input logic [127:0] M,      // The current block of the message
    input logic [127:0] K1,     // Subkey 1
    input logic [127:0] K2,     // Subkey 2
    input logic last,           // Flag if this is the final (in)complete block
    input logic [4:0] bytes,    // Valid bytes in the last block ranging from 0 to 16
    output logic [127:0] M_out  // The block to XOR into the running value C(i-1) before the AES call
);
    logic [127:0] padded;
    always_comb begin
        for (int i = 0; i < 16; i++) begin
            if (i < bytes) begin
                padded[127-8*i -: 8] = M[127-8*i -: 8];
            end
            else if (i == bytes) begin 
                padded[127-8*i -: 8] = 8'h80;
            end
            else begin
                padded[127-8*i -: 8] = 8'h00;
            end
        end

        if (!last) begin
            M_out = M;
        end
        else if(bytes >= 16) begin
            M_out = K1 ^ M;             // complete block
        end
        else begin
            M_out = K2 ^ padded;        // incomplete block
        end
    end
endmodule

// Tlen is 128 here so there is no need to truncate, if in the future 64 is chosen ipv 128 Tlen should be added as an input and the code should
// be adjusted accordingly
module MACverification(
    input logic [127:0] T_gen,  // Generated tag
    input logic [127:0] T_rec,  // Recieved tag
    output logic valid          // Flag indicating if T_gen and T_rec match 
);
    assign valid = (T_gen == T_rec)
endmodule