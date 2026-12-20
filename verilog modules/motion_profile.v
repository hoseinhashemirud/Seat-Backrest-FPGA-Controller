module motion_profile #(
    parameter integer PROFILE_TICKS = 100,
    parameter integer HALF_TICKS = 50,
    parameter integer PEAK_SPEED_RPM_Q8 = 768,
    parameter integer FULL_SCALE_DISTANCE_MDEG = 45000
)(
    input wire clk,
    input wire rst,

    input wire position_tick,
    input wire start,
    input wire stop,

    input wire signed [31:0] start_position_mdeg,
    input wire signed [31:0] target_position_mdeg,

    output reg signed [31:0] reference_position_mdeg,
    output reg signed [31:0] reference_speed_rpm_q8,

    output reg active,
    output reg done
);

    reg [31:0] step;

    reg signed [31:0] start_position;
    reg signed [31:0] target_position;

    reg [63:0] distance_mdeg;
    reg direction_negative;

    // Calculate the next profile step.
    wire [31:0] next_step = step + 1'b1;

    wire [31:0] remaining_steps =
        PROFILE_TICKS - next_step;

    // Triangular position profile.
    //
    // Acceleration:
    // position fraction = step^2 / 5000
    //
    // Deceleration:
    // position fraction = 1 - remaining^2 / 5000

    wire [63:0] position_offset_accel =
        (distance_mdeg * next_step * next_step) /
        (PROFILE_TICKS * PROFILE_TICKS / 2);

    wire [63:0] position_offset_decel =
        distance_mdeg -
        (distance_mdeg * remaining_steps * remaining_steps) /
        (PROFILE_TICKS * PROFILE_TICKS / 2);

    wire [63:0] position_offset =
        (next_step <= HALF_TICKS) ?
        position_offset_accel :
        position_offset_decel;

    // Triangular speed profile.
    wire [63:0] speed_magnitude =
	    (next_step <= HALF_TICKS) ?
	    ((PEAK_SPEED_RPM_Q8 * distance_mdeg * next_step) /
	     (FULL_SCALE_DISTANCE_MDEG * HALF_TICKS)) :

	    ((PEAK_SPEED_RPM_Q8 * distance_mdeg * remaining_steps) /
	     (FULL_SCALE_DISTANCE_MDEG * HALF_TICKS));

    always @(posedge clk) begin

        if (rst) begin

            step <= 0;

            start_position <= 0;
            target_position <= 0;

            distance_mdeg <= 0;
            direction_negative <= 0;

            reference_position_mdeg <= 0;
            reference_speed_rpm_q8 <= 0;

            active <= 0;
            done <= 0;

        end

        else begin

            done <= 0;

            // STOP has priority over profile execution.
            if (stop) begin

                active <= 0;
                step <= 0;
                reference_speed_rpm_q8 <= 0;

            end

            // Start a new movement.
            else if (start && !active) begin

                start_position <= start_position_mdeg;
                target_position <= target_position_mdeg;

                reference_position_mdeg <=
                    start_position_mdeg;

                reference_speed_rpm_q8 <= 0;

                if (target_position_mdeg >= start_position_mdeg) begin

                    distance_mdeg <=
                        target_position_mdeg -
                        start_position_mdeg;

                    direction_negative <= 0;

                end

                else begin

                    distance_mdeg <=
                        start_position_mdeg -
                        target_position_mdeg;

                    direction_negative <= 1;

                end

                step <= 0;
                active <= 1;

            end

            // Update trajectory every position tick.
            else if (active && position_tick) begin

                if (next_step >= PROFILE_TICKS) begin

                    reference_position_mdeg <= target_position;
                    reference_speed_rpm_q8 <= 0;

                    step <= PROFILE_TICKS;
                    active <= 0;
                    done <= 1;

                end

                else begin

                    if (direction_negative) begin

                        reference_position_mdeg <=
                            start_position -
                            position_offset;

                        reference_speed_rpm_q8 <=
                            -$signed(speed_magnitude);

                    end

                    else begin

                        reference_position_mdeg <=
                            start_position +
                            position_offset;

                        reference_speed_rpm_q8 <=
                            $signed(speed_magnitude);

                    end

                    step <= next_step;

                end

            end

        end

    end

endmodule
