module hazard_unit #(
    parameter bit FWD_EN = 1'b1
) (
    // Source registers in ID stage
    input  logic [4:0] i_id_rs1_addr,
    input  logic       i_id_rs1_used,
    input  logic [4:0] i_id_rs2_addr,
    input  logic       i_id_rs2_used,

    // Destination registers in EX, MEM, and WB stages
    input  logic       i_ex_valid,
    input  logic       i_ex_rd_wren,
    input  logic [4:0] i_ex_rd_addr,
    input  logic       i_ex_is_load,

    input  logic       i_mem_valid,
    input  logic       i_mem_rd_wren,
    input  logic [4:0] i_mem_rd_addr,

    input  logic       i_wb_valid,
    input  logic       i_wb_rd_wren,
    input  logic [4:0] i_wb_rd_addr,

    // Branch mispredict flush from EX stage (BRU)
    input  logic       i_flush,

    // Pipeline control outputs
    output logic       o_stall,
    output logic       o_flush_ifid,
    output logic       o_flush_idex,
    output logic       o_imem_rden
);

    logic rs1_nz, rs2_nz;
    logic ex_match, mem_match, wb_match;
    logic raw_stall;

    // Ignore x0 since it is hardwired to zero
    assign rs1_nz = i_id_rs1_used && (i_id_rs1_addr != 5'd0);
    assign rs2_nz = i_id_rs2_used && (i_id_rs2_addr != 5'd0);

    // RAW dependency detection across pipeline stages
    assign ex_match  = i_ex_valid  && i_ex_rd_wren  &&
                       ((rs1_nz && (i_id_rs1_addr == i_ex_rd_addr)) ||
                        (rs2_nz && (i_id_rs2_addr == i_ex_rd_addr)));

    assign mem_match = i_mem_valid && i_mem_rd_wren &&
                       ((rs1_nz && (i_id_rs1_addr == i_mem_rd_addr)) ||
                        (rs2_nz && (i_id_rs2_addr == i_mem_rd_addr)));

    assign wb_match  = i_wb_valid  && i_wb_rd_wren  &&
                       ((rs1_nz && (i_id_rs1_addr == i_wb_rd_addr)) ||
                        (rs2_nz && (i_id_rs2_addr == i_wb_rd_addr)));

    // With forwarding enabled, only load-use hazards require a stall
    assign raw_stall = FWD_EN ? (ex_match && i_ex_is_load)
                              : (ex_match || mem_match || wb_match);

    // Flush has higher priority than stall
    assign o_stall      = raw_stall && !i_flush;
    assign o_flush_ifid = i_flush;
    assign o_flush_idex = i_flush || raw_stall;
    assign o_imem_rden  = !o_stall;

endmodule