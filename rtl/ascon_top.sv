// Peruri-SmartCert Top-Level Chip: ASCON-AEAD128 + PUF + Anti-Tamper
`timescale 1ns / 1ps

module ascon_top (
    input  logic         clk,
    input  logic         rst_n,

    // Core Handshake
    input  logic         start,
    output logic         busy,
    output logic         done,
    output logic         tamper_lock,

    // PUF control & selection
    input  logic         puf_start,
    output logic         puf_done,
    input  logic         use_puf_key, // 1: use internal PUF key, 0: use ext_key

    // Physical Anti-Tamper Sensor Line
    input  logic         guard_ring_in, // 1: intact, 0: broken

    // AEAD control flags
    input  logic         has_ad,
    input  logic         has_pt,
    input  logic         ad_last,
    input  logic         pt_last,
    output logic         req_next_ad,
    output logic         req_next_pt,

    // Operands
    input  logic [127:0] ext_key,
    input  logic [127:0] nonce,
    input  logic [127:0] data_in,

    // Outputs
    output logic [127:0] tag,
    output logic [127:0] ciphertext
);

    // Internal PUF signals
    logic [127:0] internal_puf_key;
    logic         puf_busy;

    suh_devadas_ro_puf #(
        .NUM_BITS      (128),
        .SAMPLE_CYCLES (10) // Fast sampling for standard clock
    ) u_puf (
        .clk     (clk),
        .rst_n   (rst_n),
        .start   (puf_start),
        .busy    (puf_busy),
        .done    (puf_done),
        .puf_key (internal_puf_key)
    );

    // Internal Anti-Tamper signals
    logic tamper_break;
    logic zeroize_pulse;

    anti_tamper_unit u_tamper (
        .clk           (clk),
        .rst_n         (rst_n),
        .guard_ring_in (guard_ring_in),
        .tamper_break  (tamper_break),
        .zeroize_pulse (zeroize_pulse)
    );

    // Key multiplexer: select between internal PUF key and external key
    logic [127:0] effective_key;
    mux2 #(.WIDTH(128)) u_key_mux (
        .in0 (ext_key),
        .in1 (internal_puf_key),
        .sel (use_puf_key),
        .out (effective_key)
    );

    // Ascon-AEAD128 Core
    ascon_aead_top u_ascon_core (
        .clk          (clk),
        .rst_n        (rst_n),
        .start        (start),
        .busy         (busy),
        .done         (done),
        .tamper_lock  (tamper_lock),
        .has_ad       (has_ad),
        .has_pt       (has_pt),
        .ad_last      (ad_last),
        .pt_last      (pt_last),
        .req_next_ad  (req_next_ad),
        .req_next_pt  (req_next_pt),
        .tamper_break (tamper_break),
        .key          (effective_key),
        .nonce        (nonce),
        .data_in      (data_in),
        .tag          (tag),
        .ciphertext   (ciphertext)
    );

endmodule
