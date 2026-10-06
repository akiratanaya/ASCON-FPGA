// Single-round permutation datapath for ASCON (p = p_L o p_S o p_C)
`timescale 1ns / 1ps

module ascon_round_dp (
    input  logic [3:0]  round_idx, // 0..11
    input  logic [63:0] x0_i,
    input  logic [63:0] x1_i,
    input  logic [63:0] x2_i,
    input  logic [63:0] x3_i,
    input  logic [63:0] x4_i,
    output logic [63:0] x0_o,
    output logic [63:0] x1_o,
    output logic [63:0] x2_o,
    output logic [63:0] x3_o,
    output logic [63:0] x4_o
);

    // 1. Constant-Addition Layer (p_C)
    logic [7:0]  round_const;
    logic [63:0] x2_c;

    round_constant_rom u_rc_rom (
        .round_idx   (round_idx),
        .round_const (round_const)
    );

    assign x2_c = x2_i ^ {56'd0, round_const};

    // 2. Substitution Layer (p_S: 64 parallel S-boxes)
    logic [63:0] x0_s, x1_s, x2_s, x3_s, x4_s;

    ascon_sbox_layer u_sbox_layer (
        .in0  (x0_i),
        .in1  (x1_i),
        .in2  (x2_c),
        .in3  (x3_i),
        .in4  (x4_i),
        .out0 (x0_s),
        .out1 (x1_s),
        .out2 (x2_s),
        .out3 (x3_s),
        .out4 (x4_s)
    );

    // 3. Linear Diffusion Layer (p_L)
    // Sigma_0: x0 = x0 ^ ROTR(x0, 19) ^ ROTR(x0, 28)
    logic [63:0] rot0_19, rot0_28;
    rot_right64 #(.SHIFT(19)) u_rot0_1 (.in(x0_s), .out(rot0_19));
    rot_right64 #(.SHIFT(28)) u_rot0_2 (.in(x0_s), .out(rot0_28));
    assign x0_o = x0_s ^ rot0_19 ^ rot0_28;

    // Sigma_1: x1 = x1 ^ ROTR(x1, 61) ^ ROTR(x1, 39)
    logic [63:0] rot1_61, rot1_39;
    rot_right64 #(.SHIFT(61)) u_rot1_1 (.in(x1_s), .out(rot1_61));
    rot_right64 #(.SHIFT(39)) u_rot1_2 (.in(x1_s), .out(rot1_39));
    assign x1_o = x1_s ^ rot1_61 ^ rot1_39;

    // Sigma_2: x2 = x2 ^ ROTR(x2, 1)  ^ ROTR(x2, 6)
    logic [63:0] rot2_1, rot2_6;
    rot_right64 #(.SHIFT(1))  u_rot2_1 (.in(x2_s), .out(rot2_1));
    rot_right64 #(.SHIFT(6))  u_rot2_2 (.in(x2_s), .out(rot2_6));
    assign x2_o = x2_s ^ rot2_1 ^ rot2_6;

    // Sigma_3: x3 = x3 ^ ROTR(x3, 10) ^ ROTR(x3, 17)
    logic [63:0] rot3_10, rot3_17;
    rot_right64 #(.SHIFT(10)) u_rot3_1 (.in(x3_s), .out(rot3_10));
    rot_right64 #(.SHIFT(17)) u_rot3_2 (.in(x3_s), .out(rot3_17));
    assign x3_o = x3_s ^ rot3_10 ^ rot3_17;

    // Sigma_4: x4 = x4 ^ ROTR(x4, 7)  ^ ROTR(x4, 41)
    logic [63:0] rot4_7, rot4_41;
    rot_right64 #(.SHIFT(7))  u_rot4_1 (.in(x4_s), .out(rot4_7));
    rot_right64 #(.SHIFT(41)) u_rot4_2 (.in(x4_s), .out(rot4_41));
    assign x4_o = x4_s ^ rot4_7 ^ rot4_41;

endmodule
