// Ascon-AEAD128 datapath (NIST SP 800-232 Section 4.1)
`timescale 1ns / 1ps

module ascon_aead_datapath (
    input  logic        clk,
    input  logic        rst_n,

    // Controls from FSM
    input  logic        state_en,
    input  logic        state_clr,
    input  logic [2:0]  sel_state_next,
    input  logic [3:0]  round_idx,
    input  logic        tag_en,
    input  logic        ct_en,

    // Data inputs
    input  logic [63:0] key_word0,     // K[63:0]
    input  logic [63:0] key_word1,     // K[127:64]
    input  logic [63:0] nonce_word0,   // N[63:0]
    input  logic [63:0] nonce_word1,   // N[127:64]
    input  logic [63:0] data_in_word0, // AD / PT block word 0
    input  logic [63:0] data_in_word1, // AD / PT block word 1

    // Data outputs
    output logic [63:0] tag_out0,      // Tag[63:0]
    output logic [63:0] tag_out1,      // Tag[127:64]
    output logic [63:0] ct_out0,       // Ciphertext word 0
    output logic [63:0] ct_out1        // Ciphertext word 1
);

    // IV for Ascon-AEAD128 (NIST SP 800-232 Algorithm 3)
    localparam logic [63:0] IV_AEAD128 = 64'h00001000808c0001;

    // State register outputs
    logic [63:0] s_x0, s_x1, s_x2, s_x3, s_x4;

    // State register next inputs
    logic [63:0] next_x0, next_x1, next_x2, next_x3, next_x4;

    // Single-round permutation datapath output
    logic [63:0] round_x0, round_x1, round_x2, round_x3, round_x4;

    ascon_round_dp u_round_dp (
        .round_idx (round_idx),
        .x0_i      (s_x0),
        .x1_i      (s_x1),
        .x2_i      (s_x2),
        .x3_i      (s_x3),
        .x4_i      (s_x4),
        .x0_o      (round_x0),
        .x1_o      (round_x1),
        .x2_o      (round_x2),
        .x3_o      (round_x3),
        .x4_o      (round_x4)
    );

    // Multiplexer for next state
    // 3'b000: INIT (IV, Key, Nonce)
    // 3'b001: ROUND (output of ascon_round_dp)
    // 3'b010: KEY_ADD_INIT (x3 ^= key0, x4 ^= key1)
    // 3'b011: ABSORB_AD (x0 ^= data0, x1 ^= data1)
    // 3'b100: DOMAIN_SEP (x4 ^= 1<<63)
    // 3'b101: ABSORB_PT (x0 ^= data0, x1 ^= data1)
    // 3'b110: KEY_ADD_FIN (x2 ^= key0, x3 ^= key1)
    always_comb begin
        case (sel_state_next)
            3'b000: begin // INIT_LOAD
                next_x0 = IV_AEAD128;
                next_x1 = key_word0;
                next_x2 = key_word1;
                next_x3 = nonce_word0;
                next_x4 = nonce_word1;
            end
            3'b001: begin // PERMUTATION ROUND
                next_x0 = round_x0;
                next_x1 = round_x1;
                next_x2 = round_x2;
                next_x3 = round_x3;
                next_x4 = round_x4;
            end
            3'b010: begin // KEY_ADD_INIT: S ^ (0^192 || K)
                next_x0 = s_x0;
                next_x1 = s_x1;
                next_x2 = s_x2;
                next_x3 = s_x3 ^ key_word0;
                next_x4 = s_x4 ^ key_word1;
            end
            3'b011: begin // ABSORB_AD: (x0, x1) ^ AD
                next_x0 = s_x0 ^ data_in_word0;
                next_x1 = s_x1 ^ data_in_word1;
                next_x2 = s_x2;
                next_x3 = s_x3;
                next_x4 = s_x4;
            end
            3'b100: begin // DOMAIN_SEP: x4 ^ (1 << 63)
                next_x0 = s_x0;
                next_x1 = s_x1;
                next_x2 = s_x2;
                next_x3 = s_x3;
                next_x4 = s_x4 ^ 64'h8000000000000000;
            end
            3'b101: begin // ABSORB_PT: (x0, x1) ^ PT
                next_x0 = s_x0 ^ data_in_word0;
                next_x1 = s_x1 ^ data_in_word1;
                next_x2 = s_x2;
                next_x3 = s_x3;
                next_x4 = s_x4;
            end
            3'b110: begin // KEY_ADD_FIN: S ^ (0^128 || K || 0^64)
                next_x0 = s_x0;
                next_x1 = s_x1;
                next_x2 = s_x2 ^ key_word0;
                next_x3 = s_x3 ^ key_word1;
                next_x4 = s_x4;
            end
            default: begin
                next_x0 = s_x0;
                next_x1 = s_x1;
                next_x2 = s_x2;
                next_x3 = s_x3;
                next_x4 = s_x4;
            end
        endcase
    end

    // 320-bit State Register instance
    ascon_state_register u_state_reg (
        .clk   (clk),
        .rst_n (rst_n),
        .en    (state_en),
        .clr   (state_clr),
        .d0    (next_x0),
        .d1    (next_x1),
        .d2    (next_x2),
        .d3    (next_x3),
        .d4    (next_x4),
        .q0    (s_x0),
        .q1    (s_x1),
        .q2    (s_x2),
        .q3    (s_x3),
        .q4    (s_x4)
    );

    // Authentication Tag calculation & output register
    // Tag = (x3 ^ key0, x4 ^ key1)
    logic [63:0] calculated_tag0, calculated_tag1;
    assign calculated_tag0 = s_x3 ^ key_word0;
    assign calculated_tag1 = s_x4 ^ key_word1;

    dff_en_clr #(.WIDTH(64)) u_tag_reg0 (
        .clk   (clk),
        .rst_n (rst_n),
        .en    (tag_en),
        .clr   (state_clr),
        .d     (calculated_tag0),
        .q     (tag_out0)
    );

    dff_en_clr #(.WIDTH(64)) u_tag_reg1 (
        .clk   (clk),
        .rst_n (rst_n),
        .en    (tag_en),
        .clr   (state_clr),
        .d     (calculated_tag1),
        .q     (tag_out1)
    );

    // Ciphertext output register: CT = (s_x0 ^ pt0, s_x1 ^ pt1)
    logic [63:0] calculated_ct0, calculated_ct1;
    assign calculated_ct0 = s_x0 ^ data_in_word0;
    assign calculated_ct1 = s_x1 ^ data_in_word1;

    dff_en_clr #(.WIDTH(64)) u_ct_reg0 (
        .clk   (clk),
        .rst_n (rst_n),
        .en    (ct_en),
        .clr   (state_clr),
        .d     (calculated_ct0),
        .q     (ct_out0)
    );

    dff_en_clr #(.WIDTH(64)) u_ct_reg1 (
        .clk   (clk),
        .rst_n (rst_n),
        .en    (ct_en),
        .clr   (state_clr),
        .d     (calculated_ct1),
        .q     (ct_out1)
    );

endmodule
