module bru #(
  parameter int PRD_IDX_W = 10
) (
  // Execution stage inputs
  input  logic                 i_valid,
  input  logic [3:0]           i_bru_op,
  input  logic [31:0]          i_rs1_data,
  input  logic [31:0]          i_rs2_data,
  input  logic [31:0]          i_pc,
  input  logic [31:0]          i_pc_four,
  input  logic [31:0]          i_alu_data,

  // Prediction metadata carried from IF
  input  logic                 i_prd_hit,
  input  logic                 i_prd_taken,
  input  logic [31:0]          i_prd_pc,
  input  logic [1:0]           i_prd_count,
  input  logic [PRD_IDX_W-1:0] i_prd_index,

  // Redirect and pipeline flush control
  output logic                 o_mispredict,
  output logic [31:0]          o_redirect_pc,

  // Predictor table update signals
  output logic [PRD_IDX_W-1:0] o_upd_index,
  output logic [31:0]          o_upd_pc,
  output logic [31:0]          o_upd_btb,
  output logic [1:0]           o_upd_bht,
  output logic                 o_upd_valid,
  output logic                 o_actual_taken,
  output logic                 o_is_cond_branch
);

  localparam logic [3:0] BRU_NONE = 4'b0000;
  localparam logic [3:0] BRU_BEQ  = 4'b0001;
  localparam logic [3:0] BRU_BNE  = 4'b0010;
  localparam logic [3:0] BRU_BLT  = 4'b0011;
  localparam logic [3:0] BRU_BGE  = 4'b0100;
  localparam logic [3:0] BRU_BLTU = 4'b0101;
  localparam logic [3:0] BRU_BGEU = 4'b0110;
  localparam logic [3:0] BRU_JAL  = 4'b0111;
  localparam logic [3:0] BRU_JALR = 4'b1000;

  logic        br_unsigned;
  logic        br_equal;
  logic        br_less;
  logic        actual_taken;
  logic [31:0] actual_target;

  // Compare source registers to resolve branch condition
  assign br_unsigned = (i_bru_op == BRU_BLTU) || (i_bru_op == BRU_BGEU);

  brc_unit #(.N(32)) u_brc (
    .i_rs1_data    (i_rs1_data),
    .i_rs2_data    (i_rs2_data),
    .i_br_unsigned (br_unsigned),
    .o_br_equal    (br_equal),
    .o_br_less     (br_less)
  );

  always_comb begin
    case (i_bru_op)
      BRU_BEQ:           actual_taken = br_equal;
      BRU_BNE:           actual_taken = ~br_equal;
      BRU_BLT, BRU_BLTU: actual_taken = br_less;
      BRU_BGE, BRU_BGEU: actual_taken = ~br_less;
      BRU_JAL, BRU_JALR: actual_taken = 1'b1;
      default:           actual_taken = 1'b0;
    endcase
  end

  // Clear bit 0 for JALR targets per RISC-V spec
  assign actual_target = {
    i_alu_data[31:1],
    (i_bru_op == BRU_JALR) ? 1'b0 : i_alu_data[0]
  };

  // Detect wrong direction or wrong target address
  logic dir_mismatch;
  logic target_mismatch;

  assign dir_mismatch    = actual_taken ^ i_prd_taken;
  assign target_mismatch = actual_taken && (actual_target != i_prd_pc);

  assign o_mispredict  = i_valid && (dir_mismatch || target_mismatch);
  assign o_redirect_pc = actual_taken ? actual_target : i_pc_four;

  // Classify branch/jump type for predictor updates
  logic is_cond_branch;
  logic is_direct_jump;

  assign is_cond_branch = (i_bru_op == BRU_BEQ)  || (i_bru_op == BRU_BNE)  ||
                          (i_bru_op == BRU_BLT)  || (i_bru_op == BRU_BGE)  ||
                          (i_bru_op == BRU_BLTU) || (i_bru_op == BRU_BGEU);

  assign is_direct_jump = (i_bru_op == BRU_JAL);

  // Next state lookup for 2-bit saturating counter
  always_comb begin
    case ({i_prd_count, actual_taken})
      3'b00_0: o_upd_bht = 2'b00;
      3'b00_1: o_upd_bht = 2'b01;
      3'b01_0: o_upd_bht = 2'b00;
      3'b01_1: o_upd_bht = 2'b10;
      3'b10_0: o_upd_bht = 2'b01;
      3'b10_1: o_upd_bht = 2'b11;
      3'b11_0: o_upd_bht = 2'b10;
      3'b11_1: o_upd_bht = 2'b11;
      default: o_upd_bht = 2'b01;
    endcase
  end

  // Update BTB/BHT/PHT on valid conditional branches and JAL (skip JALR)
  assign o_upd_valid      = i_valid && (is_cond_branch || is_direct_jump);
  assign o_upd_pc         = i_pc;
  assign o_upd_index      = i_prd_index;
  assign o_upd_btb        = actual_target;
  assign o_actual_taken   = actual_taken;
  assign o_is_cond_branch = i_valid && is_cond_branch;

endmodule