module motor_driver (
    input wire clk,
    input wire rst,

    input wire run_enable,
    input wire emergency_stop,
    input wire rearm,

    input wire fault_active,

    input wire pwm_request,
    input wire dir_request,
    input wire motor_stopped,

    output wire motor_pwm,
    output wire motor_dir
);

    reg dir_reg;
    reg emergency_latched;

    always @(posedge clk) begin

        if (rst) begin
            dir_reg <= 1'b0;
            emergency_latched <= 1'b0;
        end
        else begin

            // Emergency stop has priority.
            if (emergency_stop) begin
                emergency_latched <= 1'b1;
            end

            // Rearm only when the system is safe.
	    else if (
		    rearm &&
		    motor_stopped &&
		    !run_enable
	    ) begin
                emergency_latched <= 1'b0;
            end

            // Direction changes are permitted only
            // when the motor is stopped.
            if (
                motor_stopped &&
                !emergency_latched &&
                !emergency_stop &&
                !fault_active
            ) begin
                dir_reg <= dir_request;
            end
        end
    end

    // Unified motor safety gate.
    assign motor_pwm =
        run_enable &&
        !emergency_stop &&
        !emergency_latched &&
        !fault_active &&
        (dir_request == dir_reg) &&
        pwm_request;

    assign motor_dir = dir_reg;

endmodule
