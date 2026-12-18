module alu32_bit (
    input  logic [31:0] i_op_a,
    input  logic [31:0] i_op_b,
    input  logic [3:0]  i_alu_op,
    output logic [31:0] o_alu_data
);

    // ALU opcode definitions
    localparam logic [3:0] OP_ADD  = 4'b0000;
    localparam logic [3:0] OP_SUB  = 4'b0001;
    localparam logic [3:0] OP_SLT  = 4'b0010;
    localparam logic [3:0] OP_SLTU = 4'b0011;
    localparam logic [3:0] OP_XOR  = 4'b0100;
    localparam logic [3:0] OP_OR   = 4'b0101;
    localparam logic [3:0] OP_AND  = 4'b0110;
    localparam logic [3:0] OP_SLL  = 4'b0111;
    localparam logic [3:0] OP_SRL  = 4'b1000;
    localparam logic [3:0] OP_SRA  = 4'b1001;

    // Shift mode encoding (matches shifter32_bit)
    localparam logic [1:0] SHIFT_SRL = 2'b00;
    localparam logic [1:0] SHIFT_SLL = 2'b01;
    localparam logic [1:0] SHIFT_SRA = 2'b10;

    // Submodule outputs
    logic [31:0] adder_sum;
    logic        cmp_lt;
    logic [31:0] shift_out;

    // Control signals
    logic        is_sub;
    logic        is_unsigned;
    logic [1:0]  shift_mode;

    assign is_sub      = (i_alu_op == OP_SUB);
    assign is_unsigned = (i_alu_op == OP_SLTU);

    always_comb begin
        case (i_alu_op)
            OP_SLL:  shift_mode = SHIFT_SLL;
            OP_SRA:  shift_mode = SHIFT_SRA;
            default: shift_mode = SHIFT_SRL;
        endcase
    end

    // Arithmetic unit (ADD / SUB)
    adder32_bit #(
        .N (32)
    ) u_adder (
        .i_a        (i_op_a),
        .i_b        (i_op_b),
        .i_sub      (is_sub),
        .i_unsigned (is_unsigned),
        .o_sum      (adder_sum),
        .o_cout     ()
    );

    // Magnitude comparator (SLT / SLTU)
    comparator32_bit #(
        .N (32)
    ) u_comparator (
        .i_a        (i_op_a),
        .i_b        (i_op_b),
        .i_unsigned (is_unsigned),
        .o_eq       (),
        .o_lt       (cmp_lt),
        .o_gt       ()
    );

    // Barrel shifter (SLL / SRL / SRA)
    shifter32_bit #(
        .DATA_WIDTH  (32),
        .SHAMT_WIDTH (5)
    ) u_shifter (
        .i_data  (i_op_a),
        .i_shamt (i_op_b[4:0]),
        .i_mode  (shift_mode),
        .o_data  (shift_out)
    );

    // Output result multiplexer
    always_comb begin
        case (i_alu_op)
            OP_ADD,
            OP_SUB:  o_alu_data = adder_sum;
            OP_SLT,
            OP_SLTU: o_alu_data = {31'b0, cmp_lt};
            OP_XOR:  o_alu_data = i_op_a ^ i_op_b;
            OP_OR:   o_alu_data = i_op_a | i_op_b;
            OP_AND:  o_alu_data = i_op_a & i_op_b;
            OP_SLL,
            OP_SRL,
            OP_SRA:  o_alu_data = shift_out;
            default: o_alu_data = 32'b0;
        endcase
    end

endmodule