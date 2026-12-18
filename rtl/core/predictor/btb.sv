module btb #(
    parameter int PRD_IDX_W = 10
) (
    input  logic                 i_clk,
    input  logic                 i_rstn,

    // Read port (IF stage, synchronous with IMEM)
    input  logic [31:0]          i_fetch_addr,
    input  logic                 i_rden,
    output logic                 o_prd_hit,
    output logic [31:0]          o_prd_target,
    output logic [PRD_IDX_W-1:0] o_prd_index,

    // Update port (EX stage from BRU)
    input  logic                 i_upd_valid,
    input  logic [31:0]          i_upd_pc,
    input  logic [31:0]          i_upd_btb
);

    localparam int ENTRIES = (1 << PRD_IDX_W);
    localparam int TAG_W   = 32 - PRD_IDX_W - 2; // Full upper tag (20 bits when IDX_W=10)

    // BTB storage arrays
    logic               valid_mem  [0:ENTRIES-1];
    logic [TAG_W-1:0]   tag_mem    [0:ENTRIES-1];
    logic [31:0]        target_mem [0:ENTRIES-1];

    // Slice index and full upper tag for read and write addresses
    logic [PRD_IDX_W-1:0] fetch_idx, upd_idx;
    logic [TAG_W-1:0]     fetch_tag, upd_tag;

    assign fetch_idx = i_fetch_addr[PRD_IDX_W+1 : 2];
    assign fetch_tag = i_fetch_addr[31 : PRD_IDX_W+2];

    assign upd_idx   = i_upd_pc[PRD_IDX_W+1 : 2];
    assign upd_tag   = i_upd_pc[31 : PRD_IDX_W+2];

    // Write-to-read bypass when IF fetches the same PC being updated in EX
    logic        bypass_match;
    logic        raw_hit;
    logic [31:0] raw_target;

    assign bypass_match = i_upd_valid && (i_upd_pc == i_fetch_addr);

    always_comb begin
        if (bypass_match) begin
            raw_hit    = 1'b1;
            raw_target = i_upd_btb;
        end else begin
            raw_hit    = valid_mem[fetch_idx] && (tag_mem[fetch_idx] == fetch_tag);
            raw_target = target_mem[fetch_idx];
        end
    end

    // Synchronous array update and registered read output
    integer i;
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            for (i = 0; i < ENTRIES; i = i + 1) begin
                valid_mem[i]  = 1'b0;
                tag_mem[i]    = '0;
                target_mem[i] = 32'd0;
            end
            o_prd_hit    <= 1'b0;
            o_prd_target <= 32'd0;
            o_prd_index  <= '0;
        end else begin
            if (i_upd_valid) begin
                valid_mem[upd_idx]  <= 1'b1;
                tag_mem[upd_idx]    <= upd_tag;
                target_mem[upd_idx] <= i_upd_btb;
            end

            if (i_rden) begin
                o_prd_hit    <= raw_hit;
                o_prd_target <= raw_target;
                o_prd_index  <= fetch_idx;
            end
        end
    end

endmodule