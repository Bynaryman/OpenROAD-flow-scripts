module ADDER_0 (
    input  [7:0]  LEFT_INPUT_ADDER_0,
    input  [7:0]  RIGHT_INPUT_ADDER_0,
    // 1-bit controls can be written as plain inputs; [0:0] is equivalent but noisier.
    input         MUX_INPUT_5,
    input         MUX_INPUT_4,
    input         MUX_INPUT_3,
    input         MUX_INPUT_1,
    // When a signal is assigned in an always block, declare it as output reg.
    output reg [12:0] ADDER_0_OUTPUT
);
    // Left Shift Multiplexer
    // Use reg here because we drive it from an always block (combinational).
    reg [9:0] LEFT_INPUT_ADDER_0_SHIFTED;
    always @* begin
        case (MUX_INPUT_1)
            1'b0: LEFT_INPUT_ADDER_0_SHIFTED = LEFT_INPUT_ADDER_0;
            1'b1: LEFT_INPUT_ADDER_0_SHIFTED = LEFT_INPUT_ADDER_0 << 1;
            default: LEFT_INPUT_ADDER_0_SHIFTED = 10'b0;
        endcase
    end

    // Right Shift Multiplexer
    // Also reg, driven by combinational always block.
    reg [11:0] RIGHT_INPUT_ADDER_0_SHIFTED;
    always @* begin
        case (MUX_INPUT_3)
            1'b0: RIGHT_INPUT_ADDER_0_SHIFTED = RIGHT_INPUT_ADDER_0;
            1'b1: RIGHT_INPUT_ADDER_0_SHIFTED = RIGHT_INPUT_ADDER_0 << 2;
            default: RIGHT_INPUT_ADDER_0_SHIFTED = 12'b0;
        endcase
    end

    // Adder
    // OUTPUT is calculated in an always block, so it must be reg.
    reg [10:0] OUTPUT;
    always @* begin
        case (MUX_INPUT_5)
            1'b0: OUTPUT = LEFT_INPUT_ADDER_0_SHIFTED - RIGHT_INPUT_ADDER_0_SHIFTED;
            1'b1: OUTPUT = LEFT_INPUT_ADDER_0_SHIFTED + RIGHT_INPUT_ADDER_0_SHIFTED;
            default: OUTPUT = 11'b0;
        endcase
    end

    // Output Shift Multiplexer
    always @* begin
        case (MUX_INPUT_4)
            1'b0: ADDER_0_OUTPUT = OUTPUT;
            1'b1: ADDER_0_OUTPUT = OUTPUT << 4;
            default: ADDER_0_OUTPUT = 13'b0;
        endcase
    end
endmodule


module ADDER_1 (
    input  [12:0] LEFT_INPUT_ADDER_1,
    input  [9:0]  RIGHT_INPUT_ADDER_1,
    output [12:0] ADDER_1_OUTPUT
);
    // Left Shift Multiplexer
    wire [12:0] LEFT_INPUT_ADDER_1_SHIFTED;
    assign LEFT_INPUT_ADDER_1_SHIFTED = LEFT_INPUT_ADDER_1;

    // Right Shift Multiplexer
    wire [9:0] RIGHT_INPUT_ADDER_1_SHIFTED;
    assign RIGHT_INPUT_ADDER_1_SHIFTED = RIGHT_INPUT_ADDER_1;

    // Adder  (zero-extend RIGHT side to 13 bits to avoid width trunc/expand warnings)
    wire [12:0] OUTPUT;
    assign OUTPUT = LEFT_INPUT_ADDER_1_SHIFTED - {3'b000, RIGHT_INPUT_ADDER_1_SHIFTED};

    // Output Shift Multiplexer
    assign ADDER_1_OUTPUT = OUTPUT;
endmodule


module RSCM (
    input  [7:0] X,
    // 1-bit control inputs can just be written as plain inputs.
    input        MUX_INPUT_8,
    input        MUX_INPUT_5,
    input        MUX_INPUT_4,
    input        MUX_INPUT_3,
    input        MUX_INPUT_1,
    output [12:0] OUTPUT
);
    // Explicit declarations avoid implicit 1-bit nets and make widths clear.
    wire [7:0]  LEFT_INPUT_ADDER_0;
    wire [7:0]  RIGHT_INPUT_ADDER_0;
    wire [12:0] LEFT_INPUT_ADDER_1;
    // RIGHT_INPUT_ADDER_1 is assigned in an always block, so it must be reg.
    reg  [9:0]  RIGHT_INPUT_ADDER_1;

    wire [12:0] ADDER_0_OUTPUT;
    wire [12:0] ADDER_1_OUTPUT;

    // Adder 0 Input Routing
    // Declare and drive these instead of letting Verilog create implicit 1-bit wires.
    assign LEFT_INPUT_ADDER_0  = X;
    assign RIGHT_INPUT_ADDER_0 = X;

    // Adder 0 Instantiation
    ADDER_0 adder_0_inst (
        .LEFT_INPUT_ADDER_0 (LEFT_INPUT_ADDER_0),
        .RIGHT_INPUT_ADDER_0(RIGHT_INPUT_ADDER_0),
        .MUX_INPUT_5        (MUX_INPUT_5),
        .MUX_INPUT_4        (MUX_INPUT_4),
        .MUX_INPUT_3        (MUX_INPUT_3),
        .MUX_INPUT_1        (MUX_INPUT_1),
        .ADDER_0_OUTPUT     (ADDER_0_OUTPUT)
    );

    // Adder 1 Input Routing
    assign LEFT_INPUT_ADDER_1 = ADDER_0_OUTPUT;

    always @* begin
        case (MUX_INPUT_8)
            1'b0: RIGHT_INPUT_ADDER_1 = X;
            1'b1: RIGHT_INPUT_ADDER_1 = X << 3;
            // No default needed here because MUX_INPUT_8 is 1 bit, but a default
            // branch is a good habit if the control might grow later.
        endcase
    end

    // Adder 1 Instantiation
    ADDER_1 adder_1_inst (
        .LEFT_INPUT_ADDER_1 (LEFT_INPUT_ADDER_1),
        .RIGHT_INPUT_ADDER_1(RIGHT_INPUT_ADDER_1),
        .ADDER_1_OUTPUT     (ADDER_1_OUTPUT)
    );

    // Final Output
    assign OUTPUT = ADDER_1_OUTPUT;
endmodule
