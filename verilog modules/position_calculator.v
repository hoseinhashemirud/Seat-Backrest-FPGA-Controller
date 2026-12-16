module position_calculator #(
    // PROVISIONAL: replace after confirming encoder CPR.
    parameter integer COUNTS_PER_OUTPUT_REV = 2400,
    parameter integer MAX_ANGLE_MDEG = 45000
)(
    input  wire clk,
    input  wire rst,

    input  wire signed [31:0] encoder_count,
    input  wire position_update,
    input  wire zero_position,

    output reg signed [31:0] position_mdeg,
    output reg position_valid,

    output wire limit_min,
    output wire limit_max
);

    reg signed [31:0] zero_count;

    // Sign-extend before subtraction.
    wire signed [63:0] encoder_count_ext =
        {{32{encoder_count[31]}}, encoder_count};

    wire signed [63:0] zero_count_ext =
        {{32{zero_count[31]}}, zero_count};

    wire signed [63:0] delta_counts =
        encoder_count_ext - zero_count_ext;

    // Convert output-shaft counts to millidegrees.
    wire signed [63:0] calculated_position =
        (delta_counts * 64'sd360000) /
        COUNTS_PER_OUTPUT_REV;

    always @(posedge clk) begin
        if (rst) begin
            zero_count     <= 32'sd0;
            position_mdeg  <= 32'sd0;
            position_valid <= 1'b0;
        end
        else if (zero_position) begin
            zero_count     <= encoder_count;
            position_mdeg  <= 32'sd0;
            position_valid <= 1'b1;
        end
        else if (position_update && position_valid) begin
            // Saturate instead of allowing 64-to-32-bit overflow.
            if (calculated_position > 64'sd2147483647)
                position_mdeg <= 32'sh7fffffff;
            else if (calculated_position < -64'sd2147483648)
                position_mdeg <= 32'sh80000000;
            else
                position_mdeg <= calculated_position[31:0];
        end
    end

    // Travel-limit indicators.
    assign limit_min = (position_mdeg <= 0);
    assign limit_max = (position_mdeg >= MAX_ANGLE_MDEG);

endmodule
