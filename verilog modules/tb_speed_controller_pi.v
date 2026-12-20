`timescale 1ns/1ps

module tb_speed_controller_pi;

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
        .KI_Q8(16)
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

    task tick;
        begin
            @(negedge clk);
            control_tick = 1;
            @(negedge clk);
            control_tick = 0;
            @(negedge clk);
        end
    endtask

    initial begin

        $dumpfile("speed_controller_pi.vcd");
        $dumpvars(0, tb_speed_controller_pi);

        // Reset
        repeat (2) @(negedge clk);
        reset = 0;

        // Test 1: Integral accumulation
        speed_reference_rpm_q8 = 32'sd7680; // 30 RPM
        actual_speed_rpm_q8    = 32'sd5120; // 20 RPM

        repeat (4) tick();

        $display("Test 1: Integral accumulation: PWM=%0d",
                 pwm_duty);

        if (pwm_duty == 12)
            $display("PASS");
        else begin
            $display("FAIL: Expected PWM=12");
            failures = failures + 1;
        end

        // Test 2: Upper saturation
        reset = 1;
        @(negedge clk);
        reset = 0;

        speed_reference_rpm_q8 = 32'sd76800; // 300 RPM
        actual_speed_rpm_q8    = 32'sd0;

        repeat (5) tick();

        $display("Test 2: Upper saturation: PWM=%0d", pwm_duty);

        if (pwm_duty == 255)
            $display("PASS");
        else begin
            $display("FAIL");
            failures = failures + 1;
        end

        // Test 3: Recovery after upper saturation
        speed_reference_rpm_q8 = 32'sd2560; // 10 RPM
        actual_speed_rpm_q8    = 32'sd0;

        tick();

        $display("Test 3: Recovery after saturation: PWM=%0d",
                 pwm_duty);

        if (pwm_duty < 255)
            $display("PASS");
        else begin
            $display("FAIL: Controller remains saturated");
            failures = failures + 1;
        end

        // Test 4: Lower saturation
        reset = 1;
        @(negedge clk);
        reset = 0;

        speed_reference_rpm_q8 = 32'sd2560; // 10 RPM
        actual_speed_rpm_q8    = 32'sd5120; // 20 RPM

        repeat (5) tick();

        $display("Test 4: Lower saturation: PWM=%0d", pwm_duty);

        if (pwm_duty == 0)
            $display("PASS");
        else begin
            $display("FAIL");
            failures = failures + 1;
        end

        $display("--------------------------------");

        if (failures == 0)
            $display("ALL PI TESTS PASSED");
        else
            $display("FAILED TESTS: %0d", failures);

        $finish;
    end

endmodule
