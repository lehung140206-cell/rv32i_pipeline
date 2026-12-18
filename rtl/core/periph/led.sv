module led (
    input  logic        i_clk,
    input  logic        i_rstn,

    // Simple bus interface
    input  logic [11:0] i_addr,
    input  logic [31:0] i_wdata,
    input  logic [3:0]  i_bmsk,
    input  logic        i_wren,
    output logic [31:0] o_rdata,

    // LED outputs
    output logic [31:0] o_ledr,
    output logic [31:0] o_ledg,
    output logic [31:0] o_ledb
);

    // Register offsets (word-aligned)
    localparam logic [11:0] ADDR_LEDR = 12'h000;
    localparam logic [11:0] ADDR_LEDG = 12'h004;
    localparam logic [11:0] ADDR_LEDB = 12'h008;

    logic [11:0] word_addr;
    logic [17:0] reg_ledr;
    logic [7:0]  reg_ledg;
    logic        reg_ledb;

    assign word_addr = {i_addr[11:2], 2'b00};

    // Synchronous byte-enabled register write
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            reg_ledr <= 18'd0;
            reg_ledg <= 8'd0;
            reg_ledb <= 1'b0;
        end else if (i_wren) begin
            case (word_addr)
                ADDR_LEDR: begin
                    if (i_bmsk[0]) reg_ledr[7:0]   <= i_wdata[7:0];
                    if (i_bmsk[1]) reg_ledr[15:8]  <= i_wdata[15:8];
                    if (i_bmsk[2]) reg_ledr[17:16] <= i_wdata[17:16];
                end
                ADDR_LEDG: begin
                    if (i_bmsk[0]) reg_ledg[7:0]   <= i_wdata[7:0];
                end
                ADDR_LEDB: begin
                    if (i_bmsk[0]) reg_ledb        <= i_wdata[0];
                end
                default: ;
            endcase
        end
    end

    // Combinational register readback
    always_comb begin
        case (word_addr)
            ADDR_LEDR: o_rdata = {14'd0, reg_ledr};
            ADDR_LEDG: o_rdata = {24'd0, reg_ledg};
            ADDR_LEDB: o_rdata = {31'd0, reg_ledb};
            default:   o_rdata = 32'd0;
        endcase
    end

    assign o_ledr = {14'd0, reg_ledr};
    assign o_ledg = {24'd0, reg_ledg};
    assign o_ledb = {31'd0, reg_ledb};

endmodule