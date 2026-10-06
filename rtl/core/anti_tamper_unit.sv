// Active guard-ring break detector and zeroization controller (FIPS 140-3)
`timescale 1ns / 1ps

module anti_tamper_unit (
    input  logic clk,
    input  logic rst_n,

    // Physical sensor line (1: intact, 0: broken/cut)
    input  logic guard_ring_in,

    // Status outputs to core
    output logic tamper_break,
    output logic zeroize_pulse
);

    // 3-stage synchronizer and deglitch filter
    logic [2:0] sync_q;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_q <= 3'b111;
        end else begin
            sync_q <= {sync_q[1:0], guard_ring_in};
        end
    end

    // Sticky tamper latch
    logic tamper_latched_q;
    logic line_broken;
    assign line_broken = (sync_q == 3'b000);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tamper_latched_q <= 1'b0;
            zeroize_pulse    <= 1'b0;
        end else begin
            if (line_broken && !tamper_latched_q) begin
                tamper_latched_q <= 1'b1;
                zeroize_pulse    <= 1'b1; // 1-cycle pulse to trigger zeroization
            end else begin
                zeroize_pulse    <= 1'b0;
            end
        end
    end

    assign tamper_break = tamper_latched_q;

endmodule
