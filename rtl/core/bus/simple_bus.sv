// ============================================================================
// System Bus Interconnect (1-cycle synchronous read response)
// ----------------------------------------------------------------------------
//   DMEM      : 0x8400_xxxx (full 32-bit address forwarded to DMEM)
//   LED       : 0x4000_0000 - 0x4000_0FFF
//   HEX       : 0x4000_1000 - 0x4000_1FFF
//   SW        : 0x4000_2000 - 0x4000_2FFF (read-only)
//   KEY       : 0x4000_3000 - 0x4000_3FFF (read-only)
//   Timer     : 0x4000_4000 - 0x4000_4FFF
//   GPIO      : 0x4000_5000 - 0x4000_5FFF
//   TB Device : 0x4000_F000 - 0x4000_FFFF (write-only)
// ============================================================================

module simple_bus (
    input  logic        i_clk,
    input  logic        i_rstn,

    // CPU interface
    input  logic [31:0] i_cpu_addr,
    input  logic [31:0] i_cpu_wdata,
    input  logic [3:0]  i_cpu_bmsk,
    input  logic        i_cpu_wren,
    input  logic        i_cpu_rden,
    output logic [31:0] o_cpu_rdata,

    // DMEM interface
    input  logic [31:0] i_dmem_rdata,
    output logic [31:0] o_dmem_addr,
    output logic [31:0] o_dmem_wdata,
    output logic [3:0]  o_dmem_bmsk,
    output logic        o_dmem_wren,
    output logic        o_dmem_rden,

    // LED interface
    input  logic [31:0] i_led_rdata,
    output logic [11:0] o_led_addr,
    output logic [31:0] o_led_wdata,
    output logic [3:0]  o_led_bmsk,
    output logic        o_led_wren,

    // HEX display interface
    input  logic [31:0] i_hex_rdata,
    output logic [11:0] o_hex_addr,
    output logic [31:0] o_hex_wdata,
    output logic [3:0]  o_hex_bmsk,
    output logic        o_hex_wren,

    // Switch & button interfaces (read-only)
    input  logic [31:0] i_sw_rdata,
    output logic [11:0] o_sw_addr,
    input  logic [31:0] i_key_rdata,
    output logic [11:0] o_key_addr,

    // Timer interface
    input  logic [31:0] i_timer_rdata,
    output logic [11:0] o_timer_addr,
    output logic [31:0] o_timer_wdata,
    output logic [3:0]  o_timer_bmsk,
    output logic        o_timer_wren,

    // GPIO interface
    input  logic [31:0] i_gpio_rdata,
    output logic [11:0] o_gpio_addr,
    output logic [31:0] o_gpio_wdata,
    output logic [3:0]  o_gpio_bmsk,
    output logic        o_gpio_wren,

    // Testbench device interface (write-only)
    output logic [11:0] o_tb_addr,
    output logic [31:0] o_tb_wdata,
    output logic        o_tb_wren
);

    logic        sel_dmem, sel_led, sel_hex, sel_sw;
    logic        sel_key, sel_timer, sel_gpio, sel_tb;
    logic [31:0] io_rdata;
    logic [31:0] io_rdata_q;
    logic        rsel_dmem_q;

    // Address decoder
    address_decoder u_decoder (
        .i_addr      (i_cpu_addr),
        .o_sel_dmem  (sel_dmem),
        .o_sel_led   (sel_led),
        .o_sel_hex   (sel_hex),
        .o_sel_sw    (sel_sw),
        .o_sel_key   (sel_key),
        .o_sel_timer (sel_timer),
        .o_sel_gpio  (sel_gpio),
        .o_sel_tb    (sel_tb)
    );

    // Request and write-enable routing
    assign o_dmem_addr   = i_cpu_addr;
    assign o_dmem_wdata  = i_cpu_wdata;
    assign o_dmem_bmsk   = i_cpu_bmsk;
    assign o_dmem_wren   = i_cpu_wren && sel_dmem;
    assign o_dmem_rden   = i_cpu_rden && sel_dmem;

    assign o_led_addr    = i_cpu_addr[11:0];
    assign o_led_wdata   = i_cpu_wdata;
    assign o_led_bmsk    = i_cpu_bmsk;
    assign o_led_wren    = i_cpu_wren && sel_led;

    assign o_hex_addr    = i_cpu_addr[11:0];
    assign o_hex_wdata   = i_cpu_wdata;
    assign o_hex_bmsk    = i_cpu_bmsk;
    assign o_hex_wren    = i_cpu_wren && sel_hex;

    assign o_sw_addr     = i_cpu_addr[11:0];
    assign o_key_addr    = i_cpu_addr[11:0];

    assign o_timer_addr  = i_cpu_addr[11:0];
    assign o_timer_wdata = i_cpu_wdata;
    assign o_timer_bmsk  = i_cpu_bmsk;
    assign o_timer_wren  = i_cpu_wren && sel_timer;

    assign o_gpio_addr   = i_cpu_addr[11:0];
    assign o_gpio_wdata  = i_cpu_wdata;
    assign o_gpio_bmsk   = i_cpu_bmsk;
    assign o_gpio_wren   = i_cpu_wren && sel_gpio;

    assign o_tb_addr     = i_cpu_addr[11:0];
    assign o_tb_wdata    = i_cpu_wdata;
    assign o_tb_wren     = i_cpu_wren && sel_tb;

    // I/O read mux (DMEM uses its own synchronous read port; TB device reads as 0)
    bus_read_mux u_read_mux (
        .i_sel_dmem    (1'b0),
        .i_sel_led     (sel_led),
        .i_sel_hex     (sel_hex),
        .i_sel_sw      (sel_sw),
        .i_sel_key     (sel_key),
        .i_sel_timer   (sel_timer),
        .i_sel_gpio    (sel_gpio),
        .i_sel_tb      (sel_tb),
        .i_rdata_dmem  (32'd0),
        .i_rdata_led   (i_led_rdata),
        .i_rdata_hex   (i_hex_rdata),
        .i_rdata_sw    (i_sw_rdata),
        .i_rdata_key   (i_key_rdata),
        .i_rdata_timer (i_timer_rdata),
        .i_rdata_gpio  (i_gpio_rdata),
        .i_rdata_tb    (32'd0),
        .o_cpu_rdata   (io_rdata)
    );

    // Sample I/O read data and DMEM select at the end of the request cycle
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            io_rdata_q  <= 32'd0;
            rsel_dmem_q <= 1'b0;
        end else if (i_cpu_rden) begin
            io_rdata_q  <= io_rdata;
            rsel_dmem_q <= sel_dmem;
        end
    end

    // Response cycle mux (WB stage)
    assign o_cpu_rdata = rsel_dmem_q ? i_dmem_rdata : io_rdata_q;

endmodule