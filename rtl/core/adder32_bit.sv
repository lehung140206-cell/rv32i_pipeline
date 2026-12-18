module full_adder (
    input  logic a,
    input  logic b,
    input  logic cin,
    output logic sum,
    output logic cout
);

    assign sum  = a ^ b ^ cin;
    assign cout = (a & b) | (cin & (a ^ b));

endmodule


module adder32_bit #(
    parameter int N = 32
)(
    input  logic [N-1:0] i_a,
    input  logic [N-1:0] i_b,
    input  logic         i_sub,
    input  logic         i_unsigned,
    output logic [N-1:0] o_sum,
    output logic         o_cout
);

    logic [N-1:0] b_out;
    logic [N:0]   c;
    logic         oc;
    logic         ov;

    assign b_out = i_b ^ {N{i_sub}};
    assign c[0]  = i_sub;

    full_adder fa [N-1:0] (
        .a   (i_a),
        .b   (b_out),
        .cin (c[N-1:0]),
        .sum (o_sum),
        .cout(c[N:1])
    );

    assign ov = c[N-1] ^ c[N];          
    assign oc = c[N] ^ i_sub;

    assign o_cout = i_unsigned ? oc : ov;

endmodule
