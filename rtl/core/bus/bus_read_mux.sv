module bus_read_mux (
    // 1-bit select signals from address decoder
    input  logic        i_sel_dmem,
    input  logic        i_sel_led,
    input  logic        i_sel_hex,
    input  logic        i_sel_sw,
    input  logic        i_sel_key,
    input  logic        i_sel_timer,
    input  logic        i_sel_gpio,
    input  logic        i_sel_tb,

    // 32-bit read data from peripherals and memory
    input  logic [31:0] i_rdata_dmem,
    input  logic [31:0] i_rdata_led,
    input  logic [31:0] i_rdata_hex,
    input  logic [31:0] i_rdata_sw,
    input  logic [31:0] i_rdata_key,
    input  logic [31:0] i_rdata_timer,
    input  logic [31:0] i_rdata_gpio,
    input  logic [31:0] i_rdata_tb,

    // Output multiplexed read data to CPU
    output logic [31:0] o_cpu_rdata
);

    // One-hot multiplexer for read data routing
    always_comb begin
        unique case (1'b1)
            i_sel_dmem:  o_cpu_rdata = i_rdata_dmem;
            i_sel_led:   o_cpu_rdata = i_rdata_led;
            i_sel_hex:   o_cpu_rdata = i_rdata_hex;
            i_sel_sw:    o_cpu_rdata = i_rdata_sw;
            i_sel_key:   o_cpu_rdata = i_rdata_key;
            i_sel_timer: o_cpu_rdata = i_rdata_timer;
            i_sel_gpio:  o_cpu_rdata = i_rdata_gpio;
            i_sel_tb:    o_cpu_rdata = i_rdata_tb;
            default:     o_cpu_rdata = 32'd0;
        endcase
    end

endmodule
