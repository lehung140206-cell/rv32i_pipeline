//------------------------------------------------------------------------------
// Branch History Table (BHT)
//------------------------------------------------------------------------------
module bht #(
    parameter int PRD_IDX_W = 8
) (
    input  logic                 i_clk,
    input  logic                 i_rstn,

    // Fetch read interface
    input  logic [31:0]          i_fetch_addr,
    input  logic                 i_rden,
    output logic [1:0]           o_prd_count,

    // Branch resolution update interface
    input  logic                 i_upd_valid,
    input  logic [PRD_IDX_W-1:0] i_upd_index,
    input  logic [1:0]           i_upd_bht
);

    //--------------------------------------------------------------------------
    // Local parameters
    //--------------------------------------------------------------------------
    localparam int ENTRIES = (1 << PRD_IDX_W);

    //--------------------------------------------------------------------------
    // Internal signals
    //--------------------------------------------------------------------------
    logic [1:0]           bht_mem [0:ENTRIES-1];
    logic [PRD_IDX_W-1:0] fetch_idx;
    logic [1:0]           raw_count;
    logic                 bypass_match;

    //--------------------------------------------------------------------------
    // Index Extraction & Lookup
    //--------------------------------------------------------------------------
    assign fetch_idx    = i_fetch_addr[PRD_IDX_W+1 : 2];
    assign bypass_match = i_upd_valid && (i_upd_index == fetch_idx);

    always_comb begin
        if (bypass_match)
            raw_count = i_upd_bht;
        else
            raw_count = bht_mem[fetch_idx];
    end

    //--------------------------------------------------------------------------
    // Sequential Storage & Output Register
    //--------------------------------------------------------------------------
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            for (int i = 0; i < ENTRIES; i++) begin
                bht_mem[i] <= 2'b01; // Initialize to weakly not-taken
            end
            o_prd_count <= 2'b01;
        end else begin
            if (i_upd_valid) begin
                bht_mem[i_upd_index] <= i_upd_bht;
            end

            if (i_rden) begin
                o_prd_count <= raw_count;
            end
        end
    end

endmodule