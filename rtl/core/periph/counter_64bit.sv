module counter_64bit (
    input  logic        i_clk,
    input  logic        i_rstn,
    input  logic        i_clr,
    input  logic        i_en,
    output logic [63:0] o_count
);

    // 6-stage Kogge-Stone parallel prefix carry signals
    logic [63:0] p0, p1, p2, p3, p4, p5;
    logic [63:0] carry;
    logic [63:0] next_count;

    // Increment by 1 without '+' operator
    assign p0         = o_count;
    assign p1         = p0 & {p0[62:0], 1'b1};
    assign p2         = p1 & {p1[61:0], 2'b11};
    assign p3         = p2 & {p2[59:0], 4'hF};
    assign p4         = p3 & {p3[55:0], 8'hFF};
    assign p5         = p4 & {p4[47:0], 16'hFFFF};
    assign carry      = p5 & {p5[31:0], 32'hFFFF_FFFF};
    assign next_count = o_count ^ {carry[62:0], 1'b1};

    // Counter state register
    always_ff @(posedge i_clk or negedge i_rstn) begin
        if (!i_rstn || i_clr) begin
            o_count <= 64'd0;
        end else if (i_en) begin
            o_count <= next_count;
        end
    end

endmodule