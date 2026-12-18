module sw_btn (
    input  logic        i_clk,
    input  logic        i_rstn,

    // Switch read channel (0x4000_2000 - 0x4000_2FFF)
    input  logic [11:0] i_sw_addr,
    output logic [31:0] o_sw_rdata,

    // Button read channel (0x4000_3000 - 0x4000_3FFF)
    input  logic [11:0] i_key_addr,
    output logic [31:0] o_key_rdata,

    // Physical inputs
    input  logic [17:0] i_sw,
    input  logic [3:0]  i_key
);

    // Register offsets (word-aligned)
    localparam logic [11:0] ADDR_SW  = 12'h000;
    localparam logic [11:0] ADDR_KEY = 12'h000;

    // 2-FF synchronizer registers
    logic [17:0] sw_sync1,  sw_sync2;
    logic [3:0]  key_sync1, key_sync2;

    // Synchronize asynchronous inputs (invert active-low pushbuttons to active-high)
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            sw_sync1  <= 18'd0;
            sw_sync2  <= 18'd0;
            key_sync1 <= 4'd0;
            key_sync2 <= 4'd0;
        end else begin
            sw_sync1  <= i_sw;
            key_sync1 <= ~i_key;

            sw_sync2  <= sw_sync1;
            key_sync2 <= key_sync1;
        end
    end

    // Combinational readback
    assign o_sw_rdata  = ({i_sw_addr[11:2],  2'b00} == ADDR_SW)  ? {14'd0, sw_sync2}  : 32'd0;
    assign o_key_rdata = ({i_key_addr[11:2], 2'b00} == ADDR_KEY) ? {28'd0, key_sync2} : 32'd0;

endmodule