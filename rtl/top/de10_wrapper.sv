// =============================================================================
// de10_wrapper.sv — FPGA Top-Level Wrapper for Terasic DE10-Standard
//
// Target  : Intel Cyclone V (5CSXFC6D6F31C6)
// Features:
//   - Clock : CLOCK_50 divided by 2^DIV_LOG2 (default DIV_LOG2 = 1 -> 25 MHz)
//   - Reset : Automatic power-on reset (16 MCU cycles) + manual reset by
//             holding KEY0 and KEY3 together (keeps all 4 KEYs free for apps)
//   - KEY   : 2-FF synchronizer + 8-sample debounce (~10.5 ms @ 25 MHz)
//   - SW    : Mapped to SW[9:0]; upper bits tied to 0
//   - IO    : LEDR[9:0], HEX0..HEX5, and 32-bit bidirectional GPIO[31:0]
//
// Notes:
//   - Port names must match the DE10-Standard Quartus pin assignment (.qsf).
//   - Leave PROGRAMFILE undefined in Quartus so rv32i_pipeline selects its
//     FPGA synthesis memory configuration (16 KiB IMEM / 16 KiB DMEM).
// =============================================================================

module de10_wrapper #(
    parameter int DIV_LOG2 = 1,   // MCU clock = 50 MHz / 2^DIV_LOG2 (1 -> 25 MHz)
    parameter int TICK_BIT = 14   // Debounce sample every 2^(TICK_BIT+1) MCU cycles
)(
    input  logic        CLOCK_50,
    input  logic [ 3:0] KEY,      // Active-low push buttons
    input  logic [ 9:0] SW,       // Slide switches
    output logic [ 9:0] LEDR,     // Red LEDs
    output logic [ 6:0] HEX0,
    output logic [ 6:0] HEX1,
    output logic [ 6:0] HEX2,
    output logic [ 6:0] HEX3,
    output logic [ 6:0] HEX4,
    output logic [ 6:0] HEX5,
    inout  wire  [35:0] GPIO
);

    // -------------------------------------------------------------------------
    // 1. Clock Divider
    // -------------------------------------------------------------------------
    logic [63:0] div_cnt;
    logic        mcu_clk;

    counter_64bit u_clk_div (
        .i_clk   (CLOCK_50),
        .i_rstn  (1'b1),
        .i_clr   (1'b0),
        .i_en    (1'b1),
        .o_count (div_cnt)
    );

    generate
        if (DIV_LOG2 == 0) begin : g_no_div
            assign mcu_clk = CLOCK_50;
        end else begin : g_div
            assign mcu_clk = div_cnt[DIV_LOG2-1];
        end
    endgenerate

    // -------------------------------------------------------------------------
    // 2. KEY Synchronizer (2-FF, active-low)
    // -------------------------------------------------------------------------
    logic [3:0] key_s1 = 4'hF;
    logic [3:0] key_s2 = 4'hF;

    always_ff @(posedge mcu_clk) begin
        key_s1 <= KEY;
        key_s2 <= key_s1;
    end

    // -------------------------------------------------------------------------
    // 3. Reset Generator (Power-on Reset + Manual KEY0 & KEY3 Reset)
    //    Registers initialize to 0 on Intel FPGAs, holding rst_n low for
    //    16 MCU cycles after configuration.
    // -------------------------------------------------------------------------
    logic        rst_req;
    logic [15:0] por_sr = 16'h0000;
    logic        rst_n;

    assign rst_req = ~key_s2[0] & ~key_s2[3];

    always_ff @(posedge mcu_clk) begin
        if (rst_req)
            por_sr <= 16'h0000;
        else
            por_sr <= {por_sr[14:0], 1'b1};
    end

    assign rst_n = por_sr[15];

    // -------------------------------------------------------------------------
    // 4. KEY Debouncer (8 consistent samples; ~10.5 ms @ 25 MHz, TICK_BIT=14)
    // -------------------------------------------------------------------------
    logic [63:0] tick_cnt;
    logic        tick_bit_d = 1'b0;
    logic        tick;

    counter_64bit u_tick_cnt (
        .i_clk   (mcu_clk),
        .i_rstn  (1'b1),
        .i_clr   (1'b0),
        .i_en    (1'b1),
        .o_count (tick_cnt)
    );

    always_ff @(posedge mcu_clk) begin
        tick_bit_d <= tick_cnt[TICK_BIT];
    end

    assign tick = tick_cnt[TICK_BIT] & ~tick_bit_d;

    logic [3:0] h0 = 4'hF, h1 = 4'hF, h2 = 4'hF, h3 = 4'hF;
    logic [3:0] h4 = 4'hF, h5 = 4'hF, h6 = 4'hF, h7 = 4'hF;
    logic [3:0] all_high, all_low;
    logic [3:0] key_db = 4'hF;   // Debounced active-low keys (1 = released)

    always_ff @(posedge mcu_clk) begin
        if (tick) begin
            h0 <= key_s2;
            h1 <= h0;
            h2 <= h1;
            h3 <= h2;
            h4 <= h3;
            h5 <= h4;
            h6 <= h5;
            h7 <= h6;
        end
    end

    assign all_high = h0 & h1 & h2 & h3 & h4 & h5 & h6 & h7;
    assign all_low  = ~(h0 | h1 | h2 | h3 | h4 | h5 | h6 | h7);

    always_ff @(posedge mcu_clk) begin
        key_db <= all_high | (key_db & ~all_low);
    end

    // -------------------------------------------------------------------------
    // 5. GPIO Tri-State Buffers (32 pins mapped, GPIO[35:32] left Hi-Z)
    // -------------------------------------------------------------------------
    logic [31:0] gpio_in, gpio_out, gpio_dir;

    genvar i;
    generate
        for (i = 0; i < 32; i++) begin : g_gpio
            assign GPIO[i]    = gpio_dir[i] ? gpio_out[i] : 1'bz;
            assign gpio_in[i] = GPIO[i];
        end
    endgenerate

    assign GPIO[35:32] = 4'bzzzz;

    // -------------------------------------------------------------------------
    // 6. RV32I Pipelined MCU Core
    // -------------------------------------------------------------------------
    logic [31:0] ledr_full;

    assign LEDR = ledr_full[9:0];

    rv32i_pipeline u_mcu (
        .i_clk         (mcu_clk),
        .i_rstn        (rst_n),
        .i_sw          ({8'b0, SW}),
        .i_key         (key_db),
        .o_ledr        (ledr_full),
        .o_ledg        (),
        .o_ledb        (),
        .o_hex0        (HEX0),
        .o_hex1        (HEX1),
        .o_hex2        (HEX2),
        .o_hex3        (HEX3),
        .o_hex4        (HEX4),
        .o_hex5        (HEX5),
        .o_hex6        (),
        .o_hex7        (),
        .i_gpio_in     (gpio_in),
        .o_gpio_out    (gpio_out),
        .o_gpio_dir    (gpio_dir),
        .o_event_valid (),
        .o_event_data  (),
        .o_print_valid (),
        .o_print_char  (),
        .o_halt        (),
        .o_db_valid    (),
        .o_db_branch   (),
        .o_db_mispred  ()
    );

endmodule