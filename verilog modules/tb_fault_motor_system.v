
`timescale 1ns/1ps

module tb_fault_motor_system;

    reg clk = 0;
    reg rst = 1;

    // Fault manager inputs
    reg emergency_stop = 0;
    reg encoder_timeout = 0;
    reg invalid_command = 0;
    reg position_limit_violation = 0;

    // Motor control inputs
    reg run_enable = 0;
    reg rearm_request = 0;
    reg pwm_request = 0;
    reg dir_request = 0;
    reg motor_stopped = 1;

    // Fault manager outputs
    wire fault_active;
    wire fault_latched;
    wire [3:0] fault_code;

    // Motor driver outputs
    wire motor_pwm;
    wire motor_dir;

    integer failures = 0;

    fault_manager fault_inst (
        .clk(clk),
        .rst(rst),
        .emergency_stop(emergency_stop),
        .encoder_timeout(encoder_timeout),
        .invalid_command(invalid_command),
        .position_limit_violation(position_limit_violation),
        .motor_stopped(motor_stopped),
        .run_enable(run_enable),
        .rearm_request(rearm_request),
        .fault_active(fault_active),
        .fault_latched(fault_latched),
        .fault_code(fault_code)
    );

    motor_driver motor_inst (
        .clk(clk),
        .rst(rst),
        .run_enable(run_enable),
        .emergency_stop(emergency_stop),
        .rearm(rearm_request),
        .fault_active(fault_active),
        .pwm_request(pwm_request),
        .dir_request(dir_request),
        .motor_stopped(motor_stopped),
        .motor_pwm(motor_pwm),
        .motor_dir(motor_dir)
    );

    always #5 clk = ~clk;

    task check;
        input [255:0] test_name;
        input expected_pwm;
        input expected_fault;
        input [3:0] expected_code;

        begin
            #1;

            if (
                motor_pwm !== expected_pwm ||
                fault_active !== expected_fault ||
                fault_code !== expected_code
            ) begin
                $display("FAIL: %0s", test_name);
                $display(
                    "PWM=%b FAULT=%b CODE=%b EXPECTED_CODE=%b",
                    motor_pwm,
                    fault_active,
                    fault_code,
                    expected_code
                );
                failures = failures + 1;
            end
            else begin
                $display("PASS: %0s", test_name);
            end
        end
    endtask

    initial begin

        $dumpfile("fault_motor_system.vcd");
        $dumpvars(0, tb_fault_motor_system);

        // Reset
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 0;

        // Test 1: Normal operation
        run_enable = 1;
        pwm_request = 1;

        check("Normal motor operation", 1, 0, 4'b0000);

        // Test 2: Encoder timeout
        @(negedge clk);
        encoder_timeout = 1;

        check("Immediate PWM inhibition", 0, 1, 4'b0000);

        // Fault must latch at the next rising edge
        @(posedge clk);
        check("Encoder fault latched", 0, 1, 4'b0010);

        // Test 3: Fault input disappears
        @(negedge clk);
        encoder_timeout = 0;

        check("Fault remains latched", 0, 1, 4'b0010);

        // Test 4: Rearm while running
        rearm_request = 1;

        @(posedge clk);
        check("Rearm rejected while running", 0, 1, 4'b0010);

        // Test 5: Safe rearm
        @(negedge clk);
        run_enable = 0;
        motor_stopped = 1;

        @(posedge clk);
        #1;

        if (fault_latched !== 0 || fault_active !== 0) begin
            $display("FAIL: Fault manager rearmed");
            failures = failures + 1;
        end
        else begin
            $display("PASS: Fault manager rearmed");
        end

        if (motor_pwm !== 0) begin
            $display("FAIL: No automatic motor restart");
            failures = failures + 1;
        end
        else begin
            $display("PASS: No automatic motor restart");
        end

        // Test 6: Fresh run command
        @(negedge clk);
        rearm_request = 0;
        run_enable = 1;

        check("Fresh motor start", 1, 0, 4'b0000);

        // Test 7: STOP
        @(negedge clk);
        run_enable = 0;

        check("STOP command", 0, 0, 4'b0000);

        $display("--------------------------------");

        if (failures == 0)
            $display("ALL INTEGRATED TESTS PASSED");
        else
            $display("INTEGRATED TEST FAILURES: %0d", failures);

        $finish;
    end

endmodule

