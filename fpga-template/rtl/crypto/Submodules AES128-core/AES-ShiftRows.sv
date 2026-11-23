/*  The second step of a round of AES is ShiftRows
    The 16 bytes of the AES state are arranged as a 4x4 matrix of bytes, then the following operations are done: 
    Row 0: no shift, Row 1: shift left by 1, Row 2: shift left by  2, Row 3: shift left by 3.
*/
module aes_shiftrows(
    input logic [127:0] in,
    output logic [127:0] out
);
    assign out = {
        in[127:120], in[87:80], in[47:40], in[7:0],
        in[95:88], in[55:48], in[15:8], in[103:96],
        in[63:56], in[23:16], in[111:104], in[71:64],
        in[31:24], in[119:112], in[79:72], in[39:32]
    };
endmodule
