module position_controller #(
    parameter integer KP_RPM_PER_DEG_Q8 = 256,
    parameter integer MAX_SPEED_RPM     = 100,
    parameter integer POSITION_TOL_MDEG = 500
)(
    input  wire clk,
    input  wire rst,
    input  wire enable,
    input  wire control_tick,

    input  wire signed [31:0] target_position_mdeg,
    input  wire signed [31:0] actual_position_mdeg,

    input  wire limit_min,
    input  wire limit_max,

    output reg signed [15:0] speed_ref_rpm,
    output reg in_position
);

    // Extend operands before subtraction to prevent 32-bit overflow.
    wire signed [63:0] target_ext =
        {{32{target_position_mdeg[31]}}, target_position_mdeg};

    wire signed [63:0] actual_ext =
        {{32{actual_position_mdeg[31]}}, actual_position_mdeg};

    wire signed [63:0] position_error =
        target_ext - actual_ext;

    // Absolute position error.
    wire [63:0] abs_error =
        position_error[63] ? -position_error : position_error;

    // P controller:
    // speed_ref = error_mdeg * Kp_Q8 / (1000 * 256)
    // Kp_Q8 = 256 means 1 RPM per degree.
    wire signed [63:0] proportional_speed =
        (position_error * KP_RPM_PER_DEG_Q8) / 256000;

    always @(posedge clk) begin

        if (rst) begin
            speed_ref_rpm <= 16'sd0;
            in_position   <= 1'b0;
        end

        else if (control_tick) begin

            if (!enable) begin
                speed_ref_rpm <= 16'sd0;
                in_position   <= 1'b0;
            end

            else if (abs_error <= POSITION_TOL_MDEG) begin
                speed_ref_rpm <= 16'sd0;
                in_position   <= 1'b1;
            end

            else begin
                in_position <= 1'b0;

                // Saturate the requested speed.
                if (proportional_speed > MAX_SPEED_RPM)
                    speed_ref_rpm <= MAX_SPEED_RPM;

                else if (proportional_speed < -MAX_SPEED_RPM)
                    speed_ref_rpm <= -MAX_SPEED_RPM;

                // Prevent movement farther beyond mechanical limits.
                else if (limit_min && proportional_speed < 0)
                    speed_ref_rpm <= 16'sd0;

                else if (limit_max && proportional_speed > 0)
                    speed_ref_rpm <= 16'sd0;

                else
                    speed_ref_rpm <= proportional_speed[15:0];
            end
        end
    end

endmodule
