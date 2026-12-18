module comparator32_bit #(
    parameter int N = 32
) (
    input  logic [N-1:0] i_a,
    input  logic [N-1:0] i_b,
    input  logic         i_unsigned,
    output logic         o_eq,
    output logic         o_lt,
    output logic         o_gt
);

    logic [N-1:0] a_mod;
    logic [N-1:0] b_mod;
    logic         borrow;
    logic         cout;

    // Bias signed two's complement inputs into unsigned order for comparison
    assign a_mod = {i_a[N-1] ^ (~i_unsigned), i_a[N-2:0]};
    assign b_mod = {i_b[N-1] ^ (~i_unsigned), i_b[N-2:0]};

    // Compute unsigned subtraction (a_mod - b_mod)
    adder32_bit #(
        .N (N)
    ) u_sub (
        .i_a        (a_mod),
        .i_b        (b_mod),
        .i_sub      (1'b1),
        .i_unsigned (1'b1),
        .o_sum      (),
        .o_cout     (borrow)
    );

    assign cout = ~borrow;

    // Derive comparison flags
    assign o_eq = &(~(a_mod ^ b_mod));
    assign o_gt = cout & ~o_eq;
    assign o_lt = ~cout;

endmodule