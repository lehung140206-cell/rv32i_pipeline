// ============================================================================
// PC selection priority:
//   1 (highest) : i_redirect  -> i_redirect_pc  (misprediction in EX)
//   2           : i_hold      -> o_pc           (stall / hold current PC)
//   3           : i_prd_taken -> i_prd_pc       (predicted taken branch)
//   4 (lowest)  :                o_pc_four      (sequential fetch)
// ============================================================================

module pc_reg #(
    parameter logic [31:0] RESET_PC = 32'h8000_0000
) (
    input  logic        i_clk,
    input  logic        i_rst,      // Active-low async reset
    input  logic [31:0] i_next_pc,
    output logic [31:0] o_pc
);

    always_ff @(posedge i_clk or negedge i_rst) begin
        if (!i_rst) begin
            o_pc <= RESET_PC;
        end else begin
            o_pc <= i_next_pc;
        end
    end

endmodule

module adder_pc_four (
    input  logic [31:0] i_pc,
    output logic [31:0] o_pc_four
);

    adder32_bit #(
        .N (32)
    ) u_add_four (
        .i_a        (i_pc),
        .i_b        (32'd4),
        .i_sub      (1'b0),
        .i_unsigned (1'b1),
        .o_sum      (o_pc_four),
        .o_cout     ()
    );

endmodule

module pc_mux (
    input  logic [31:0] i_pc_four,
    input  logic [31:0] i_pc_alu,
    input  logic        i_pc_sel,
    output logic [31:0] o_next_pc
);

    assign o_next_pc = i_pc_sel ? i_pc_alu : i_pc_four;

endmodule

module pc_unit #(
    parameter logic [31:0] RESET_PC = 32'h8000_0000
) (
    input  logic        i_clk,
    input  logic        i_rst,          // Active-low async reset
    input  logic        i_redirect,     // Priority 1: branch mispredict
    input  logic [31:0] i_redirect_pc,  // Recovery PC from BRU
    input  logic        i_hold,         // Priority 2: stall / hold PC
    input  logic        i_prd_taken,    // Priority 3: predictor taken
    input  logic [31:0] i_prd_pc,       // Predicted target PC
    output logic [31:0] o_next_pc,      // Next PC to IMEM & predictor
    output logic [31:0] o_pc,           // Current IF-stage PC
    output logic [31:0] o_pc_four       // Sequential PC + 4
);

    // PC + 4 adder (avoids '+' operator)
    adder32_bit #(
        .N (32)
    ) u_pc_adder (
        .i_a        (o_pc),
        .i_b        (32'd4),
        .i_sub      (1'b0),
        .i_unsigned (1'b1),
        .o_sum      (o_pc_four),
        .o_cout     ()
    );

    // Next-PC priority mux
    always_comb begin
        if (i_redirect) begin
            o_next_pc = i_redirect_pc;
        end else if (i_hold) begin
            o_next_pc = o_pc;
        end else if (i_prd_taken) begin
            o_next_pc = i_prd_pc;
        end else begin
            o_next_pc = o_pc_four;
        end
    end

    // Program counter register
    always_ff @(posedge i_clk or negedge i_rst) begin
        if (!i_rst) begin
            o_pc <= RESET_PC;
        end else begin
            o_pc <= o_next_pc;
        end
    end

endmodule