module dmem #(
    parameter logic [31:0] START_ADDR = 32'h8400_0000,
    parameter int unsigned ADDR_WIDTH = 16
) (
    input  logic        i_clk,
    input  logic [31:0] i_addr,
    input  logic [31:0] i_wdata,
    input  logic [3:0]  i_bmsk,
    input  logic        i_wren,
    input  logic        i_rden,   // Read enable (asserted only for loads)
    output logic [31:0] o_rdata
);

    localparam int unsigned DEPTH = 1 << (ADDR_WIDTH - 2);

    // 32-bit word array arranged as 4 byte lanes (3..0) for byte-enable writes
    logic [3:0][7:0] mem [0:DEPTH-1];

    logic                  addr_in_range;
    logic [ADDR_WIDTH-3:0] word_index;
    logic [31:0]           rdata_q;
    logic                  rvalid_q;

    // Address range check (START_ADDR must be aligned to memory size)
    assign addr_in_range = (i_addr[31:ADDR_WIDTH] == START_ADDR[31:ADDR_WIDTH]);
    assign word_index    = i_addr[ADDR_WIDTH-1:2];

    // Synchronous byte-enabled write and registered read
    always_ff @(posedge i_clk) begin
        if (i_wren && addr_in_range) begin
            if (i_bmsk[0]) mem[word_index][0] <= i_wdata[7:0];
            if (i_bmsk[1]) mem[word_index][1] <= i_wdata[15:8];
            if (i_bmsk[2]) mem[word_index][2] <= i_wdata[23:16];
            if (i_bmsk[3]) mem[word_index][3] <= i_wdata[31:24];
        end

        if (i_rden) begin
            rdata_q  <= mem[word_index];
            rvalid_q <= addr_in_range;
        end
    end

    // Return 0 on out-of-range read
    assign o_rdata = rvalid_q ? rdata_q : 32'b0;

endmodule