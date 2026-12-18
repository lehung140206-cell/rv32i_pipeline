module regfile (
    input  logic        i_clk,
    input  logic        i_rstn,

    // Read ports
    input  logic [4:0]  i_rs1_addr,
    input  logic [4:0]  i_rs2_addr,
    output logic [31:0] o_rs1_data,
    output logic [31:0] o_rs2_data,

    // Write port
    input  logic [4:0]  i_rd_addr,
    input  logic [31:0] i_rd_data,
    input  logic        i_rd_wren
);

    localparam int NUM_REGS = 32;

    logic [31:0] regs [0:NUM_REGS-1];

    // Synchronous write with async active-low reset (x0 is unwritable)
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            for (int i = 0; i < NUM_REGS; i++) begin
                regs[i] <= 32'd0;
            end
        end else if (i_rd_wren && (i_rd_addr != 5'd0)) begin
            regs[i_rd_addr] <= i_rd_data;
        end
    end

    // Asynchronous read (x0 hardwired to zero)
    assign o_rs1_data = (i_rs1_addr == 5'd0) ? 32'd0 : regs[i_rs1_addr];
    assign o_rs2_data = (i_rs2_addr == 5'd0) ? 32'd0 : regs[i_rs2_addr];

endmodule