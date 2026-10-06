// 5-bit Chi non-linear S-box slice (Joan Daemen)
`timescale 1ns / 1ps

module sbox5_chi (
    input  logic in0,
    input  logic in1,
    input  logic in2,
    input  logic in3,
    input  logic in4,
    output logic out0,
    output logic out1,
    output logic out2,
    output logic out3,
    output logic out4
);

    // 1. Input affine transform
    logic a0, a1, a2, a3, a4;
    assign a0 = in0 ^ in4;
    assign a1 = in1;
    assign a2 = in2 ^ in1;
    assign a3 = in3;
    assign a4 = in4 ^ in3;

    // 2. Non-linear Chi product (algebraic degree 2)
    logic t0, t1, t2, t3, t4;
    assign t0 = (~a0) & a1;
    assign t1 = (~a1) & a2;
    assign t2 = (~a2) & a3;
    assign t3 = (~a3) & a4;
    assign t4 = (~a4) & a0;

    logic c0, c1, c2, c3, c4;
    assign c0 = a0 ^ t1;
    assign c1 = a1 ^ t2;
    assign c2 = a2 ^ t3;
    assign c3 = a3 ^ t4;
    assign c4 = a4 ^ t0;

    // 3. Output affine transform
    assign out0 = c0 ^ c4;
    assign out1 = c1 ^ c0;
    assign out2 = ~c2;
    assign out3 = c3 ^ c2;
    assign out4 = c4;

endmodule
