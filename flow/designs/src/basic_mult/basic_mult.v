//-----------------------------------------------------------------------------
// Basic multiplier test
//-----------------------------------------------------------------------------
module basic_mult #
(
    parameter width = 32
)
(
    input  wire [width-1:0] a,
    input  wire [width-1:0] b,
    output wire [(2*width)-1:0] c
);

assign c = a * b;

endmodule
