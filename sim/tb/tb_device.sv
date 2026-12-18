module tb_device (
    input  logic [11:0] i_addr,
    input  logic [31:0] i_wdata,
    input  logic        i_wren,
    output logic        o_event_valid,
    output logic [31:0] o_event_data,
    output logic        o_print_valid,
    output logic [7:0]  o_print_char,
    output logic        o_halt
);

    localparam logic [11:0] ADDR_EVENT = 12'h000;
    localparam logic [11:0] ADDR_PRINT = 12'h004;
    localparam logic [11:0] ADDR_HALT  = 12'h008;

    logic [11:0] word_addr;
    assign word_addr = {i_addr[11:2], 2'b00};

    assign o_event_valid = i_wren && (word_addr == ADDR_EVENT);
    assign o_event_data  = i_wdata;

    assign o_print_valid = i_wren && (word_addr == ADDR_PRINT);
    assign o_print_char  = i_wdata[7:0];

    assign o_halt        = i_wren && (word_addr == ADDR_HALT) && (i_wdata != 32'd0);

endmodule