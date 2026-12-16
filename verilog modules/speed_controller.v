module speed_controller #(
    parameter integer KP_Q8 = 5120,
    parameter integer KI_Q8 = 256
)(
    input wire clk,
    input wire reset,
    input wire enable,
    input wire control_tick,

    input wire signed [31:0] speed_reference_rpm_q8,
    input wire signed [31:0] actual_speed_rpm_q8,

    output reg [7:0] pwm_duty,
    output reg motor_dir
);

    localparam signed [63:0] DUTY_MAX_Q8 = 65280;

    reg signed [63:0] integral_q8;

    wire signed [63:0] reference_ext =
        {{32{speed_reference_rpm_q8[31]}},
          speed_reference_rpm_q8};

    wire signed [63:0] actual_ext =
        {{32{actual_speed_rpm_q8[31]}},
          actual_speed_rpm_q8};

    wire [63:0] reference_magnitude =
        reference_ext[63] ? -reference_ext : reference_ext;

    wire [63:0] actual_magnitude =
        actual_ext[63] ? -actual_ext : actual_ext;

    wire signed [63:0] error_q8 =
        $signed(reference_magnitude) -
        $signed(actual_magnitude);

    wire signed [63:0] proportional_q8 =
        (error_q8 * KP_Q8) / 256;

    wire signed [63:0] integral_increment_q8 =
        (error_q8 * KI_Q8) / 256;

    wire signed [63:0] integral_candidate_q8 =
        integral_q8 + integral_increment_q8;

    wire signed [63:0] output_candidate_q8 =
        proportional_q8 + integral_candidate_q8;

    wire direction_mismatch =
        (speed_reference_rpm_q8 != 0) &&
        (actual_speed_rpm_q8 != 0) &&
        (speed_reference_rpm_q8[31] !=
         actual_speed_rpm_q8[31]);

    always @(posedge clk) begin

        if (reset) begin
            pwm_duty <= 0;
            motor_dir <= 0;
            integral_q8 <= 0;
        end

        else if (!enable) begin
            pwm_duty <= 0;
            motor_dir <= 0;
            integral_q8 <= 0;
        end

        else if (control_tick) begin

            if (speed_reference_rpm_q8 == 0) begin
                pwm_duty <= 0;
                integral_q8 <= 0;
            end

            else begin

                motor_dir <= speed_reference_rpm_q8[31];

                if (direction_mismatch) begin
                    pwm_duty <= 0;
                    integral_q8 <= 0;
                end

                else begin

                    // Conditional integration anti-windup.
                    if (output_candidate_q8 <= DUTY_MAX_Q8 &&
                        output_candidate_q8 >= 0)
                        integral_q8 <= integral_candidate_q8;

                    else if (output_candidate_q8 > DUTY_MAX_Q8 &&
                             error_q8 < 0)
                        integral_q8 <= integral_candidate_q8;

                    else if (output_candidate_q8 < 0 &&
                             error_q8 > 0)
                        integral_q8 <= integral_candidate_q8;

                    // PWM saturation.
                    if (output_candidate_q8 > DUTY_MAX_Q8)
                        pwm_duty <= 8'd255;

                    else if (output_candidate_q8 < 0)
                        pwm_duty <= 8'd0;

                    else
                        pwm_duty <= output_candidate_q8[15:8];

                end
            end
        end
    end

endmodule
