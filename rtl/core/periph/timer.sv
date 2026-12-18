module timer (
    input  logic        i_clk,
    input  logic        i_rstn,

    // Simple bus interface
    input  logic [11:0] i_addr,
    input  logic [31:0] i_wdata,
    input  logic [3:0]  i_bmsk,
    input  logic        i_wren,
    output logic [31:0] o_rdata
);

    // Internal registers and signals
    logic        en_reg;     // Bit 0 of CTRL: Enable
    logic        clr_pulse;  // Bit 1 of CTRL: Clear (1-cycle pulse)
    logic [63:0] count_64;
    logic        is_ctrl_addr;

    // 1. Address decoding & clear pulse generation
    assign is_ctrl_addr = ({i_addr[11:2], 2'b00} == 12'h000);

    // Generate a 1-cycle clear pulse when CPU writes bit[1] = 1 to CTRL (+0x0)
    assign clr_pulse = i_wren && is_ctrl_addr && i_bmsk[0] && i_wdata[1];

    // 2. 64-bit counter instantiation
    counter_64bit u_counter (
        .i_clk   (i_clk),
        .i_rstn  (i_rstn),
        .i_clr   (clr_pulse),
        .i_en    (en_reg),
        .o_count (count_64)
    );

    // 3. Sequential logic: write to CTRL register
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            en_reg <= 1'b0;
        end else if (i_wren && is_ctrl_addr && i_bmsk[0]) begin
            en_reg <= i_wdata[0];
        end
    end

    // 4. Combinational logic: read registers and return to bus
    always_comb begin
        case ({i_addr[11:2], 2'b00})
            12'h000: o_rdata = {31'd0, en_reg};  // +0x0: CTRL (CLR bit always reads as 0)
            12'h004: o_rdata = count_64[31:0];   // +0x4: COUNT_LO
            12'h008: o_rdata = count_64[63:32];  // +0x8: COUNT_HI
            default: o_rdata = 32'd0;            // Unused offsets return 0
        endcase
    end

endmodule