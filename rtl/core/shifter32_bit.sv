module shifter32_bit #(
    parameter int DATA_WIDTH  = 32,
    parameter int SHAMT_WIDTH = $clog2(DATA_WIDTH)
) (
    input  logic [DATA_WIDTH-1:0]  i_data,
    input  logic [SHAMT_WIDTH-1:0] i_shamt,
    input  logic [1:0]             i_mode,
    output logic [DATA_WIDTH-1:0]  o_data
);

    // Shift mode encoding
    localparam logic [1:0] MODE_SRL = 2'b00; // Logical right shift
    localparam logic [1:0] MODE_SLL = 2'b01; // Logical left shift
    localparam logic [1:0] MODE_SRA = 2'b10; // Arithmetic right shift

    logic [DATA_WIDTH-1:0] reversed_input;
    logic [DATA_WIDTH-1:0] shift_in;
    logic                  fill_bit;
    logic [DATA_WIDTH-1:0] stage [0:SHAMT_WIDTH];
    logic [DATA_WIDTH-1:0] shift_out;

    // Reverse input bits for SLL to reuse the right-shifter core
    always_comb begin
        for (int k = 0; k < DATA_WIDTH; k++) begin
            reversed_input[k] = i_data[DATA_WIDTH - 1 - k];
        end
    end

    assign shift_in = (i_mode == MODE_SLL) ? reversed_input : i_data;
    assign fill_bit = (i_mode == MODE_SRA) ? i_data[DATA_WIDTH-1] : 1'b0;
    assign stage[0] = shift_in;

    // Logarithmic barrel shifter stages (1, 2, 4, 8, 16, ...)
    genvar i;
    generate
        for (i = 0; i < SHAMT_WIDTH; i++) begin : gen_shift_stage
            localparam int SHIFT_STEP = (1 << i);

            assign stage[i+1] = i_shamt[i]
                ? {{SHIFT_STEP{fill_bit}}, stage[i][DATA_WIDTH-1:SHIFT_STEP]}
                : stage[i];
        end
    endgenerate

    assign shift_out = stage[SHAMT_WIDTH];

    // Output selection and bit reversal restore for SLL
    always_comb begin
        case (i_mode)
            MODE_SLL: begin
                for (int k = 0; k < DATA_WIDTH; k++) begin
                    o_data[k] = shift_out[DATA_WIDTH - 1 - k];
                end
            end
            MODE_SRL,
            MODE_SRA: o_data = shift_out;
            default:  o_data = '0;
        endcase
    end

endmodule