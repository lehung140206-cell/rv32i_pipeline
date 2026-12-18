module lsu #(
    parameter int N = 32,
    parameter int M = 4
) (
    // MEM stage: memory request
    input  logic [N-1:0] i_alu_result,
    input  logic [N-1:0] i_rs2_data,
    input  logic [2:0]   i_lsu_option,     // funct3 from MEM stage
    input  logic         i_mem_wren,
    input  logic         i_mem_rden,

    // Bus / DMEM request interface
    output logic [N-1:0] o_dmem_addr,
    output logic [N-1:0] o_dmem_wdata,
    output logic [M-1:0] o_dmem_bmsk,
    output logic         o_dmem_wren,
    output logic         o_dmem_rden,

    // WB stage: memory response
    input  logic [2:0]   i_wb_lsu_option,  // funct3 registered from MEM to WB
    input  logic [1:0]   i_wb_address_lsb, // addr[1:0] registered from MEM to WB
    input  logic [N-1:0] i_dmem_rdata,

    // Aligned load data to write-back mux
    output logic [N-1:0] o_ld_data
);

    assign o_dmem_addr = i_alu_result;
    assign o_dmem_rden = i_mem_rden;

    // Store alignment and byte-mask generation (MEM stage)
    store_unit #(
        .N (N),
        .M (M)
    ) u_store (
        .i_lsu_option  (i_lsu_option),
        .i_address_lsb (i_alu_result[1:0]),
        .i_rs2_data    (i_rs2_data),
        .i_mem_wren    (i_mem_wren),
        .o_dmem_wdata  (o_dmem_wdata),
        .o_dmem_bmsk   (o_dmem_bmsk),
        .o_dmem_wren   (o_dmem_wren)
    );

    // Load lane selection and sign/zero extension (WB stage)
    load_unit #(
        .N (N)
    ) u_load (
        .i_lsu_option  (i_wb_lsu_option),
        .i_address_lsb (i_wb_address_lsb),
        .i_dmem_rdata  (i_dmem_rdata),
        .o_ld_data     (o_ld_data)
    );

endmodule