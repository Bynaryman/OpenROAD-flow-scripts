module shifters #(
    parameter N    = 16,        // datapath width
    parameter sL0  = 0,         // left shift 0
    parameter sL1  = 3,         // left shift 1
    parameter sR0  = 0,         // right shift set: 4 members
    parameter sR1  = 1,
    parameter sR2  = 2,
    parameter sR3  = 4
) (
    input  wire [N-1:0] X,
    input  wire         i1,         // selects left shift
    input  wire [1:0]   i23,        // selects right shift
    input  wire         i0,         // selects + or -
    output wire [N-1:0] T
);
    // Left block: {sL0, sL1}
    wire [N-1:0] L0 = X << sL0;
    wire [N-1:0] L1 = X << sL1;
    wire [N-1:0] L  = i1 ? L1 : L0;

    // Right block: {sR0, sR1, sR2, sR3}
    wire [N-1:0] R0 = X << sR0;
    wire [N-1:0] R1 = X << sR1;
    wire [N-1:0] R2 = X << sR2;
    wire [N-1:0] R3 = X << sR3;

    wire [N-1:0] R;
    assign R = (i23 == 2'b00) ? R0 :
               (i23 == 2'b01) ? R1 :
               (i23 == 2'b10) ? R2 :
                                R3;

    // Final ± block
    wire [N:0] sum_pos = L + R;
    wire [N:0] sum_neg = R - L;

    assign T = i0 ? sum_neg[N-1:0] : sum_pos[N-1:0];
endmodule

