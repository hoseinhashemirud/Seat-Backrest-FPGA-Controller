module fault_manager (
    input wire clk,
    input wire rst,

    input wire emergency_stop,
    input wire encoder_timeout,
    input wire invalid_command,
    input wire position_limit_violation,

    input wire motor_stopped,
    input wire run_enable,
    input wire rearm_request,

    output wire fault_active,
    output reg fault_latched,
    output reg [3:0] fault_code
);

    // Any active fault immediately inhibits the motor.
    wire any_fault =
        emergency_stop ||
        encoder_timeout ||
        invalid_command ||
        position_limit_violation;

    assign fault_active = fault_latched || any_fault;

    always @(posedge clk) begin
        if (rst) begin
            fault_latched <= 1'b0;
            fault_code <= 4'b0000;
        end
        else begin

            // Fault detection has priority over rearming.
            if (any_fault) begin

                if (!fault_latched) begin
                    fault_latched <= 1'b1;

                    // Record the first detected fault.
                    if (emergency_stop)
                        fault_code <= 4'b0001;
                    else if (encoder_timeout)
                        fault_code <= 4'b0010;
                    else if (invalid_command)
                        fault_code <= 4'b0011;
                    else if (position_limit_violation)
                        fault_code <= 4'b0100;
                end
            end

            // Clear the fault only when the system is safe.
            else if (
                rearm_request &&
                motor_stopped &&
                !run_enable
            ) begin
                fault_latched <= 1'b0;
                fault_code <= 4'b0000;
            end
        end
    end

endmodule
