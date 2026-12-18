module store_unit #(
    parameter int         N  = 32,
    parameter int         M  = 4,
    parameter logic [2:0] SB = 3'b000, // Store byte (8-bit)
    parameter logic [2:0] SH = 3'b001, // Store halfword (16-bit)
    parameter logic [2:0] SW = 3'b010  // Store word (32-bit)
) (
    input  logic [2:0]   i_lsu_option,
    input  logic [1:0]   i_address_lsb,
    input  logic [N-1:0] i_rs2_data,
    input  logic         i_mem_wren,
    output logic [N-1:0] o_dmem_wdata,
    output logic [M-1:0] o_dmem_bmsk,
    output logic         o_dmem_wren
);

    assign o_dmem_wren = i_mem_wren;

    // Align store data and generate byte-enable mask based on funct3 and addr[1:0]
    always_comb begin
        o_dmem_bmsk  = {M{1'b0}};
        o_dmem_wdata = {N{1'b0}};

        if (i_mem_wren) begin
            case (i_lsu_option)
                SB: begin
                    case (i_address_lsb)
                        2'b00: begin
                            o_dmem_bmsk  = 4'b0001;
                            o_dmem_wdata = {24'b0, i_rs2_data[7:0]};
                        end
                        2'b01: begin
                            o_dmem_bmsk  = 4'b0010;
                            o_dmem_wdata = {16'b0, i_rs2_data[7:0], 8'b0};
                        end
                        2'b10: begin
                            o_dmem_bmsk  = 4'b0100;
                            o_dmem_wdata = {8'b0, i_rs2_data[7:0], 16'b0};
                        end
                        2'b11: begin
                            o_dmem_bmsk  = 4'b1000;
                            o_dmem_wdata = {i_rs2_data[7:0], 24'b0};
                        end
                        default: ;
                    endcase
                end

                SH: begin
                    if (i_address_lsb[0] == 1'b0) begin
                        if (i_address_lsb[1]) begin
                            o_dmem_bmsk  = 4'b1100;
                            o_dmem_wdata = {i_rs2_data[15:0], 16'b0};
                        end else begin
                            o_dmem_bmsk  = 4'b0011;
                            o_dmem_wdata = {16'b0, i_rs2_data[15:0]};
                        end
                    end
                end

                SW: begin
                    if (i_address_lsb == 2'b00) begin
                        o_dmem_bmsk  = 4'b1111;
                        o_dmem_wdata = i_rs2_data;
                    end
                end

                default: ;
            endcase
        end
    end

endmodule