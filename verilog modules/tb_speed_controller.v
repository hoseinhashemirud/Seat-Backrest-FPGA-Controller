`timescale 1ns/1ps

module tb_speed_controller;

    reg clk = 0;
    reg reset = 1;
    reg enable = 1;
    reg control_tick = 0;

    reg signed [31:0] speed_reference_rpm_q8 = 0;
    reg signed [31:0] actual_speed_rpm_q8 = 0;

    wire [7:0] pwm_duty;
    wire motor_dir;

    integer failures = 0;

    speed_controller #(
        .KP_Q8(256),
        .KI_Q8(0)
    ) dut (
        .clk(clk),
        .reset(reset),
        .enable(enable),
        .control_tick(control_tick),
        .speed_reference_rpm_q8(speed_reference_rpm_q8),
        .actual_speed_rpm_q8(actual_speed_rpm_q8),
        .pwm_duty(pwm_duty),
        .motor_dir(motor_dir)
    );

    always #5 clk = ~clk;

    task run_test;
        input [255:0] test_name;
        input integer reference_q8;
        input integer actual_q8;
        input integer expected_pwm;
        input integer expected_direction;
        begin
            @(negedge clk);
            speed_reference_rpm_q8 = reference_q8;
            actual_speed_rpm_q8 = actual_q8;
            control_tick = 1;

            @(posedge clk);
            #1;
            control_tick = 0;

            $display("%0s: PWM=%0d DIR=%b",
                     test_name, pwm_duty, motor_dir);

            if (pwm_duty !== expected_pwm ||
                motor_dir !== expected_direction) begin
                $display("FAIL");
                failures = failures + 1;
            end
            else begin
                $display("PASS");
            end

            @(negedge clk);
        end
    endtask

    initial begin
        $dumpfile("speed_controller_test.vcd");
        $dumpvars(0, tb_speed_controller);

        repeat (3) @(negedge clk);
        reset = 0;

        run_test("Forward acceleration", 7680, 0, 30, 0);
        run_test("Forward target reached", 7680, 7680, 0, 0);
        run_test("Reverse acceleration", -7680, 0, 30, 1);
        run_test("Reverse target reached", -7680, -7680, 0, 1);
        run_test("Forward overspeed", 7680, 10240, 0, 0);
        run_test("Reverse overspeed", -7680, -10240, 0, 1);
        run_test("Forward command, reverse rotation",
         7680, -5120, 0, 0);

	run_test("Reverse command, forward rotation",
         -7680, 5120, 0, 1);
        run_test("PWM saturation", 76800, 0, 255, 0);
        run_test("Zero speed", 0, 0, 0, 0);

        @(negedge clk);
        enable = 0;
        speed_reference_rpm_q8 = 7680;
        control_tick = 1;

        @(posedge clk);
        #1;
        control_tick = 0;

        if (pwm_duty == 0 && motor_dir == 0)
            $display("PASS: Disabled controller");
        else begin
            $display("FAIL: Disabled controller");
            failures = failures + 1;
        end

        if (failures == 0)
            $display("ALL TESTS PASSED");
        else
            $display("FAILED TESTS: %0d", failures);

        $finish;
    end

endmodule
