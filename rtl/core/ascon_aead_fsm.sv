// Ascon-AEAD128 control FSM (NIST SP 800-232 Section 4.1)
`timescale 1ns / 1ps

module ascon_aead_fsm (
    input  logic       clk,
    input  logic       rst_n,

    // Handshake
    input  logic       start,
    input  logic       has_ad,
    input  logic       has_pt,
    input  logic       ad_last,
    input  logic       pt_last,
    input  logic       tamper_break,

    output logic       busy,
    output logic       done,
    output logic       tamper_lock,
    output logic       req_next_ad,
    output logic       req_next_pt,

    // Controls to datapath
    output logic       state_en,
    output logic       state_clr,
    output logic [2:0] sel_state_next,
    output logic [3:0] round_idx,
    output logic       tag_en,
    output logic       ct_en
);

    typedef enum logic [3:0] {
        S_IDLE          = 4'd0,
        S_INIT_LOAD     = 4'd1,
        S_INIT_PERM     = 4'd2,
        S_INIT_KEY_ADD  = 4'd3,
        S_AD_ABSORB     = 4'd4,
        S_AD_PERM       = 4'd5,
        S_AD_DOMAIN_SEP = 4'd6,
        S_PT_ABSORB     = 4'd7,
        S_PT_PERM       = 4'd8,
        S_FIN_KEY_ADD   = 4'd9,
        S_FIN_PERM      = 4'd10,
        S_FIN_TAG       = 4'd11,
        S_DONE          = 4'd12,
        S_TAMPER_LOCK   = 4'd13
    } state_t;

    state_t state_q, state_d;
    logic [3:0] round_cnt_q, round_cnt_d;

    assign round_idx = round_cnt_q;

    // Sequential state register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q     <= S_IDLE;
            round_cnt_q <= 4'd0;
        end else begin
            state_q     <= state_d;
            round_cnt_q <= round_cnt_d;
        end
    end

    // Next state logic & datapath control outputs
    always_comb begin
        state_d        = state_q;
        round_cnt_d    = round_cnt_q;

        busy           = 1'b1;
        done           = 1'b0;
        tamper_lock    = 1'b0;
        req_next_ad    = 1'b0;
        req_next_pt    = 1'b0;

        state_en       = 1'b0;
        state_clr      = 1'b0;
        sel_state_next = 3'b000;
        tag_en         = 1'b0;
        ct_en          = 1'b0;

        // Next state and control logic
        case (state_q)
            S_IDLE: begin
                busy = 1'b0;
                if (start) begin
                    state_d        = S_INIT_LOAD;
                    sel_state_next = 3'b000; // Load IV, Key, Nonce
                    state_en       = 1'b1;
                end
            end

                S_INIT_LOAD: begin
                    state_d     = S_INIT_PERM;
                    round_cnt_d = 4'd0; // Rounds 0..11 (12 rounds)
                end

                S_INIT_PERM: begin
                    sel_state_next = 3'b001; // Round permutation
                    state_en       = 1'b1;
                    if (round_cnt_q == 4'd11) begin
                        state_d = S_INIT_KEY_ADD;
                    end else begin
                        round_cnt_d = round_cnt_q + 4'd1;
                    end
                end

                S_INIT_KEY_ADD: begin
                    sel_state_next = 3'b010; // S ^ (0^192 || K)
                    state_en       = 1'b1;
                    if (has_ad) begin
                        state_d = S_AD_ABSORB;
                    end else begin
                        state_d = S_AD_DOMAIN_SEP;
                    end
                end

                S_AD_ABSORB: begin
                    sel_state_next = 3'b011; // Absorb AD into (x0, x1)
                    state_en       = 1'b1;
                    state_d        = S_AD_PERM;
                    round_cnt_d    = 4'd4; // Rounds 4..11 (8 rounds)
                end

                S_AD_PERM: begin
                    sel_state_next = 3'b001;
                    state_en       = 1'b1;
                    if (round_cnt_q == 4'd11) begin
                        if (ad_last) begin
                            state_d = S_AD_DOMAIN_SEP;
                        end else begin
                            req_next_ad = 1'b1;
                            state_d     = S_AD_ABSORB;
                        end
                    end else begin
                        round_cnt_d = round_cnt_q + 4'd1;
                    end
                end

                S_AD_DOMAIN_SEP: begin
                    sel_state_next = 3'b100; // x4 ^ (1 << 63)
                    state_en       = 1'b1;
                    state_d        = S_PT_ABSORB;
                end

                S_PT_ABSORB: begin
                    sel_state_next = 3'b101; // Absorb PT into (x0, x1)
                    state_en       = 1'b1;
                    ct_en          = 1'b1;
                    if (pt_last) begin
                        state_d = S_FIN_KEY_ADD;
                    end else begin
                        state_d     = S_PT_PERM;
                        round_cnt_d = 4'd4; // Rounds 4..11 (8 rounds)
                    end
                end

                S_PT_PERM: begin
                    sel_state_next = 3'b001;
                    state_en       = 1'b1;
                    if (round_cnt_q == 4'd11) begin
                        req_next_pt = 1'b1;
                        state_d     = S_PT_ABSORB;
                    end else begin
                        round_cnt_d = round_cnt_q + 4'd1;
                    end
                end

                S_FIN_KEY_ADD: begin
                    sel_state_next = 3'b110; // S ^ (0^128 || K || 0^64)
                    state_en       = 1'b1;
                    state_d        = S_FIN_PERM;
                    round_cnt_d    = 4'd0; // Rounds 0..11 (12 rounds)
                end

                S_FIN_PERM: begin
                    sel_state_next = 3'b001;
                    state_en       = 1'b1;
                    if (round_cnt_q == 4'd11) begin
                        state_d = S_FIN_TAG;
                    end else begin
                        round_cnt_d = round_cnt_q + 4'd1;
                    end
                end

                S_FIN_TAG: begin
                    tag_en  = 1'b1;
                    state_d = S_DONE;
                end

                S_DONE: begin
                    busy = 1'b0;
                    done = 1'b1;
                    if (!start) begin
                        state_d = S_IDLE;
                    end
                end

                S_TAMPER_LOCK: begin
                    busy        = 1'b0;
                    tamper_lock = 1'b1;
                    state_clr   = 1'b1;
                    // Locked permanently until hard reset rst_n
                end

                default: state_d = S_IDLE;
            endcase

        // Immediate tamper override
        if (tamper_break) begin
            state_d     = S_TAMPER_LOCK;
            state_clr   = 1'b1;
            tamper_lock = 1'b1;
        end
    end

endmodule
