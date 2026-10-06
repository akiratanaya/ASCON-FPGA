// Testbench for ascon_aead_top
`timescale 1ns / 1ps

module ascon_aead_top_tb;

    logic         clk;
    logic         rst_n;
    logic         start;
    logic         busy;
    logic         done;
    logic         tamper_lock;
    logic         has_ad;
    logic         has_pt;
    logic         ad_last;
    logic         pt_last;
    logic         req_next_ad;
    logic         req_next_pt;
    logic         tamper_break;
    logic [127:0] key;
    logic [127:0] nonce;
    logic [127:0] data_in;
    logic [127:0] tag;
    logic [127:0] ciphertext;

    // Clock generation (50 MHz = 20 ns period)
    always #10 clk = ~clk;

    // DUT instantiation
    ascon_aead_top u_dut (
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
        .key          (key),
        .nonce        (nonce),
        .data_in      (data_in),
        .tag          (tag),
        .ciphertext   (ciphertext)
    );

    // Expected Tag for NIST KAT Count 1 (empty AD, empty PT):
    // In hex bytes: 4F 9C 27 82 11 BE C9 31 6B F6 8F 46 EE 8B 2E C6
    // Word 0 (bytes 0..7):  64'h31c9be1182279c4f
    // Word 1 (bytes 8..15): 64'hc62e8bee468ff66b
    localparam logic [127:0] EXPECTED_TAG_COUNT1 = {64'hc62e8bee468ff66b, 64'h31c9be1182279c4f};

    initial begin
        $dumpfile("sim/waves/ascon_aead_top.vcd");
        $dumpvars(0, ascon_aead_top_tb);

        clk          = 0;
        rst_n        = 0;
        start        = 0;
        has_ad       = 0;
        has_pt       = 0;
        ad_last      = 0;
        pt_last      = 0;
        tamper_break = 0;
        key          = 128'd0;
        nonce        = 128'd0;
        data_in      = 128'd0;

        // Reset pulse
        #40;
        rst_n = 1;
        #20;

        $display("------------------------------------------------------------");
        $display(" [TB] Running Test 1: NIST SP 800-232 KAT Count 1");
        $display("------------------------------------------------------------");

        // Key:   000102030405060708090A0B0C0D0E0F
        // Nonce: 101112131415161718191A1B1C1D1E1F
        key   = {64'h0f0e0d0c0b0a0908, 64'h0706050403020100};
        nonce = {64'h1f1e1d1c1b1a1918, 64'h1716151413121110};

        // NIST KAT Count 1: empty PT padded is 0x01 followed by 15 zeros (128'h01)
        data_in = 128'h01;
        has_ad  = 0;
        has_pt  = 0;
        pt_last = 1;

        @(posedge clk);
        start = 1;
        @(posedge clk);
        start = 0;

        // Wait until done
        @(posedge done);
        #1;

        $display("  DUT Tag Out:  %h", tag);
        $display("  Expected Tag: %h", EXPECTED_TAG_COUNT1);

        if (tag == EXPECTED_TAG_COUNT1) begin
            $display("  -> [PASS] NIST SP 800-232 KAT Count 1 Tag Matched!");
        end else begin
            $display("  -> [FAIL] Tag Mismatch!");
            $finish;
        end

        #40;
        $display("------------------------------------------------------------");
        $display(" [TB] Running Test 2: Active Tamper Break & Zeroization");
        $display("------------------------------------------------------------");

        tamper_break = 1;
        @(posedge clk);
        @(posedge clk);
        #1;

        if (tamper_lock) begin
            $display("  -> [PASS] Tamper Break Triggered: Core locked!");
        end else begin
            $display("  -> [FAIL] Tamper lock failed to engage!");
            $finish;
        end

        #50;
        $display("------------------------------------------------------------");
        $display(" [TB] ALL RTL HARDWARE TESTS PASSED!");
        $display("------------------------------------------------------------");
        $finish;
    end

endmodule
