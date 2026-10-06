// 320-bit ASCON state register (5x 64-bit dff_en_clr instances)
`timescale 1ns / 1ps

module ascon_state_register (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        en,
    input  logic        clr,
    input  logic [63:0] d0,
    input  logic [63:0] d1,
    input  logic [63:0] d2,
    input  logic [63:0] d3,
    input  logic [63:0] d4,
    output logic [63:0] q0,
    output logic [63:0] q1,
    output logic [63:0] q2,
    output logic [63:0] q3,
    output logic [63:0] q4
);

    dff_en_clr #(.WIDTH(64)) u_reg_x0 (.clk(clk), .rst_n(rst_n), .en(en), .clr(clr), .d(d0), .q(q0));
    dff_en_clr #(.WIDTH(64)) u_reg_x1 (.clk(clk), .rst_n(rst_n), .en(en), .clr(clr), .d(d1), .q(q1));
    dff_en_clr #(.WIDTH(64)) u_reg_x2 (.clk(clk), .rst_n(rst_n), .en(en), .clr(clr), .d(d2), .q(q2));
    dff_en_clr #(.WIDTH(64)) u_reg_x3 (.clk(clk), .rst_n(rst_n), .en(en), .clr(clr), .d(d3), .q(q3));
    dff_en_clr #(.WIDTH(64)) u_reg_x4 (.clk(clk), .rst_n(rst_n), .en(en), .clr(clr), .d(d4), .q(q4));

endmodule
