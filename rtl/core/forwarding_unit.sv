module forwarding_unit #(
    parameter bit FWD_EN = 1'b1
) (
    // Sources of the instruction in ID
    input  logic [4:0] i_id_rs1_addr,
    input  logic [4:0] i_id_rs2_addr,
    // Sources of the instruction in EX (carried in ID/EX)
    input  logic [4:0] i_ex_rs1_addr,
    input  logic [4:0] i_ex_rs2_addr,
    // Producer in MEM
    input  logic       i_mem_valid,
    input  logic       i_mem_rd_wren,
    input  logic [4:0] i_mem_rd_addr,
    // Producer in WB
    input  logic       i_wb_valid,
    input  logic       i_wb_rd_wren,
    input  logic [4:0] i_wb_rd_addr,
    // Mux selects
    output logic [1:0] o_fwd_ex_rs1,
    output logic [1:0] o_fwd_ex_rs2,
    output logic       o_fwd_id_rs1,
    output logic       o_fwd_id_rs2
);

    localparam logic [1:0] FWD_REG = 2'b00;
    localparam logic [1:0] FWD_MEM = 2'b01;
    localparam logic [1:0] FWD_WB  = 2'b10;

    logic mem_writes, wb_writes;

    assign mem_writes = FWD_EN & i_mem_valid & i_mem_rd_wren & (i_mem_rd_addr != 5'd0);
    assign wb_writes  = FWD_EN & i_wb_valid  & i_wb_rd_wren  & (i_wb_rd_addr  != 5'd0);

    // EX operand rs1: MEM has priority over WB
    always_comb begin
        if (mem_writes && (i_mem_rd_addr == i_ex_rs1_addr))
            o_fwd_ex_rs1 = FWD_MEM;
        else if (wb_writes && (i_wb_rd_addr == i_ex_rs1_addr))
            o_fwd_ex_rs1 = FWD_WB;
        else
            o_fwd_ex_rs1 = FWD_REG;
    end

    // EX operand rs2: MEM has priority over WB
    always_comb begin
        if (mem_writes && (i_mem_rd_addr == i_ex_rs2_addr))
            o_fwd_ex_rs2 = FWD_MEM;
        else if (wb_writes && (i_wb_rd_addr == i_ex_rs2_addr))
            o_fwd_ex_rs2 = FWD_WB;
        else
            o_fwd_ex_rs2 = FWD_REG;
    end

    // WB -> ID
    assign o_fwd_id_rs1 = wb_writes & (i_wb_rd_addr == i_id_rs1_addr);
    assign o_fwd_id_rs2 = wb_writes & (i_wb_rd_addr == i_id_rs2_addr);

endmodule
