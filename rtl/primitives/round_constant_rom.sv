// Round constant ROM for ASCON (NIST SP 800-232 Table 5)
`timescale 1ns / 1ps

module round_constant_rom (
    input  logic [3:0] round_idx, // 0..11
    output logic [7:0] round_const
);

    always_comb begin
        case (round_idx)
            4'd0:    round_const = 8'hF0;
            4'd1:    round_const = 8'hE1;
            4'd2:    round_const = 8'hD2;
            4'd3:    round_const = 8'hC3;
            4'd4:    round_const = 8'hB4;
            4'd5:    round_const = 8'hA5;
            4'd6:    round_const = 8'h96;
            4'd7:    round_const = 8'h87;
            4'd8:    round_const = 8'h78;
            4'd9:    round_const = 8'h69;
            4'd10:   round_const = 8'h5A;
            4'd11:   round_const = 8'h4B;
            default: round_const = 8'h00;
        endcase
    end

endmodule
