module hex_display (
    input  logic        i_clk,
    input  logic        i_rstn,

    // Simple bus interface
    input  logic [11:0] i_addr,
    input  logic [31:0] i_wdata,
    input  logic [3:0]  i_bmsk,
    input  logic        i_wren,
    output logic [31:0] o_rdata,

    // Active-low 7-segment display outputs
    output logic [6:0]  o_hex0,
    output logic [6:0]  o_hex1,
    output logic [6:0]  o_hex2,
    output logic [6:0]  o_hex3,
    output logic [6:0]  o_hex4,
    output logic [6:0]  o_hex5,
    output logic [6:0]  o_hex6,
    output logic [6:0]  o_hex7
);

    localparam int NUM_DIGITS = 8;

    // 7-bit segment registers (1 = ON, 0 = OFF)
    logic [6:0] reg_hex [0:NUM_DIGITS-1];

    logic       addr_valid;
    logic [2:0] hex_idx;

    // Valid offsets: 0x000 - 0x01C (word-aligned)
    assign addr_valid = (i_addr[11:5] == 7'd0);
    assign hex_idx    = i_addr[4:2];

    // Synchronous register write (byte lane 0 carries the 7-bit pattern)
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            for (int i = 0; i < NUM_DIGITS; i++) begin
                reg_hex[i] <= 7'd0;
            end
        end else if (i_wren && i_bmsk[0] && addr_valid) begin
            reg_hex[hex_idx] <= i_wdata[6:0];
        end
    end

    // Combinational readback (unused upper bits return 0)
    assign o_rdata = addr_valid ? {25'd0, reg_hex[hex_idx]} : 32'd0;

    // Invert for active-low physical 7-segment pins
    assign o_hex0 = ~reg_hex[0];
    assign o_hex1 = ~reg_hex[1];
    assign o_hex2 = ~reg_hex[2];
    assign o_hex3 = ~reg_hex[3];
    assign o_hex4 = ~reg_hex[4];
    assign o_hex5 = ~reg_hex[5];
    assign o_hex6 = ~reg_hex[6];
    assign o_hex7 = ~reg_hex[7];

endmodule