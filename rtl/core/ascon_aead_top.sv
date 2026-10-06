// Ascon-AEAD128 core top-level wrapper (FSM + Datapath)
`timescale 1ns / 1ps

module ascon_aead_top (
    input  logic         clk,
    input  logic         rst_n,

    // Handshake
    input  logic         start,
    output logic         busy,
    output logic         done,
    output logic         tamper_lock,

    // Control flags
    input  logic         has_ad,
    input  logic         has_pt,
    input  logic         ad_last,
    input  logic         pt_last,
    output logic         req_next_ad,
    output logic         req_next_pt,

    // Physical tamper break input
    input  logic         tamper_break,

    // Operands (128-bit standard)
    input  logic [127:0] key,
    input  logic [127:0] nonce,
    input  logic [127:0] data_in,

    // Outputs
    output logic [127:0] tag,
    output logic [127:0] ciphertext
);

    // Internal control signals (FSM -> Datapath)
    logic        state_en;
    logic        state_clr;
    logic [2:0]  sel_state_next;
    logic [3:0]  round_idx;
    logic        tag_en;
    logic        ct_en;

    // Word unpacking
    logic [63:0] key_word0, key_word1;
    logic [63:0] nonce_word0, nonce_word1;
    logic [63:0] data_in_word0, data_in_word1;

    assign key_word0     = key[63:0];
    assign key_word1     = key[127:64];
    assign nonce_word0   = nonce[63:0];
    assign nonce_word1   = nonce[127:64];
    assign data_in_word0 = data_in[63:0];
    assign data_in_word1 = data_in[127:64];

    // Word packing for outputs
    logic [63:0] tag_out0, tag_out1;
    logic [63:0] ct_out0, ct_out1;

    assign tag        = {tag_out1, tag_out0};
    assign ciphertext = {ct_out1, ct_out0};

    // Controller FSM
    ascon_aead_fsm u_fsm (
        .clk            (clk),
        .rst_n          (rst_n),
        .start          (start),
        .has_ad         (has_ad),
        .has_pt         (has_pt),
        .ad_last        (ad_last),
        .pt_last        (pt_last),
        .tamper_break   (tamper_break),
        .busy           (busy),
        .done           (done),
        .tamper_lock    (tamper_lock),
        .req_next_ad    (req_next_ad),
        .req_next_pt    (req_next_pt),
        .state_en       (state_en),
        .state_clr      (state_clr),
        .sel_state_next (sel_state_next),
        .round_idx      (round_idx),
        .tag_en         (tag_en),
        .ct_en          (ct_en)
    );

    // Datapath
    ascon_aead_datapath u_datapath (
        .clk            (clk),
        .rst_n          (rst_n),
        .state_en       (state_en),
        .state_clr      (state_clr),
        .sel_state_next (sel_state_next),
        .round_idx      (round_idx),
        .tag_en         (tag_en),
        .ct_en          (ct_en),
        .key_word0      (key_word0),
        .key_word1      (key_word1),
        .nonce_word0    (nonce_word0),
        .nonce_word1    (nonce_word1),
        .data_in_word0  (data_in_word0),
        .data_in_word1  (data_in_word1),
        .tag_out0       (tag_out0),
        .tag_out1       (tag_out1),
        .ct_out0        (ct_out0),
        .ct_out1        (ct_out1)
    );

endmodule
