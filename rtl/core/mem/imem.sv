module imem #(
    parameter logic [31:0] START_ADDR  = 32'h8000_0000,
    parameter int unsigned ADDR_WIDTH  = 19,
    parameter string       PROGRAMFILE = ""
) (
    input  logic        i_clk,
    input  logic        i_rden,   // Read enable (low holds the last fetched instruction)
    input  logic [31:0] i_addr,   // Next PC from processor
    output logic [31:0] o_data    // Instruction sampled on the previous clock edge
);

    localparam int unsigned DEPTH = 1 << ADDR_WIDTH;

    // Byte-addressed memory (START_ADDR must be aligned to memory size)
    logic [7:0] mem [0:DEPTH-1];

    logic                  addr_in_range;
    logic                  instr_aligned;
    logic [ADDR_WIDTH-1:0] byte_index_0;
    logic [ADDR_WIDTH-1:0] byte_index_1;
    logic [ADDR_WIDTH-1:0] byte_index_2;
    logic [ADDR_WIDTH-1:0] byte_index_3;
    logic [31:0]           rdata_q;
    logic                  rvalid_q;

    // Address range and 4-byte alignment checks (RV32I)
    assign addr_in_range = (i_addr[31:ADDR_WIDTH] == START_ADDR[31:ADDR_WIDTH]);
    assign instr_aligned = (i_addr[1:0] == 2'b00);

    // Byte offsets for little-endian 32-bit instruction fetch
    assign byte_index_0  = {i_addr[ADDR_WIDTH-1:2], 2'b00};
    assign byte_index_1  = {i_addr[ADDR_WIDTH-1:2], 2'b01};
    assign byte_index_2  = {i_addr[ADDR_WIDTH-1:2], 2'b10};
    assign byte_index_3  = {i_addr[ADDR_WIDTH-1:2], 2'b11};

    // Load instruction memory image at simulation start
    initial begin
        if (PROGRAMFILE != "") begin
            $readmemh(PROGRAMFILE, mem);
        end
    end

    // Synchronous little-endian fetch (holds output when i_rden is low)
    always_ff @(posedge i_clk) begin
        if (i_rden) begin
            rdata_q  <= {
                mem[byte_index_3],
                mem[byte_index_2],
                mem[byte_index_1],
                mem[byte_index_0]
            };
            rvalid_q <= addr_in_range && instr_aligned;
        end
    end

    // Return 0 on out-of-range or misaligned access
    assign o_data = rvalid_q ? rdata_q : 32'b0;

endmodule