// 64-bit parallel bit-sliced S-box layer using 64x sbox5_chi instances
`timescale 1ns / 1ps

module ascon_sbox_layer (
    input  logic [63:0] in0,
    input  logic [63:0] in1,
    input  logic [63:0] in2,
    input  logic [63:0] in3,
    input  logic [63:0] in4,
    output logic [63:0] out0,
    output logic [63:0] out1,
    output logic [63:0] out2,
    output logic [63:0] out3,
    output logic [63:0] out4
);

    genvar i;
    generate
        for (i = 0; i < 64; i = i + 1) begin : gen_sbox
            sbox5_chi u_sbox (
                .in0  (in0[i]),
                .in1  (in1[i]),
                .in2  (in2[i]),
                .in3  (in3[i]),
                .in4  (in4[i]),
                .out0 (out0[i]),
                .out1 (out1[i]),
                .out2 (out2[i]),
                .out3 (out3[i]),
                .out4 (out4[i])
            );
        end
    endgenerate

endmodule
