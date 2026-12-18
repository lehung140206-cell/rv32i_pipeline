module load_unit #(
    parameter int         N   = 32,
    parameter logic [2:0] LB  = 3'b000, // Load byte (sign-extended)
    parameter logic [2:0] LH  = 3'b001, // Load halfword (sign-extended)
    parameter logic [2:0] LW  = 3'b010, // Load word
    parameter logic [2:0] LBU = 3'b100, // Load byte (zero-extended)
    parameter logic [2:0] LHU = 3'b101  // Load halfword (zero-extended)
) (
    input  logic [2:0]   i_lsu_option,
    input  logic [1:0]   i_address_lsb,
    input  logic [N-1:0] i_dmem_rdata,
    output logic [N-1:0] o_ld_data
);

    logic [7:0]  byte_sel;
    logic [15:0] half_sel;

    // Select target byte lane based on address[1:0]
    always_comb begin
        case (i_address_lsb)
            2'b00:   byte_sel = i_dmem_rdata[7:0];
            2'b01:   byte_sel = i_dmem_rdata[15:8];
            2'b10:   byte_sel = i_dmem_rdata[23:16];
            2'b11:   byte_sel = i_dmem_rdata[31:24];
            default: byte_sel = 8'b0;
        endcase
    end

    // Select target halfword lane based on address[1]
    assign half_sel = i_address_lsb[1] ? i_dmem_rdata[31:16] : i_dmem_rdata[15:0];

    // Sign- or zero-extend loaded data according to funct3
    always_comb begin
        case (i_lsu_option)
            LB:      o_ld_data = {{24{byte_sel[7]}}, byte_sel};
            LH:      o_ld_data = {{16{half_sel[15]}}, half_sel};
            LW:      o_ld_data = i_dmem_rdata;
            LBU:     o_ld_data = {24'b0, byte_sel};
            LHU:     o_ld_data = {16'b0, half_sel};
            default: o_ld_data = {N{1'b0}};
        endcase
    end

endmodule