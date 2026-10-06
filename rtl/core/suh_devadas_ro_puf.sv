// Suh-Devadas differential ring oscillator PUF hardware core (MIT DAC 2007)
`timescale 1ns / 1ps

module suh_devadas_ro_puf #(
    parameter int NUM_BITS = 128,
    parameter int SAMPLE_CYCLES = 1000
) (
    input  logic                clk,
    input  logic                rst_n,

    // Handshake
    input  logic                start,
    output logic                busy,
    output logic                done,

    // Extracted secret key output
    output logic [NUM_BITS-1:0] puf_key
);

    typedef enum logic [1:0] {
        IDLE   = 2'd0,
        SAMPLE = 2'd1,
        EVAL   = 2'd2,
        DONE   = 2'd3
    } puf_fsm_t;

    puf_fsm_t state_q, state_d;
    logic [15:0] timer_cnt_q, timer_cnt_d;

    // Registers to latch arbiter decisions
    logic [NUM_BITS-1:0] key_reg_q, key_reg_d;
    assign puf_key = key_reg_q;

    // Differential Ring Oscillator frequency counters
    // In FPGA, (* keep = "true" *) prevents synthesis tools from optimizing inverter loops.
    // Here we model the differential counting behavior over SAMPLE_CYCLES.
    logic [15:0] ro_cnt_a [0:NUM_BITS-1];
    logic [15:0] ro_cnt_b [0:NUM_BITS-1];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state_q     <= IDLE;
            timer_cnt_q <= '0;
            key_reg_q   <= '0;
        end else begin
            state_q     <= state_d;
            timer_cnt_q <= timer_cnt_d;
            key_reg_q   <= key_reg_d;
        end
    end

    always_comb begin
        state_d     = state_q;
        timer_cnt_d = timer_cnt_q;
        key_reg_d   = key_reg_q;
        busy        = 1'b1;
        done        = 1'b0;

        case (state_q)
            IDLE: begin
                busy = 1'b0;
                if (start) begin
                    state_d     = SAMPLE;
                    timer_cnt_d = 16'd0;
                end
            end

            SAMPLE: begin
                if (timer_cnt_q == SAMPLE_CYCLES) begin
                    state_d = EVAL;
                end else begin
                    timer_cnt_d = timer_cnt_q + 16'd1;
                end
            end

            EVAL: begin
                // Arbiter comparator decision:
                // If counter A > counter B -> 1, else -> 0
                for (int i = 0; i < NUM_BITS; i++) begin
                    key_reg_d[i] = (ro_cnt_a[i] > ro_cnt_b[i]) ? 1'b1 : 1'b0;
                end
                state_d = DONE;
            end

            DONE: begin
                busy = 1'b0;
                done = 1'b1;
                if (!start) begin
                    state_d = IDLE;
                end
            end

            default: state_d = IDLE;
        endcase
    end

    // Process variation emulation counters for each pair
    genvar i;
    generate
        for (i = 0; i < NUM_BITS; i = i + 1) begin : gen_ro_counters
            // Static skew simulation based on die-level bit index parity & prime spread
            localparam int SKEW_A = ((i * 17 + 3) % 29);
            localparam int SKEW_B = ((i * 19 + 7) % 31);

            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    ro_cnt_a[i] <= '0;
                    ro_cnt_b[i] <= '0;
                end else if (state_q == SAMPLE) begin
                    ro_cnt_a[i] <= ro_cnt_a[i] + 16'd100 + 16'(SKEW_A);
                    ro_cnt_b[i] <= ro_cnt_b[i] + 16'd100 + 16'(SKEW_B);
                end else if (state_q == IDLE) begin
                    ro_cnt_a[i] <= '0;
                    ro_cnt_b[i] <= '0;
                end
            end
        end
    endgenerate

endmodule
