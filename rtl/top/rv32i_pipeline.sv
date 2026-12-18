module rv32i_pipeline (
    input  logic        i_clk,
    input  logic        i_rstn,

    // Switch & button inputs
    input  logic [17:0] i_sw,
    input  logic [3:0]  i_key,

    // LED outputs
    output logic [31:0] o_ledr,
    output logic [31:0] o_ledg,
    output logic [31:0] o_ledb,

    // Seven-segment display outputs
    output logic [6:0]  o_hex0,
    output logic [6:0]  o_hex1,
    output logic [6:0]  o_hex2,
    output logic [6:0]  o_hex3,
    output logic [6:0]  o_hex4,
    output logic [6:0]  o_hex5,
    output logic [6:0]  o_hex6,
    output logic [6:0]  o_hex7,

    // GPIO interface
    input  logic [31:0] i_gpio_in,
    output logic [31:0] o_gpio_out,
    output logic [31:0] o_gpio_dir,

    // Debug & testbench interface
    output logic        o_event_valid,
    output logic [31:0] o_event_data,
    output logic        o_print_valid,
    output logic [7:0]  o_print_char,
    output logic        o_halt,
    output logic        o_db_valid,
    output logic        o_db_branch,
    output logic        o_db_mispred
);

    // Memory map & default synthesis memory configuration (16 KiB each)
    localparam logic [31:0] IMEM_START_ADDR = 32'h8000_0000;
    localparam logic [31:0] DMEM_START_ADDR = 32'h8400_0000;

`ifdef PROGRAMFILE
    localparam int unsigned IMEM_ADDR_W = `IMEM_ADDR_WIDTH;
    localparam int unsigned DMEM_ADDR_W = `DMEM_ADDR_WIDTH;
    localparam string       IMEM_FILE   = `PROGRAMFILE;
`else
    localparam int unsigned IMEM_ADDR_W = 14;
    localparam int unsigned DMEM_ADDR_W = 14;
    localparam string       IMEM_FILE   = "program.hex";
`endif

    // CPU <-> IMEM
    logic [31:0] imem_addr, imem_rdata;
    logic        imem_rden;

    // CPU <-> Simple Bus
    logic [31:0] core_bus_addr, core_bus_wdata, bus_core_rdata;
    logic [3:0]  core_bus_bmsk;
    logic        core_bus_wren, core_bus_rden;

    // Simple Bus <-> DMEM
    logic [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    logic [3:0]  dmem_bmsk;
    logic        dmem_wren, dmem_rden;

    // Simple Bus <-> LED
    logic [11:0] led_addr;
    logic [31:0] led_wdata, led_rdata;
    logic [3:0]  led_bmsk;
    logic        led_wren;

    // Simple Bus <-> HEX
    logic [11:0] hex_addr;
    logic [31:0] hex_wdata, hex_rdata;
    logic [3:0]  hex_bmsk;
    logic        hex_wren;

    // Simple Bus <-> SW & KEY
    logic [11:0] sw_addr, key_addr;
    logic [31:0] sw_rdata, key_rdata;

    // Simple Bus <-> Timer
    logic [11:0] timer_addr;
    logic [31:0] timer_wdata, timer_rdata;
    logic [3:0]  timer_bmsk;
    logic        timer_wren;

    // Simple Bus <-> GPIO
    logic [11:0] gpio_addr;
    logic [31:0] gpio_wdata, gpio_rdata;
    logic [3:0]  gpio_bmsk;
    logic        gpio_wren;

    // Simple Bus <-> TB Device
    logic [11:0] tb_addr;
    logic [31:0] tb_wdata;
    logic        tb_wren;

    // Pipelined RV32I core (forwarding + BTB + Gshare)
    pipelined u_core (
        .i_clk        (i_clk),
        .i_rstn       (i_rstn),
        .o_imem_addr  (imem_addr),
        .o_imem_rden  (imem_rden),
        .i_imem_rdata (imem_rdata),
        .o_dmem_addr  (core_bus_addr),
        .o_dmem_wdata (core_bus_wdata),
        .o_dmem_bmsk  (core_bus_bmsk),
        .o_dmem_wren  (core_bus_wren),
        .o_dmem_rden  (core_bus_rden),
        .i_dmem_rdata (bus_core_rdata),
        .o_db_valid   (o_db_valid),
        .o_db_branch  (o_db_branch),
        .o_db_mispred (o_db_mispred)
    );

    // Instruction memory (synchronous read)
    imem #(
        .START_ADDR  (IMEM_START_ADDR),
        .ADDR_WIDTH  (IMEM_ADDR_W),
        .PROGRAMFILE (IMEM_FILE)
    ) u_imem (
        .i_clk  (i_clk),
        .i_rden (imem_rden),
        .i_addr (imem_addr),
        .o_data (imem_rdata)
    );

    // Data memory (synchronous read, byte-enabled write)
    dmem #(
        .START_ADDR (DMEM_START_ADDR),
        .ADDR_WIDTH (DMEM_ADDR_W)
    ) u_dmem (
        .i_clk   (i_clk),
        .i_addr  (dmem_addr),
        .i_wdata (dmem_wdata),
        .i_bmsk  (dmem_bmsk),
        .i_wren  (dmem_wren),
        .i_rden  (dmem_rden),
        .o_rdata (dmem_rdata)
    );

    // System interconnect bus (read data returned one cycle after request)
    simple_bus u_bus (
        .i_clk         (i_clk),
        .i_rstn        (i_rstn),
        .i_cpu_addr    (core_bus_addr),
        .i_cpu_wdata   (core_bus_wdata),
        .i_cpu_bmsk    (core_bus_bmsk),
        .i_cpu_wren    (core_bus_wren),
        .i_cpu_rden    (core_bus_rden),
        .o_cpu_rdata   (bus_core_rdata),
        .i_dmem_rdata  (dmem_rdata),
        .o_dmem_addr   (dmem_addr),
        .o_dmem_wdata  (dmem_wdata),
        .o_dmem_bmsk   (dmem_bmsk),
        .o_dmem_wren   (dmem_wren),
        .o_dmem_rden   (dmem_rden),
        .i_led_rdata   (led_rdata),
        .o_led_addr    (led_addr),
        .o_led_wdata   (led_wdata),
        .o_led_bmsk    (led_bmsk),
        .o_led_wren    (led_wren),
        .i_hex_rdata   (hex_rdata),
        .o_hex_addr    (hex_addr),
        .o_hex_wdata   (hex_wdata),
        .o_hex_bmsk    (hex_bmsk),
        .o_hex_wren    (hex_wren),
        .i_sw_rdata    (sw_rdata),
        .o_sw_addr     (sw_addr),
        .i_key_rdata   (key_rdata),
        .o_key_addr    (key_addr),
        .i_timer_rdata (timer_rdata),
        .o_timer_addr  (timer_addr),
        .o_timer_wdata (timer_wdata),
        .o_timer_bmsk  (timer_bmsk),
        .o_timer_wren  (timer_wren),
        .i_gpio_rdata  (gpio_rdata),
        .o_gpio_addr   (gpio_addr),
        .o_gpio_wdata  (gpio_wdata),
        .o_gpio_bmsk   (gpio_bmsk),
        .o_gpio_wren   (gpio_wren),
        .o_tb_addr     (tb_addr),
        .o_tb_wdata    (tb_wdata),
        .o_tb_wren     (tb_wren)
    );

    // LED controller
    led u_led (
        .i_clk   (i_clk),
        .i_rstn  (i_rstn),
        .i_addr  (led_addr),
        .i_wdata (led_wdata),
        .i_bmsk  (led_bmsk),
        .i_wren  (led_wren),
        .o_rdata (led_rdata),
        .o_ledr  (o_ledr),
        .o_ledg  (o_ledg),
        .o_ledb  (o_ledb)
    );

    // Seven-segment display controller
    hex_display u_hex (
        .i_clk   (i_clk),
        .i_rstn  (i_rstn),
        .i_addr  (hex_addr),
        .i_wdata (hex_wdata),
        .i_bmsk  (hex_bmsk),
        .i_wren  (hex_wren),
        .o_rdata (hex_rdata),
        .o_hex0  (o_hex0),
        .o_hex1  (o_hex1),
        .o_hex2  (o_hex2),
        .o_hex3  (o_hex3),
        .o_hex4  (o_hex4),
        .o_hex5  (o_hex5),
        .o_hex6  (o_hex6),
        .o_hex7  (o_hex7)
    );

    // Switch & button controller
    sw_btn u_sw_btn (
        .i_clk       (i_clk),
        .i_rstn      (i_rstn),
        .i_sw_addr   (sw_addr),
        .o_sw_rdata  (sw_rdata),
        .i_key_addr  (key_addr),
        .o_key_rdata (key_rdata),
        .i_sw        (i_sw),
        .i_key       (i_key)
    );

    // 64-bit timer
    timer u_timer (
        .i_clk   (i_clk),
        .i_rstn  (i_rstn),
        .i_addr  (timer_addr),
        .i_wdata (timer_wdata),
        .i_bmsk  (timer_bmsk),
        .i_wren  (timer_wren),
        .o_rdata (timer_rdata)
    );

    // GPIO controller
    gpio_ctrl u_gpio (
        .i_clk      (i_clk),
        .i_rstn     (i_rstn),
        .i_addr     (gpio_addr),
        .i_wdata    (gpio_wdata),
        .i_bmsk     (gpio_bmsk),
        .i_wren     (gpio_wren),
        .o_rdata    (gpio_rdata),
        .i_gpio_in  (i_gpio_in),
        .o_gpio_out (o_gpio_out),
        .o_gpio_dir (o_gpio_dir)
    );

    // Testbench debug interface (combinational)
    tb_device u_tb_dev (
        .i_addr        (tb_addr),
        .i_wdata       (tb_wdata),
        .i_wren        (tb_wren),
        .o_event_valid (o_event_valid),
        .o_event_data  (o_event_data),
        .o_print_valid (o_print_valid),
        .o_print_char  (o_print_char),
        .o_halt        (o_halt)
    );

endmodule