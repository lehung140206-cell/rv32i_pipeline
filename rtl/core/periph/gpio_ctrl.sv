module gpio_ctrl (
    input  logic        i_clk,
    input  logic        i_rstn,

    // Simple bus interface
    input  logic [11:0] i_addr,
    input  logic [31:0] i_wdata,
    input  logic [3:0]  i_bmsk,
    input  logic        i_wren,
    output logic [31:0] o_rdata,

    // GPIO interface to external tri-state buffers
    input  logic [31:0] i_gpio_in,
    output logic [31:0] o_gpio_out,
    output logic [31:0] o_gpio_dir
);

    // Register offsets (word-aligned)
    localparam logic [11:0] ADDR_GPIO_OUT = 12'h000;
    localparam logic [11:0] ADDR_GPIO_DIR = 12'h004;
    localparam logic [11:0] ADDR_GPIO_IN  = 12'h008;

    logic [11:0] word_addr;
    logic [31:0] reg_gpio_out;
    logic [31:0] reg_gpio_dir;

    // 2-FF synchronizer for asynchronous GPIO inputs
    logic [31:0] gpio_in_sync1;
    logic [31:0] gpio_in_sync2;

    assign word_addr = {i_addr[11:2], 2'b00};

    // Synchronize inputs and handle register writes
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn) begin
            reg_gpio_out  <= 32'd0;
            reg_gpio_dir  <= 32'd0; // Default all pins to input
            gpio_in_sync1 <= 32'd0;
            gpio_in_sync2 <= 32'd0;
        end else begin
            gpio_in_sync1 <= i_gpio_in;
            gpio_in_sync2 <= gpio_in_sync1;

            if (i_wren) begin
                case (word_addr)
                    ADDR_GPIO_OUT: begin
                        if (i_bmsk[0]) reg_gpio_out[7:0]   <= i_wdata[7:0];
                        if (i_bmsk[1]) reg_gpio_out[15:8]  <= i_wdata[15:8];
                        if (i_bmsk[2]) reg_gpio_out[23:16] <= i_wdata[23:16];
                        if (i_bmsk[3]) reg_gpio_out[31:24] <= i_wdata[31:24];
                    end
                    ADDR_GPIO_DIR: begin
                        if (i_bmsk[0]) reg_gpio_dir[7:0]   <= i_wdata[7:0];
                        if (i_bmsk[1]) reg_gpio_dir[15:8]  <= i_wdata[15:8];
                        if (i_bmsk[2]) reg_gpio_dir[23:16] <= i_wdata[23:16];
                        if (i_bmsk[3]) reg_gpio_dir[31:24] <= i_wdata[31:24];
                    end
                    default: ; // GPIO_IN is read-only
                endcase
            end
        end
    end

    // Combinational register readback
    always_comb begin
        case (word_addr)
            ADDR_GPIO_OUT: o_rdata = reg_gpio_out;
            ADDR_GPIO_DIR: o_rdata = reg_gpio_dir;
            ADDR_GPIO_IN:  o_rdata = gpio_in_sync2;
            default:       o_rdata = 32'd0;
        endcase
    end

    assign o_gpio_out = reg_gpio_out;
    assign o_gpio_dir = reg_gpio_dir;

endmodule