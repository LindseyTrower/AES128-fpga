module invmixcolumns(
    input logic [127:0] in,
    output logic [127:0] out
);
    logic [7:0] b0, b1, b2, b3;
    logic [7:0] b4, b5, b6, b7;
    logic [7:0] b8, b9, b10, b11;
    logic [7:0] b12, b13, b14, b15;

    function [7:0] mul9(input [7:0] b);
        mul9 =  xtime(xtime(xtime(b))) ^ b;
    endfunction

    function [7:0] mulb(input [7:0] b);
        mulb =  xtime(xtime(xtime(b))) ^ xtime(b) ^ b;
    endfunction

    function [7:0] muld(input [7:0] b);
        muld =  xtime(xtime(xtime(b))) ^ xtime(xtime(b)) ^ b;
    endfunction

    function [7:0] mule(input [7:0] b);
        mule =  xtime(xtime(xtime(b))) ^ xtime(xtime(b)) ^ stime(b);
    endfunction

    out = {
        mule(b0) ^ mulb(b1) ^ muld(b2) ^ mul9(b3),
        mul9(b4) ^ mule(b5) ^ mulb(b6) ^ muld(b7),
        muld(b8) ^ mul9(b9) ^ mule(b10) ^ mulb(b11),
        mulb(b12) ^ muld(b13) ^ mul9(b14) ^ mule(b15),    
    };
endmodule