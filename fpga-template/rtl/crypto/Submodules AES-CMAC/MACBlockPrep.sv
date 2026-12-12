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
            M_out = K1 ^ M;             // complete last block
        end
        else begin
            M_out = K2 ^ padded;        // incomplete last block
        end
    end
endmodule
