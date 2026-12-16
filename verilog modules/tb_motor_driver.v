`timescale 1ns/1ps

module tb_motor_driver;

    reg clk = 0;
    reg rst = 1;
    reg run_enable = 0;
    reg emergency_stop = 0;
    reg rearm = 0;
    reg pwm_request = 0;
    reg dir_request = 0;
    reg motor_stopped = 1;
    reg fault_active = 0;

    wire motor_pwm;
    wire motor_dir;

    integer failures = 0;

    motor_driver dut (
        .clk(clk),
        .rst(rst),
        .run_enable(run_enable),
        .emergency_stop(emergency_stop),
        .rearm(rearm),
        .pwm_request(pwm_request),
        .dir_request(dir_request),
        .motor_stopped(motor_stopped),
        .motor_pwm(motor_pwm),
        .motor_dir(motor_dir)
        .fault_active(fault_active),
    );

    always #5 clk = ~clk;

    task check;
        input [255:0] test_name;
        input expected_pwm;
        input expected_dir;
        begin
            #1;
            $display("%0s: PWM=%b DIR=%b",
                     test_name, motor_pwm, motor_dir);

            if (motor_pwm !== expected_pwm ||
                motor_dir !== expected_dir) begin
                $display("FAIL");
                failures = failures + 1;
            end
            else
                $display("PASS");
        end
    endtask

    initial begin

        $dumpfile("motor_driver.vcd");
        $dumpvars(0, tb_motor_driver);

        // Reset
        repeat (2) @(negedge clk);
        rst = 0;

        // Test 1: Forward operation
        run_enable = 1;
        pwm_request = 1;
        dir_request = 0;
        @(posedge clk);
        #1;
        check("Forward operation", 1, 0);

        // Test 2: Direction change while moving
        motor_stopped = 0;
        dir_request = 1;
        @(posedge clk);
        #1;
        check("Direction change while moving", 0, 0);

        // Test 3: Direction change after stopping
        motor_stopped = 1;
        @(posedge clk);
        #1;
        check("Direction change after stopping", 1, 1);
        
        // Test: Fault manager inhibits motor operation

	fault_active = 1;
	#1;
	check("Fault manager inhibits PWM", 0, 1);

	fault_active = 0;
	#1;
	check("PWM restored after fault cleared", 1, 1);

         // Test 4: Emergency stop
        emergency_stop = 1;
        @(posedge clk);
        #1;
        check("Emergency stop", 0, 1);

        // Test 5: Emergency input released
        @(negedge clk);
        emergency_stop = 0;
        #1;
        check("Emergency remains latched", 0, 1);

	// Test 6: Rearm while moving
	motor_stopped = 0;
	run_enable = 1;
	rearm = 1;

	@(posedge clk);
	#1;
	check("Rearm while moving", 0, 1);

	// Test 7: Rearm while run command is active
	motor_stopped = 1;
	run_enable = 1;

	@(posedge clk);
	#1;
	check("Rearm with run enabled", 0, 1);

	// Test 8: Rearm with motor stopped and run disabled
	@(negedge clk);
	run_enable = 0;
	rearm = 1;

	@(posedge clk);
	#1;
	check("Rearm with run disabled", 0, 1);

	// Test 9: Fresh run command after rearm
	@(negedge clk);
	rearm = 0;
	run_enable = 1;

	#1;
	check("Fresh run after rearm", 1, 1);

        // Test 8: STOP command
        run_enable = 0;
        #1;
        check("STOP command", 0, 1);

        $display("--------------------------------");

        if (failures == 0)
            $display("ALL MOTOR DRIVER TESTS PASSED");
        else
            $display("FAILED TESTS: %0d", failures);

        $finish;
    end

endmodule
