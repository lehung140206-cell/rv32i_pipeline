module controller_unit (
    input  logic        i_clk,
    input  logic        i_rstn,
    input  logic [31:0] i_instr,

    output logic [2:0]  o_imm_sel,
    output logic [1:0]  o_opa_sel,
    output logic        o_opb_sel,
    output logic [3:0]  o_alu_op,
    output logic        o_br_un,
    output logic [3:0]  o_bru_op,   
    output logic        o_rd_wren,
    output logic        o_mem_wren,
    output logic        o_mem_rden,
    output logic [3:0]  o_mem_bmsk,
    output logic [1:0]  o_wb_sel,
    output logic        o_rs1_used,
    output logic        o_rs2_used,
    output logic        o_db_valid
);

    // RV32I base opcodes
    localparam logic [6:0] OPC_LUI    = 7'b0110111;
    localparam logic [6:0] OPC_AUIPC  = 7'b0010111;
    localparam logic [6:0] OPC_JAL    = 7'b1101111;
    localparam logic [6:0] OPC_JALR   = 7'b1100111;
    localparam logic [6:0] OPC_BRANCH = 7'b1100011;
    localparam logic [6:0] OPC_LOAD   = 7'b0000011;
    localparam logic [6:0] OPC_STORE  = 7'b0100011;
    localparam logic [6:0] OPC_OP_IMM = 7'b0010011;
    localparam logic [6:0] OPC_OP     = 7'b0110011;

    // Immediate format select
    localparam logic [2:0] IMM_U = 3'b000;
    localparam logic [2:0] IMM_J = 3'b001;
    localparam logic [2:0] IMM_I = 3'b010;
    localparam logic [2:0] IMM_B = 3'b011;
    localparam logic [2:0] IMM_S = 3'b100;

    // ALU operand mux selects
    localparam logic [1:0] OPA_RS1  = 2'b00;
    localparam logic [1:0] OPA_PC   = 2'b01;
    localparam logic [1:0] OPA_ZERO = 2'b10;

    localparam logic       OPB_RS2  = 1'b0;
    localparam logic       OPB_IMM  = 1'b1;

    // Write-back mux select
    localparam logic [1:0] WB_ALU  = 2'b00;
    localparam logic [1:0] WB_LOAD = 2'b01;
    localparam logic [1:0] WB_PC4  = 2'b10;

    // ALU operations
    localparam logic [3:0] OP_ADD  = 4'b0000;
    localparam logic [3:0] OP_SUB  = 4'b0001;
    localparam logic [3:0] OP_SLT  = 4'b0010;
    localparam logic [3:0] OP_SLTU = 4'b0011;
    localparam logic [3:0] OP_XOR  = 4'b0100;
    localparam logic [3:0] OP_OR   = 4'b0101;
    localparam logic [3:0] OP_AND  = 4'b0110;
    localparam logic [3:0] OP_SLL  = 4'b0111;
    localparam logic [3:0] OP_SRL  = 4'b1000;
    localparam logic [3:0] OP_SRA  = 4'b1001;

    // Branch unit operations
    localparam logic [3:0] BRU_NONE = 4'b0000;
    localparam logic [3:0] BRU_BEQ  = 4'b0001;
    localparam logic [3:0] BRU_BNE  = 4'b0010;
    localparam logic [3:0] BRU_BLT  = 4'b0011;
    localparam logic [3:0] BRU_BGE  = 4'b0100;
    localparam logic [3:0] BRU_BLTU = 4'b0101;
    localparam logic [3:0] BRU_BGEU = 4'b0110;
    localparam logic [3:0] BRU_JAL  = 4'b0111;
    localparam logic [3:0] BRU_JALR = 4'b1000;

    // Instruction fields
    logic [6:0] opcode;
    logic [2:0] funct3;
    logic [6:0] funct7;
    logic       instr_valid;

    assign opcode = i_instr[6:0];
    assign funct3 = i_instr[14:12];
    assign funct7 = i_instr[31:25];

    // Combinational instruction decoder
    always_comb begin
        // Default values to avoid latch inference
        o_imm_sel   = IMM_U;
        o_opa_sel   = OPA_RS1;
        o_opb_sel   = OPB_RS2;
        o_alu_op    = OP_ADD;
        o_br_un     = 1'b0;
        o_bru_op    = BRU_NONE;
        o_rd_wren   = 1'b0;
        o_mem_wren  = 1'b0;
        o_mem_rden  = 1'b0;
        o_mem_bmsk  = 4'b1111;
        o_wb_sel    = WB_ALU;
        o_rs1_used  = 1'b0;
        o_rs2_used  = 1'b0;
        instr_valid = 1'b1;

        case (opcode)
            // LUI: rd = imm_u
            OPC_LUI: begin
                o_opa_sel = OPA_ZERO;
                o_opb_sel = OPB_IMM;
                o_rd_wren = 1'b1;
            end

            // AUIPC: rd = pc + imm_u
            OPC_AUIPC: begin
                o_opa_sel = OPA_PC;
                o_opb_sel = OPB_IMM;
                o_rd_wren = 1'b1;
            end

            // JAL: pc = pc + imm_j, rd = pc + 4
            OPC_JAL: begin
                o_imm_sel = IMM_J;
                o_opa_sel = OPA_PC;
                o_opb_sel = OPB_IMM;
                o_bru_op  = BRU_JAL;
                o_rd_wren = 1'b1;
                o_wb_sel  = WB_PC4;
            end

            // JALR: pc = (rs1 + imm_i) & ~1, rd = pc + 4
            OPC_JALR: begin
                o_imm_sel  = IMM_I;
                o_opb_sel  = OPB_IMM;
                o_bru_op   = BRU_JALR;
                o_rd_wren  = 1'b1;
                o_wb_sel   = WB_PC4;
                o_rs1_used = 1'b1;

                if (funct3 != 3'b000) begin
                    instr_valid = 1'b0;
                end
            end

            // I-type ALU operations
            OPC_OP_IMM: begin
                o_imm_sel  = IMM_I;
                o_opb_sel  = OPB_IMM;
                o_rd_wren  = 1'b1;
                o_rs1_used = 1'b1;

                case (funct3)
                    3'b000: o_alu_op = OP_ADD;
                    3'b010: o_alu_op = OP_SLT;
                    3'b011: o_alu_op = OP_SLTU;
                    3'b100: o_alu_op = OP_XOR;
                    3'b110: o_alu_op = OP_OR;
                    3'b111: o_alu_op = OP_AND;

                    3'b001: begin
                        o_alu_op = OP_SLL;
                        if (funct7 != 7'b0000000) begin
                            instr_valid = 1'b0;
                        end
                    end

                    3'b101: begin
                        o_alu_op = funct7[5] ? OP_SRA : OP_SRL;
                        if ((funct7 != 7'b0000000) && (funct7 != 7'b0100000)) begin
                            instr_valid = 1'b0;
                        end
                    end

                    default: instr_valid = 1'b0;
                endcase
            end

            // Load: LB, LH, LW, LBU, LHU
            OPC_LOAD: begin
                o_imm_sel  = IMM_I;
                o_opb_sel  = OPB_IMM;
                o_rd_wren  = 1'b1;
                o_mem_rden = 1'b1;
                o_wb_sel   = WB_LOAD;
                o_rs1_used = 1'b1;

                case (funct3)
                    3'b000, 3'b001, 3'b010,
                    3'b100, 3'b101: instr_valid = 1'b1;
                    default:        instr_valid = 1'b0;
                endcase
            end

            // B-type branches
            OPC_BRANCH: begin
                o_imm_sel  = IMM_B;
                o_opa_sel  = OPA_PC;
                o_opb_sel  = OPB_IMM;
                o_rs1_used = 1'b1;
                o_rs2_used = 1'b1;

                case (funct3)
                    3'b000: o_bru_op = BRU_BEQ;
                    3'b001: o_bru_op = BRU_BNE;
                    3'b100: o_bru_op = BRU_BLT;
                    3'b101: o_bru_op = BRU_BGE;
                    3'b110: begin
                        o_bru_op = BRU_BLTU;
                        o_br_un  = 1'b1;
                    end
                    3'b111: begin
                        o_bru_op = BRU_BGEU;
                        o_br_un  = 1'b1;
                    end
                    default: instr_valid = 1'b0;
                endcase
            end

            // Store: SB, SH, SW
            OPC_STORE: begin
                o_imm_sel  = IMM_S;
                o_opb_sel  = OPB_IMM;
                o_mem_wren = 1'b1;
                o_rs1_used = 1'b1;
                o_rs2_used = 1'b1;

                case (funct3)
                    3'b000:  o_mem_bmsk = 4'b0001; // SB
                    3'b001:  o_mem_bmsk = 4'b0011; // SH
                    3'b010:  o_mem_bmsk = 4'b1111; // SW
                    default: instr_valid = 1'b0;
                endcase
            end

            // R-type register-register ALU operations
            OPC_OP: begin
                o_rd_wren  = 1'b1;
                o_rs1_used = 1'b1;
                o_rs2_used = 1'b1;

                case (funct3)
                    3'b000:  o_alu_op = funct7[5] ? OP_SUB : OP_ADD;
                    3'b001:  o_alu_op = OP_SLL;
                    3'b010:  o_alu_op = OP_SLT;
                    3'b011:  o_alu_op = OP_SLTU;
                    3'b100:  o_alu_op = OP_XOR;
                    3'b101:  o_alu_op = funct7[5] ? OP_SRA : OP_SRL;
                    3'b110:  o_alu_op = OP_OR;
                    3'b111:  o_alu_op = OP_AND;
                    default: instr_valid = 1'b0;
                endcase

                // Only ADD/SUB and SRL/SRA allow funct7 = 7'b0100000
                if ((funct3 == 3'b000) || (funct3 == 3'b101)) begin
                    if ((funct7 != 7'b0000000) && (funct7 != 7'b0100000)) begin
                        instr_valid = 1'b0;
                    end
                end else if (funct7 != 7'b0000000) begin
                    instr_valid = 1'b0;
                end
            end

            default: instr_valid = 1'b0;
        endcase

        // Gate state-changing control signals on invalid instruction or reset
        if (!instr_valid || !i_rstn) begin
            o_rd_wren  = 1'b0;
            o_mem_wren = 1'b0;
            o_mem_rden = 1'b0;
            o_mem_bmsk = 4'b0000;
            o_bru_op   = BRU_NONE;
            o_rs1_used = 1'b0;
            o_rs2_used = 1'b0;
        end
    end

    assign o_db_valid = i_rstn && instr_valid;

endmodule