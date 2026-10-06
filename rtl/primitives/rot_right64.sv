// 64-bit circular right rotator
`timescale 1ns / 1ps

module rot_right64 #(
    parameter int SHIFT = 0
) (
    input  logic [63:0] in,
    output logic [63:0] out
);

    localparam int S = SHIFT % 64;

    generate
        if (S == 0) begin : gen_no_shift
            assign out = in;
        end else begin : gen_rot
            assign out = {in[S-1:0], in[63:S]};
        end
    endgenerate

endmodule
