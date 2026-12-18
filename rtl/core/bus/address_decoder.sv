module address_decoder (
    input  logic [31:0] i_addr,      // 32-bit address from CPU
    output logic        o_sel_dmem,  // 0x8400_0000 - 0x8400_3FFF
    output logic        o_sel_led,   // 0x4000_0000 - 0x4000_0FFF
    output logic        o_sel_hex,   // 0x4000_1000 - 0x4000_1FFF
    output logic        o_sel_sw,    // 0x4000_2000 - 0x4000_2FFF
    output logic        o_sel_key,   // 0x4000_3000 - 0x4000_3FFF
    output logic        o_sel_timer, // 0x4000_4000 - 0x4000_4FFF
    output logic        o_sel_gpio,  // 0x4000_5000 - 0x4000_5FFF
    output logic        o_sel_tb     // 0x4000_F000 - 0x4000_FFFF
);

    always_comb begin
        // Default assignments to prevent latches
        o_sel_dmem  = 1'b0;
        o_sel_led   = 1'b0;
        o_sel_hex   = 1'b0;
        o_sel_sw    = 1'b0;
        o_sel_key   = 1'b0;
        o_sel_timer = 1'b0;
        o_sel_gpio  = 1'b0;
        o_sel_tb    = 1'b0;

        if (i_addr[31:16] == 16'h8400) begin
            // DMEM (0x8400_0000 - 0x8400_3FFF)
            if (i_addr[15:14] == 2'b00) begin
                o_sel_dmem = 1'b1;
            end
        end else if (i_addr[31:16] == 16'h4000) begin
            // I/O Peripherals (0x4000_xxxx)
            case (i_addr[15:12])
                4'h0: o_sel_led   = 1'b1; // 0x4000_0xxx
                4'h1: o_sel_hex   = 1'b1; // 0x4000_1xxx
                4'h2: o_sel_sw    = 1'b1; // 0x4000_2xxx
                4'h3: o_sel_key   = 1'b1; // 0x4000_3xxx
                4'h4: o_sel_timer = 1'b1; // 0x4000_4xxx
                4'h5: o_sel_gpio  = 1'b1; // 0x4000_5xxx
                4'hF: o_sel_tb    = 1'b1; // 0x4000_Fxxx
                default: ;
            endcase
        end
    end

endmodule
