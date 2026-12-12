module SubKey(
    input logic [127:0] L,      // CIPH_K(0^128), encryption of an all-zero block (NIST SP 800-38B)
    output logic [127:0] K1,    // Subkey 1
    output logic [127:0] K2     // Subkey 2
);
    // Generate subkeys K1 and K2 based on the AES output
    assign K1 = (L[127] == 0) ? (L << 1) : ((L << 1)^128'h87);     // 128'h87 or R_b. In NIST SP-800 38b Rb-128 = 0^120 1000 0111
    assign K2 = (K1[127] == 0) ? (K1 << 1) : ((K1 << 1)^128'h87); 
endmodule
