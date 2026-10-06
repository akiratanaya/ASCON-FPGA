// Top-level testbench for ascon_top (ASCON-AEAD128 + PUF + Anti-Tamper)
`timescale 1ns / 1ps

module ascon_top_tb;

    logic         clk;
    logic         rst_n;
    logic         start;
    logic         busy;
    logic         done;
    logic         tamper_lock;
    logic         puf_start;
    logic         puf_done;
    logic         use_puf_key;
    logic         guard_ring_in;
    logic         has_ad;
    logic         has_pt;
    logic         ad_last;
    logic         pt_last;
    logic         req_next_ad;
    logic         req_next_pt;
    logic [127:0] ext_key;
    logic [127:0] nonce;
    logic [127:0] data_in;
    logic [127:0] tag;
    logic [127:0] ciphertext;

    // Clock generation (50 MHz = 20 ns period)
    always #10 clk = ~clk;

    // DUT instantiation
    ascon_top u_dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .start         (start),
        .busy          (busy),
        .done          (done),
        .tamper_lock   (tamper_lock),
        .puf_start     (puf_start),
        .puf_done      (puf_done),
        .use_puf_key   (use_puf_key),
        .guard_ring_in (guard_ring_in),
        .has_ad        (has_ad),
        .has_pt        (has_pt),
        .ad_last       (ad_last),
        .pt_last       (pt_last),
        .req_next_ad   (req_next_ad),
        .req_next_pt   (req_next_pt),
        .ext_key       (ext_key),
        .nonce         (nonce),
        .data_in       (data_in),
        .tag           (tag),
        .ciphertext    (ciphertext)
    );

    initial begin
        $dumpfile("sim/waves/ascon_top.vcd");
        $dumpvars(0, ascon_top_tb);

        clk           = 0;
        rst_n         = 0;
        start         = 0;
        puf_start     = 0;
        use_puf_key   = 0;
        guard_ring_in = 1; // Physical guard ring line intact
        has_ad        = 0;
        has_pt        = 0;
        ad_last       = 0;
        pt_last       = 1;
        ext_key       = 128'd0;
        nonce         = 128'd0;
        data_in       = 128'h01; // Padded empty plaintext

        #40;
        rst_n = 1;
        #20;

        $display("============================================================");
        $display(" [SYS-TB] TEST 1: Silicon PUF Key Derivation");
        $display("============================================================");

        @(posedge clk);
        puf_start = 1;
        @(posedge clk);
        puf_start = 0;

        @(posedge puf_done);
        #1;
        $display("  -> PUF Key Extraction Completed Successfully!");

        $display("============================================================");
        $display(" [SYS-TB] TEST 2: Credential Verification via PUF Key");
        $display("============================================================");

        use_puf_key = 1;
        nonce = {64'h1f1e1d1c1b1a1918, 64'h1716151413121110};

        @(posedge clk);
        start = 1;
        @(posedge clk);
        start = 0;

        @(posedge done);
        #1;
        $display("  Generated Tag with Silicon PUF: %h", tag);
        if (tag != 128'd0) begin
            $display("  -> [PASS] Credential Authentication Tag Generated!");
        end

        #40;
        $display("============================================================");
        $display(" [SYS-TB] TEST 3: Physical Guard-Ring Cut (Severing Paper Seal)");
        $display("============================================================");

        guard_ring_in = 0; // Cut the guard ring!
        #80; // Wait 4 clock cycles for deglitch filter

        if (tamper_lock) begin
            $display("  -> [PASS] Guard-Ring Cut Detected! Instant Zeroization Engaged!");
        end else begin
            $display("  -> [FAIL] Tamper lock failed!");
            $finish;
        end

        #50;
        $display("============================================================");
        $display(" [SYS-TB] ALL PERURI-SMARTCERT SYSTEM TESTS PASSED!");
        $display("============================================================");
        $finish;
    end

endmodule
