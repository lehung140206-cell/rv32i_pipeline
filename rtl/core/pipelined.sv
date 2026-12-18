// ============================================================================
// 5-Stage Pipelined RV32I Core (Forwarding + BTB + Gshare)
// ----------------------------------------------------------------------------
//   IF  : Next-PC selection (pc_unit), branch prediction, IMEM fetch
//   ID  : Decode, regfile read, immgen, WB->ID forwarding, hazard unit
//   EX  : EX forwarding, ALU, branch/jump resolution, redirect + flush
//   MEM : Bus request (address, store data, byte mask, wren / rden)
//   WB  : Bus response, load align/extend, regfile write, debug outputs
// ============================================================================

module pipelined #(
    parameter int PRD_IDX_W = 10    // Predictor index width (1024 entries)
) (
    input  logic        i_clk,
    input  logic        i_rstn,

    // Instruction memory (synchronous read)
    output logic [31:0] o_imem_addr,
    output logic        o_imem_rden,
    input  logic [31:0] i_imem_rdata,

    // System bus (request in MEM, read data returned in WB)
    output logic [31:0] o_dmem_addr,
    output logic [31:0] o_dmem_wdata,
    output logic [3:0]  o_dmem_bmsk,
    output logic        o_dmem_wren,
    output logic        o_dmem_rden,
    input  logic [31:0] i_dmem_rdata,

    // Debug outputs (instruction retiring from WB stage)
    output logic        o_db_valid,
    output logic        o_db_branch,
    output logic        o_db_mispred
);

    // ========================================================================
    // Constants
    // ========================================================================
    // Branch unit opcodes
    localparam logic [3:0] BRU_NONE = 4'b0000;
    localparam logic [3:0] BRU_BEQ  = 4'b0001;
    localparam logic [3:0] BRU_BNE  = 4'b0010;
    localparam logic [3:0] BRU_BLT  = 4'b0011;
    localparam logic [3:0] BRU_BGE  = 4'b0100;
    localparam logic [3:0] BRU_BLTU = 4'b0101;
    localparam logic [3:0] BRU_BGEU = 4'b0110;
    localparam logic [3:0] BRU_JAL  = 4'b0111;
    localparam logic [3:0] BRU_JALR = 4'b1000;

    // ALU operand A mux select (matches controller_unit.sv)
    localparam logic [1:0] OPA_RS1  = 2'b00;
    localparam logic [1:0] OPA_PC   = 2'b01;
    localparam logic [1:0] OPA_ZERO = 2'b10;

    // Forwarding mux select
    localparam logic [1:0] FWD_MEM  = 2'b01;
    localparam logic [1:0] FWD_WB   = 2'b10;

    // Write-back mux select
    localparam logic [1:0] WB_ALU   = 2'b00;
    localparam logic [1:0] WB_LOAD  = 2'b01;
    localparam logic [1:0] WB_PC4   = 2'b10;

    // ========================================================================
    // Signal declarations
    // ========================================================================
    // Pipeline control
    logic                 stall;
    logic                 flush_ifid;
    logic                 flush_idex;
    logic                 imem_rden;
    logic                 pc_hold;

    // IF stage
    logic [31:0]          if_next_pc, if_pc, if_pc_four;
    logic                 if_valid;
    logic                 if_prd_hit;
    logic                 if_prd_taken;
    logic [31:0]          if_prd_target;
    logic [31:0]          if_prd_pc;
    logic [1:0]           if_prd_count;
    logic [PRD_IDX_W-1:0] if_prd_index;

    // IF/ID pipeline register
    logic                 ifid_valid;
    logic [31:0]          ifid_pc, ifid_pc_four, ifid_instr;
    logic                 ifid_prd_hit, ifid_prd_taken;
    logic [31:0]          ifid_prd_pc;
    logic [1:0]           ifid_prd_count;
    logic [PRD_IDX_W-1:0] ifid_prd_index;

    // ID stage
    logic [4:0]           id_rs1_addr, id_rs2_addr, id_rd_addr;
    logic [2:0]           id_funct3;
    logic [31:0]          id_rf_rs1_data, id_rf_rs2_data;
    logic [31:0]          id_rs1_data, id_rs2_data;
    logic [31:0]          id_imm;
    logic [2:0]           id_imm_sel;
    logic [1:0]           id_opa_sel;
    logic                 id_opb_sel;
    logic [3:0]           id_alu_op;
    logic [3:0]           id_bru_op;
    logic                 id_rd_wren, id_mem_wren, id_mem_rden;
    logic [1:0]           id_wb_sel;
    logic                 id_rs1_used, id_rs2_used;
    logic                 id_rs1_req, id_rs2_req;
    logic                 id_instr_valid;
    logic                 id_valid;
    logic                 id_to_ex;
    logic                 fwd_id_rs1, fwd_id_rs2;

    // ID/EX pipeline register
    logic                 idex_valid;
    logic [31:0]          idex_pc, idex_pc_four;
    logic [4:0]           idex_rs1_addr, idex_rs2_addr, idex_rd_addr;
    logic [31:0]          idex_rs1_data, idex_rs2_data, idex_imm;
    logic [1:0]           idex_opa_sel;
    logic                 idex_opb_sel;
    logic [3:0]           idex_alu_op;
    logic [3:0]           idex_bru_op;
    logic                 idex_rd_wren, idex_mem_wren, idex_mem_rden;
    logic [2:0]           idex_funct3;
    logic [1:0]           idex_wb_sel;
    logic                 idex_prd_hit, idex_prd_taken;
    logic [31:0]          idex_prd_pc;
    logic [1:0]           idex_prd_count;
    logic [PRD_IDX_W-1:0] idex_prd_index;

    // EX stage
    logic [1:0]           fwd_ex_rs1, fwd_ex_rs2;
    logic [31:0]          ex_rs1_fwd, ex_rs2_fwd;
    logic [31:0]          ex_alu_a, ex_alu_b, ex_alu_data;
    logic                 ex_mispredict;
    logic [31:0]          ex_redirect_pc;

    // EX/MEM pipeline register
    logic                 exmem_valid;
    logic [31:0]          exmem_pc_four, exmem_alu_data, exmem_store_data;
    logic [4:0]           exmem_rd_addr;
    logic                 exmem_rd_wren, exmem_mem_wren, exmem_mem_rden;
    logic [2:0]           exmem_funct3;
    logic [1:0]           exmem_wb_sel;
    logic                 exmem_is_branch, exmem_mispred;

    // MEM stage
    logic                 mem_wren, mem_rden;
    logic [31:0]          mem_fwd_data;

    // MEM/WB pipeline register
    logic                 memwb_valid;
    logic [31:0]          memwb_pc_four, memwb_alu_data;
    logic [4:0]           memwb_rd_addr;
    logic                 memwb_rd_wren;
    logic [2:0]           memwb_funct3;
    logic [1:0]           memwb_wb_sel;
    logic                 memwb_is_branch, memwb_mispred;

    // WB stage
    logic [31:0]          wb_ld_data, wb_rd_data;
    logic                 wb_rd_wren;

    // Branch / jump resolution and predictor update signals
    logic [PRD_IDX_W-1:0] ex_upd_index;
    logic [31:0]          ex_upd_pc;
    logic [31:0]          ex_upd_btb;
    logic [1:0]           ex_upd_bht;
    logic                 ex_upd_valid;
    logic                 ex_actual_taken;
    logic                 ex_is_cond_branch;

    // Predictor outputs
    logic                 btb_hit;
    logic [31:0]          btb_target;
    logic [1:0]           gshare_count;
    logic [PRD_IDX_W-1:0] gshare_index;

    // ========================================================================
    // IF - Instruction Fetch & Branch Prediction (BTB + Gshare)
    // ========================================================================
    btb #(
        .PRD_IDX_W (PRD_IDX_W)
    ) u_btb (
        .i_clk        (i_clk),
        .i_rstn       (i_rstn),
        .i_fetch_addr (if_next_pc),
        .i_rden       (imem_rden),
        .o_prd_hit    (btb_hit),
        .o_prd_target (btb_target),
        .o_prd_index  (),
        .i_upd_valid  (ex_upd_valid),
        .i_upd_pc     (ex_upd_pc),
        .i_upd_btb    (ex_upd_btb)
    );

    gshare #(
        .PRD_IDX_W (PRD_IDX_W)
    ) u_gshare (
        .i_clk            (i_clk),
        .i_rstn           (i_rstn),
        .i_fetch_addr     (if_next_pc),
        .i_rden           (imem_rden),
        .o_prd_count      (gshare_count),
        .o_prd_index      (gshare_index),
        .i_upd_valid      (ex_upd_valid),
        .i_upd_index      (ex_upd_index),
        .i_upd_bht        (ex_upd_bht),
        .i_is_cond_branch (ex_is_cond_branch),
        .i_actual_taken   (ex_actual_taken)
    );

    assign if_prd_hit    = btb_hit;
    assign if_prd_taken  = btb_hit && gshare_count[1];
    assign if_prd_target = btb_hit ? btb_target : if_pc_four;
    assign if_prd_pc     = if_prd_taken ? if_prd_target : if_pc_four;
    assign if_prd_count  = gshare_count;
    assign if_prd_index  = gshare_index;

    // Hold PC during stall or initial IMEM warm-up cycle after reset
    assign pc_hold = stall || !if_valid;

    pc_unit u_pc_unit (
        .i_clk         (i_clk),
        .i_rst         (i_rstn),
        .i_redirect    (ex_mispredict),
        .i_redirect_pc (ex_redirect_pc),
        .i_hold        (pc_hold),
        .i_prd_taken   (if_prd_taken),
        .i_prd_pc      (if_prd_target),
        .o_next_pc     (if_next_pc),
        .o_pc          (if_pc),
        .o_pc_four     (if_pc_four)
    );

    assign o_imem_addr = if_next_pc;
    assign o_imem_rden = imem_rden;

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            if_valid <= 1'b0;
        end else if (imem_rden) begin
            if_valid <= 1'b1;
        end
    end

    // ========================================================================
    // IF/ID pipeline register
    // ========================================================================
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            ifid_valid     <= 1'b0;
            ifid_pc        <= 32'd0;
            ifid_pc_four   <= 32'd0;
            ifid_instr     <= 32'd0;
            ifid_prd_hit   <= 1'b0;
            ifid_prd_taken <= 1'b0;
            ifid_prd_pc    <= 32'd0;
            ifid_prd_count <= 2'b01;
            ifid_prd_index <= '0;
        end else if (flush_ifid) begin
            ifid_valid     <= 1'b0;
            ifid_prd_hit   <= 1'b0;
            ifid_prd_taken <= 1'b0;
        end else if (!stall) begin
            ifid_valid     <= if_valid;
            ifid_pc        <= if_pc;
            ifid_pc_four   <= if_pc_four;
            ifid_instr     <= i_imem_rdata;
            ifid_prd_hit   <= if_prd_hit;
            ifid_prd_taken <= if_prd_taken;
            ifid_prd_pc    <= if_prd_pc;
            ifid_prd_count <= if_prd_count;
            ifid_prd_index <= if_prd_index;
        end
    end

    // ========================================================================
    // ID - Instruction Decode
    // ========================================================================
    assign id_rs1_addr = ifid_instr[19:15];
    assign id_rs2_addr = ifid_instr[24:20];
    assign id_rd_addr  = ifid_instr[11:7];
    assign id_funct3   = ifid_instr[14:12];

    controller_unit u_controller (
        .i_clk      (i_clk),
        .i_rstn     (i_rstn),
        .i_instr    (ifid_instr),
        .o_imm_sel  (id_imm_sel),
        .o_opa_sel  (id_opa_sel),
        .o_opb_sel  (id_opb_sel),
        .o_alu_op   (id_alu_op),
        .o_br_un    (),
        .o_bru_op   (id_bru_op),
        .o_rd_wren  (id_rd_wren),
        .o_mem_wren (id_mem_wren),
        .o_mem_rden (id_mem_rden),
        .o_mem_bmsk (),
        .o_wb_sel   (id_wb_sel),
        .o_rs1_used (id_rs1_used),
        .o_rs2_used (id_rs2_used),
        .o_db_valid (id_instr_valid)
    );

    assign id_valid   = ifid_valid && id_instr_valid;
    assign id_rs1_req = ifid_valid && id_rs1_used;
    assign id_rs2_req = ifid_valid && id_rs2_used;

    regfile u_regfile (
        .i_clk      (i_clk),
        .i_rstn     (i_rstn),
        .i_rs1_addr (id_rs1_addr),
        .i_rs2_addr (id_rs2_addr),
        .i_rd_addr  (memwb_rd_addr),
        .i_rd_data  (wb_rd_data),
        .i_rd_wren  (wb_rd_wren),
        .o_rs1_data (id_rf_rs1_data),
        .o_rs2_data (id_rf_rs2_data)
    );

    assign id_rs1_data = fwd_id_rs1 ? wb_rd_data : id_rf_rs1_data;
    assign id_rs2_data = fwd_id_rs2 ? wb_rd_data : id_rf_rs2_data;

    immgen u_immgen (
        .i_instr   (ifid_instr),
        .i_imm_sel (id_imm_sel),
        .o_imm     (id_imm)
    );

    // ========================================================================
    // Hazard detection & forwarding
    // ========================================================================
    hazard_unit u_hazard_unit (
        .i_id_rs1_addr (id_rs1_addr),
        .i_id_rs1_used (id_rs1_req),
        .i_id_rs2_addr (id_rs2_addr),
        .i_id_rs2_used (id_rs2_req),
        .i_ex_valid    (idex_valid),
        .i_ex_rd_wren  (idex_rd_wren),
        .i_ex_rd_addr  (idex_rd_addr),
        .i_ex_is_load  (idex_mem_rden),
        .i_mem_valid   (exmem_valid),
        .i_mem_rd_wren (exmem_rd_wren),
        .i_mem_rd_addr (exmem_rd_addr),
        .i_wb_valid    (memwb_valid),
        .i_wb_rd_wren  (memwb_rd_wren),
        .i_wb_rd_addr  (memwb_rd_addr),
        .i_flush       (ex_mispredict),
        .o_stall       (stall),
        .o_flush_ifid  (flush_ifid),
        .o_flush_idex  (flush_idex),
        .o_imem_rden   (imem_rden)
    );

    forwarding_unit u_forwarding_unit (
        .i_id_rs1_addr (id_rs1_addr),
        .i_id_rs2_addr (id_rs2_addr),
        .i_ex_rs1_addr (idex_rs1_addr),
        .i_ex_rs2_addr (idex_rs2_addr),
        .i_mem_valid   (exmem_valid),
        .i_mem_rd_wren (exmem_rd_wren),
        .i_mem_rd_addr (exmem_rd_addr),
        .i_wb_valid    (memwb_valid),
        .i_wb_rd_wren  (memwb_rd_wren),
        .i_wb_rd_addr  (memwb_rd_addr),
        .o_fwd_ex_rs1  (fwd_ex_rs1),
        .o_fwd_ex_rs2  (fwd_ex_rs2),
        .o_fwd_id_rs1  (fwd_id_rs1),
        .o_fwd_id_rs2  (fwd_id_rs2)
    );

    // ========================================================================
    // ID/EX pipeline register
    // ========================================================================
    assign id_to_ex = id_valid && !flush_idex;

    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            idex_valid     <= 1'b0;
            idex_pc        <= 32'd0;
            idex_pc_four   <= 32'd0;
            idex_rs1_addr  <= 5'd0;
            idex_rs2_addr  <= 5'd0;
            idex_rd_addr   <= 5'd0;
            idex_rs1_data  <= 32'd0;
            idex_rs2_data  <= 32'd0;
            idex_imm       <= 32'd0;
            idex_opa_sel   <= OPA_RS1;
            idex_opb_sel   <= 1'b0;
            idex_alu_op    <= 4'd0;
            idex_bru_op    <= BRU_NONE;
            idex_rd_wren   <= 1'b0;
            idex_mem_wren  <= 1'b0;
            idex_mem_rden  <= 1'b0;
            idex_funct3    <= 3'd0;
            idex_wb_sel    <= WB_ALU;
            idex_prd_hit   <= 1'b0;
            idex_prd_taken <= 1'b0;
            idex_prd_pc    <= 32'd0;
            idex_prd_count <= 2'b01;
            idex_prd_index <= '0;
        end else begin
            idex_valid     <= id_to_ex;
            idex_rd_wren   <= id_rd_wren     && id_to_ex;
            idex_mem_wren  <= id_mem_wren    && id_to_ex;
            idex_mem_rden  <= id_mem_rden    && id_to_ex;
            idex_bru_op    <= id_to_ex ? id_bru_op : BRU_NONE;
            idex_prd_hit   <= ifid_prd_hit   && id_to_ex;
            idex_prd_taken <= ifid_prd_taken && id_to_ex;
            idex_pc        <= ifid_pc;
            idex_pc_four   <= ifid_pc_four;
            idex_rs1_addr  <= id_rs1_addr;
            idex_rs2_addr  <= id_rs2_addr;
            idex_rd_addr   <= id_rd_addr;
            idex_rs1_data  <= id_rs1_data;
            idex_rs2_data  <= id_rs2_data;
            idex_imm       <= id_imm;
            idex_opa_sel   <= id_opa_sel;
            idex_opb_sel   <= id_opb_sel;
            idex_alu_op    <= id_alu_op;
            idex_funct3    <= id_funct3;
            idex_wb_sel    <= id_wb_sel;
            idex_prd_pc    <= ifid_prd_pc;
            idex_prd_count <= ifid_prd_count;
            idex_prd_index <= ifid_prd_index;
        end
    end

    // ========================================================================
    // EX - Execute & Branch Resolution
    // ========================================================================
    always_comb begin
        case (fwd_ex_rs1)
            FWD_MEM: ex_rs1_fwd = mem_fwd_data;
            FWD_WB:  ex_rs1_fwd = wb_rd_data;
            default: ex_rs1_fwd = idex_rs1_data;
        endcase
    end

    always_comb begin
        case (fwd_ex_rs2)
            FWD_MEM: ex_rs2_fwd = mem_fwd_data;
            FWD_WB:  ex_rs2_fwd = wb_rd_data;
            default: ex_rs2_fwd = idex_rs2_data;
        endcase
    end

    always_comb begin
        case (idex_opa_sel)
            OPA_RS1:  ex_alu_a = ex_rs1_fwd;
            OPA_PC:   ex_alu_a = idex_pc;
            OPA_ZERO: ex_alu_a = 32'b0;
            default:  ex_alu_a = 32'b0;
        endcase
    end

    assign ex_alu_b = idex_opb_sel ? idex_imm : ex_rs2_fwd;

    alu32_bit u_alu (
        .i_op_a     (ex_alu_a),
        .i_op_b     (ex_alu_b),
        .i_alu_op   (idex_alu_op),
        .o_alu_data (ex_alu_data)
    );

    bru #(
        .PRD_IDX_W (PRD_IDX_W)
    ) u_bru (
        .i_valid          (idex_valid),
        .i_bru_op         (idex_bru_op),
        .i_rs1_data       (ex_rs1_fwd),
        .i_rs2_data       (ex_rs2_fwd),
        .i_pc             (idex_pc),
        .i_pc_four        (idex_pc_four),
        .i_alu_data       (ex_alu_data),
        .i_prd_hit        (idex_prd_hit),
        .i_prd_taken      (idex_prd_taken),
        .i_prd_pc         (idex_prd_pc),
        .i_prd_count      (idex_prd_count),
        .i_prd_index      (idex_prd_index),
        .o_mispredict     (ex_mispredict),
        .o_redirect_pc    (ex_redirect_pc),
        .o_upd_index      (ex_upd_index),
        .o_upd_pc         (ex_upd_pc),
        .o_upd_btb        (ex_upd_btb),
        .o_upd_bht        (ex_upd_bht),
        .o_upd_valid      (ex_upd_valid),
        .o_actual_taken   (ex_actual_taken),
        .o_is_cond_branch (ex_is_cond_branch)
    );

    // ========================================================================
    // EX/MEM pipeline register
    // ========================================================================
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            exmem_valid      <= 1'b0;
            exmem_pc_four    <= 32'd0;
            exmem_alu_data   <= 32'd0;
            exmem_store_data <= 32'd0;
            exmem_rd_addr    <= 5'd0;
            exmem_rd_wren    <= 1'b0;
            exmem_mem_wren   <= 1'b0;
            exmem_mem_rden   <= 1'b0;
            exmem_funct3     <= 3'd0;
            exmem_wb_sel     <= WB_ALU;
            exmem_is_branch  <= 1'b0;
            exmem_mispred    <= 1'b0;
        end else begin
            exmem_valid      <= idex_valid;
            exmem_pc_four    <= idex_pc_four;
            exmem_alu_data   <= ex_alu_data;
            exmem_store_data <= ex_rs2_fwd;
            exmem_rd_addr    <= idex_rd_addr;
            exmem_rd_wren    <= idex_rd_wren;
            exmem_mem_wren   <= idex_mem_wren;
            exmem_mem_rden   <= idex_mem_rden;
            exmem_funct3     <= idex_funct3;
            exmem_wb_sel     <= idex_wb_sel;
            exmem_is_branch  <= idex_valid && (idex_bru_op != BRU_NONE);
            exmem_mispred    <= ex_mispredict;
        end
    end

    // ========================================================================
    // MEM - System Bus Request
    // ========================================================================
    assign mem_wren     = exmem_valid && exmem_mem_wren;
    assign mem_rden     = exmem_valid && exmem_mem_rden;
    assign mem_fwd_data = (exmem_wb_sel == WB_PC4) ? exmem_pc_four : exmem_alu_data;

    lsu #(
        .N (32),
        .M (4)
    ) u_lsu (
        .i_alu_result     (exmem_alu_data),
        .i_rs2_data       (exmem_store_data),
        .i_lsu_option     (exmem_funct3),
        .i_mem_wren       (mem_wren),
        .i_mem_rden       (mem_rden),
        .o_dmem_addr      (o_dmem_addr),
        .o_dmem_wdata     (o_dmem_wdata),
        .o_dmem_bmsk      (o_dmem_bmsk),
        .o_dmem_wren      (o_dmem_wren),
        .o_dmem_rden      (o_dmem_rden),
        .i_wb_lsu_option  (memwb_funct3),
        .i_wb_address_lsb (memwb_alu_data[1:0]),
        .i_dmem_rdata     (i_dmem_rdata),
        .o_ld_data        (wb_ld_data)
    );

    // ========================================================================
    // MEM/WB pipeline register
    // ========================================================================
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            memwb_valid     <= 1'b0;
            memwb_pc_four   <= 32'd0;
            memwb_alu_data  <= 32'd0;
            memwb_rd_addr   <= 5'd0;
            memwb_rd_wren   <= 1'b0;
            memwb_funct3    <= 3'd0;
            memwb_wb_sel    <= WB_ALU;
            memwb_is_branch <= 1'b0;
            memwb_mispred   <= 1'b0;
        end else begin
            memwb_valid     <= exmem_valid;
            memwb_pc_four   <= exmem_pc_four;
            memwb_alu_data  <= exmem_alu_data;
            memwb_rd_addr   <= exmem_rd_addr;
            memwb_rd_wren   <= exmem_rd_wren;
            memwb_funct3    <= exmem_funct3;
            memwb_wb_sel    <= exmem_wb_sel;
            memwb_is_branch <= exmem_is_branch;
            memwb_mispred   <= exmem_mispred;
        end
    end

    // ========================================================================
    // WB - Write-Back
    // ========================================================================
    always_comb begin
        case (memwb_wb_sel)
            WB_ALU:  wb_rd_data = memwb_alu_data;
            WB_LOAD: wb_rd_data = wb_ld_data;
            WB_PC4:  wb_rd_data = memwb_pc_four;
            default: wb_rd_data = 32'b0;
        endcase
    end

    assign wb_rd_wren   = memwb_valid && memwb_rd_wren;
    assign o_db_valid   = memwb_valid;
    assign o_db_branch  = memwb_valid && memwb_is_branch;
    assign o_db_mispred = memwb_valid && memwb_is_branch && memwb_mispred;

endmodule