module gshare #(
    parameter int PRD_IDX_W = 8
) (
    input  logic                 i_clk,
    input  logic                 i_rstn,

    // Read port (IF stage, synchronous with if_next_pc and imem_rden)
    input  logic [31:0]          i_fetch_addr,
    input  logic                 i_rden,
    output logic [1:0]           o_prd_count,
    output logic [PRD_IDX_W-1:0] o_prd_index,

    // Update port (EX stage, from BRU)
    input  logic                 i_upd_valid,
    input  logic [PRD_IDX_W-1:0] i_upd_index,
    input  logic [1:0]           i_upd_bht,
    input  logic                 i_is_cond_branch,
    input  logic                 i_actual_taken
);

    localparam int         ENTRIES      = (1 << PRD_IDX_W);
    localparam logic [1:0] INIT_COUNTER = 2'b01; // Weakly Not Taken

    // Pattern History Table (2-bit saturating counters) & Global History Register
    logic [1:0]           pht_mem [0:ENTRIES-1];
    logic [PRD_IDX_W-1:0] ghr_q;
    logic [PRD_IDX_W-1:0] ghr_next;

    logic [PRD_IDX_W-1:0] fetch_pc_idx;
    logic [PRD_IDX_W-1:0] raw_pht_idx;
    logic [1:0]           raw_count;
    logic                 bypass_match;

    // Next global history value updated on conditional branches
    assign ghr_next     = i_is_cond_branch ? {ghr_q[PRD_IDX_W-2:0], i_actual_taken} : ghr_q;

    // Gshare index hash: PC index XOR global history
    assign fetch_pc_idx = i_fetch_addr[PRD_IDX_W+1:2];
    assign raw_pht_idx  = fetch_pc_idx ^ ghr_q;

    // Write-to-read bypass when EX updates the same PHT index being fetched
    assign bypass_match = i_upd_valid && (i_upd_index == raw_pht_idx);
    assign raw_count    = bypass_match ? i_upd_bht : pht_mem[raw_pht_idx];

    // Synchronous GHR/PHT updates and registered read output
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            ghr_q <= '0;
            for (int i = 0; i < ENTRIES; i++) begin
                pht_mem[i] = INIT_COUNTER;
            end
            o_prd_count <= INIT_COUNTER;
            o_prd_index <= '0;
        end else begin
            ghr_q <= ghr_next;

            if (i_upd_valid) begin
                pht_mem[i_upd_index] <= i_upd_bht;
            end

            if (i_rden) begin
                o_prd_count <= raw_count;
                o_prd_index <= raw_pht_idx;
            end
        end
    end

endmodule