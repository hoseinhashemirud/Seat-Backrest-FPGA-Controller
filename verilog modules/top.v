module top #(
    parameter integer CLK_FREQ_HZ = 25000000,
    parameter integer UART_BAUD_RATE = 115200,

    // PROVISIONAL: must be verified against encoder and gearbox.
    parameter integer COUNTS_PER_OUTPUT_REV = 2400,

    parameter integer SPEED_MEASUREMENT_HZ = 10,
    parameter integer POSITION_CONTROL_HZ = 20,

    parameter integer PWM_FREQ_HZ = 20000,

    parameter integer IN_TARGET_MDEG = 0,
    parameter integer OUT_TARGET_MDEG = 45000
)(
    input wire clk,
    input wire rst,

    input wire uart_rx,

    input wire encoder_a,
    input wire encoder_b,

    input wire emergency_stop,
    input wire zero_position,

    output wire motor_pwm,
    output wire motor_dir,
    output wire status_led
);

    // =====================================================
    // 1. UART RECEIVER
    // =====================================================

    wire [7:0] rx_data;
    wire rx_valid;

    uart_receiver #(
        .CLK_FREQ(CLK_FREQ_HZ),
        .BAUD_RATE(UART_BAUD_RATE)
    ) uart_unit (
        .clk(clk),
        .rx(uart_rx),
        .data(rx_data),
        .valid(rx_valid)
    );


    // =====================================================
    // 2. COMMAND DECODER
    // =====================================================

    wire cmd_in;
    wire cmd_out;
    wire cmd_stop;
    wire cmd_zero;
    wire cmd_rearm;
    wire cmd_error;
    wire led;

    command_decoder command_unit (
        .clk(clk),
        .rx_data(rx_data),
        .rx_valid(rx_valid),

        .cmd_in(cmd_in),
        .cmd_out(cmd_out),
        .cmd_stop(cmd_stop),
        .cmd_zero(cmd_zero),
        .cmd_rearm(cmd_rearm),
        .cmd_error(cmd_error),
        .led(led)
    );

    assign status_led = led;


    // =====================================================
    // 3. ENCODER DECODER
    // =====================================================

    wire signed [31:0] encoder_count;

    encoder_decoder encoder_unit (
        .clk(clk),
        .reset(rst),
        .enc_a(encoder_a),
        .enc_b(encoder_b),
        .position(encoder_count)
    );


    // =====================================================
    // 4. CONTROL TIMING
    // =====================================================

    wire unused_speed_tick;
    wire position_tick;

    control_timing #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .SPEED_HZ(SPEED_MEASUREMENT_HZ),
        .POSITION_HZ(POSITION_CONTROL_HZ)
    ) timing_unit (
        .clk(clk),
        .reset(rst),
        .speed_tick(unused_speed_tick),
        .position_tick(position_tick)
    );


    // =====================================================
    // 5. POSITION CALCULATOR
    // =====================================================

    wire signed [31:0] actual_position_mdeg;
    wire position_valid;
    wire limit_min;
    wire limit_max;

    wire motor_stopped;

    reg run_enable;
    reg signed [31:0] target_position_mdeg;
    reg position_eval_pending;

    wire zero_request =
        (zero_position || cmd_zero) &&
        motor_stopped &&
        !run_enable;

    position_calculator #(
        .COUNTS_PER_OUTPUT_REV(COUNTS_PER_OUTPUT_REV),
        .MAX_ANGLE_MDEG(45000)
    ) position_unit (
        .clk(clk),
        .rst(rst),
        .encoder_count(encoder_count),
        .position_update(position_tick),
        .zero_position(zero_request),
        .position_mdeg(actual_position_mdeg),
        .position_valid(position_valid),
        .limit_min(limit_min),
        .limit_max(limit_max)
    );


    // =====================================================
    // 6. MOTION PROFILE
    // =====================================================

    wire profile_start =
        (cmd_in || cmd_out) &&
        position_valid &&
        !run_enable;

    wire profile_active;
    wire profile_done;

    wire signed [31:0] profile_position_mdeg;
    wire signed [31:0] profile_speed_rpm_q8;

    motion_profile motion_unit (
        .clk(clk),
        .rst(rst),

        .position_tick(position_tick),
        .start(profile_start),
        .stop(cmd_stop || fault_active),

        .start_position_mdeg(actual_position_mdeg),

        .target_position_mdeg(
            cmd_out ? OUT_TARGET_MDEG : IN_TARGET_MDEG
        ),

        .reference_position_mdeg(profile_position_mdeg),
        .reference_speed_rpm_q8(profile_speed_rpm_q8),

        .active(profile_active),
        .done(profile_done)
    );

    // =====================================================
    // 7'. POSITION CONTROLLER
    // =====================================================

	wire signed [15:0] speed_correction_rpm;

	position_controller #(
	    .KP_RPM_PER_DEG_Q8(256),
	    .MAX_SPEED_RPM(3),
	    .POSITION_TOL_MDEG(500)
	) position_control_unit (
	    .clk(clk),
	    .rst(rst),
	    .enable(run_enable && position_valid && !fault_active),
	    .control_tick(position_tick),
	    .target_position_mdeg(profile_position_mdeg),
	    .actual_position_mdeg(actual_position_mdeg),
	    .limit_min(limit_min),
	    .limit_max(limit_max),
	    .speed_ref_rpm(speed_correction_rpm),
	    .in_position(in_position)
	);


    // =====================================================
    // 8'. COMBINED SPEED REFERENCE
    // =====================================================

    wire signed [31:0] correction_rpm_q8 =
	 $signed(speed_correction_rpm) * 32'sd256;

    wire signed [63:0] combined_speed_wide =
	 $signed(profile_speed_rpm_q8) +
	 $signed(correction_rpm_q8);

    wire signed [31:0] speed_reference_rpm_q8;

	assign speed_reference_rpm_q8 =
	    (combined_speed_wide > 64'sd768) ? 32'sd768 :
	    (combined_speed_wide < -64'sd768) ? -32'sd768 :
	    combined_speed_wide[31:0];
        
        
    // =====================================================
    // 8. SPEED CALCULATOR
    // =====================================================

    wire signed [31:0] actual_speed_rpm_q8;
    wire speed_valid;

    speed_calculator #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .UPDATE_HZ(SPEED_MEASUREMENT_HZ),
        .COUNTS_PER_REV(COUNTS_PER_OUTPUT_REV)
    ) speed_unit (
        .clk(clk),
        .reset(rst),
        .encoder_count(encoder_count),
        .speed_rpm_q8(actual_speed_rpm_q8),
        .speed_valid(speed_valid),
        .motor_stopped(motor_stopped)
    );


    // =====================================================
    // 9. SPEED PI CONTROLLER
    // =====================================================

    wire [7:0] pwm_duty;
    wire direction_request;

    speed_controller speed_control_unit (
        .clk(clk),
        .reset(rst),

        .enable(
            run_enable &&
            position_valid &&
            !fault_active
        ),

        // Update only when a new speed measurement exists.
        .control_tick(speed_valid),

        .speed_reference_rpm_q8(speed_reference_rpm_q8),
        .actual_speed_rpm_q8(actual_speed_rpm_q8),

        .pwm_duty(pwm_duty),
        .motor_dir(direction_request)
    );


    // =====================================================
    // 10. PWM GENERATOR
    // =====================================================

    wire pwm_waveform;

    pwm_generator #(
        .CLK_FREQ(CLK_FREQ_HZ),
        .PWM_FREQ(PWM_FREQ_HZ)
    ) pwm_unit (
        .clk(clk),
        .duty(pwm_duty),
        .pwm(pwm_waveform)
    );


    // =====================================================
    // 11. ENCODER MOVEMENT WATCHDOG
    // =====================================================

    // One second without encoder movement during a requested
    // movement generates an encoder timeout fault.

    localparam integer ENCODER_TIMEOUT_CYCLES =
        CLK_FREQ_HZ;

    reg [31:0] encoder_watchdog;
    reg signed [31:0] previous_encoder_count;
    reg encoder_timeout;

    always @(posedge clk) begin

        if (rst) begin
            encoder_watchdog <= 0;
            previous_encoder_count <= 0;
            encoder_timeout <= 0;
        end

        else begin

            previous_encoder_count <= encoder_count;

            if (!run_enable ||
                !position_valid ||
                speed_reference_rpm_q8 == 0) begin

                encoder_watchdog <= 0;
                encoder_timeout <= 0;

            end

            else if (encoder_count != previous_encoder_count) begin

                encoder_watchdog <= 0;
                encoder_timeout <= 0;

            end

            else if (encoder_watchdog >=
                     ENCODER_TIMEOUT_CYCLES - 1) begin

                encoder_timeout <= 1'b1;

            end

            else begin

                encoder_watchdog <= encoder_watchdog + 1'b1;

            end

        end
    end


    // =====================================================
    // 12. POSITION LIMIT FAULT
    // =====================================================

    wire position_limit_violation =
        position_valid &&
        (
            (actual_position_mdeg < 0) ||
            (actual_position_mdeg > 45000)
        );


    // =====================================================
    // 13. FAULT MANAGER
    // =====================================================

    wire fault_latched;
    wire [3:0] fault_code;

    fault_manager fault_unit (
        .clk(clk),
        .rst(rst),

        .emergency_stop(emergency_stop),
        .encoder_timeout(encoder_timeout),
        .invalid_command(cmd_error),
        .position_limit_violation(position_limit_violation),

        .motor_stopped(motor_stopped),
        .run_enable(run_enable),
        .rearm_request(cmd_rearm),

        .fault_active(fault_active),
        .fault_latched(fault_latched),
        .fault_code(fault_code)
    );


    
    // =====================================================
    // 14. RUN CONTROL AND TARGET POSITION
    // =====================================================

    reg profile_complete_seen;

    always @(posedge clk) begin

        if (rst) begin
            run_enable <= 1'b0;
            target_position_mdeg <= IN_TARGET_MDEG;
            profile_complete_seen <= 1'b0;
        end

        else if (cmd_stop || fault_active) begin
            run_enable <= 1'b0;
            profile_complete_seen <= 1'b0;
        end

        else if ((cmd_in || cmd_out) &&
                 position_valid &&
                 !run_enable) begin

            if (cmd_in)
                target_position_mdeg <= IN_TARGET_MDEG;
            else
                target_position_mdeg <= OUT_TARGET_MDEG;

            run_enable <= 1'b1;
            profile_complete_seen <= 1'b0;
        end

        else begin

            if (profile_done)
                profile_complete_seen <= 1'b1;

            if (run_enable &&
                profile_complete_seen &&
                in_position) begin

                run_enable <= 1'b0;
                profile_complete_seen <= 1'b0;
            end

        end
    end



    // =====================================================
    // 15. MOTOR DRIVER
    // =====================================================

    motor_driver motor_unit (
        .clk(clk),
        .rst(rst),

        .run_enable(
            run_enable &&
            position_valid
        ),

        .emergency_stop(emergency_stop),
        .rearm(cmd_rearm),

        .fault_active(fault_active),

        .pwm_request(pwm_waveform),
        .dir_request(direction_request),
        .motor_stopped(motor_stopped),

        .motor_pwm(motor_pwm),
        .motor_dir(motor_dir)
    );

endmodule
