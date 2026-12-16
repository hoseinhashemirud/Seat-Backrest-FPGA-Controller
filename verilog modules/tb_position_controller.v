`timescale 1ns/1ps

module tb_position_controller;

    reg clk = 0;
    reg rst = 1;
    reg enable = 1;
    reg control_tick = 0;

    reg signed [31:0] target_position_mdeg = 0;
    reg signed [31:0] actual_position_mdeg = 0;

    reg limit_min = 0;
    reg limit_max = 0;

    wire signed [15:0] speed_ref_rpm;
    wire in_position;

    integer failures = 0;

    position_controller #(
        .KP_RPM_PER_DEG_Q8(256),
        .MAX_SPEED_RPM(100),
        .POSITION_TOL_MDEG(500)
    ) dut (
        .clk(clk),
        .rst(rst),
        .enable(enable),
        .control_tick(control_tick),
        .target_position_mdeg(target_position_mdeg),
        .actual_position_mdeg(actual_position_mdeg),
        .limit_min(limit_min),
        .limit_max(limit_max),
        .speed_ref_rpm(speed_ref_rpm),
        .in_position(in_position)
    );

    always #5 clk = ~clk;

    // Apply one controller update and check its outputs.
    task run_test;
        input [255:0] test_name;
        input integer target;
        input integer actual;
        input integer min_limit;
        input integer max_limit;
        input integer expected_speed;
        input integer expected_in_position;

        begin
            @(negedge clk);

            target_position_mdeg = target;
            actual_position_mdeg = actual;
            limit_min = min_limit;
            limit_max = max_limit;

            control_tick = 1;

            @(posedge clk);
            #1;

            control_tick = 0;

            $display("--------------------------------");
            $display("Test: %0s", test_name);
            $display("Target position: %0d mdeg", target);
            $display("Actual position: %0d mdeg", actual);
            $display("Speed reference: %0d RPM", speed_ref_rpm);
            $display("In position: %b", in_position);

            if ((speed_ref_rpm == expected_speed) &&
                (in_position == expected_in_position)) begin
                $display("PASS");
            end
            else begin
                $display("FAIL");
                $display("Expected speed: %0d RPM", expected_speed);
                $display("Expected in_position: %0d",
                         expected_in_position);
                failures = failures + 1;
            end

            @(negedge clk);
        end
    endtask

    initial begin

        $dumpfile("position_controller_test.vcd");
        $dumpvars(0, tb_position_controller);

        // Reset
        #20;
        rst = 0;

        // Test 1: Positive position error.
        // 45 degrees error -> +45 RPM.
        run_test("Forward movement",
                 45000, 0, 0, 0, 45, 0);

        // Test 2: Negative position error.
        // -30 degrees error -> -30 RPM.
        run_test("Reverse movement",
                 15000, 45000, 0, 0, -30, 0);

        // Test 3: Speed saturation.
        // 200 degrees error -> limited to +100 RPM.
        run_test("Maximum speed limit",
                 200000, 0, 0, 0, 100, 0);

        // Test 4: Position tolerance.
        // Error = 100 mdeg, within 500 mdeg.
        run_test("Position reached",
                 45000, 44900, 0, 0, 0, 1);

        // Test 5: Minimum travel limit.
        // Negative movement must be blocked.
        run_test("Minimum position limit",
                 -10000, 0, 1, 0, 0, 0);

        // Test 6: Maximum travel limit.
        // Positive movement must be blocked.
        run_test("Maximum position limit",
                 60000, 45000, 0, 1, 0, 0);

        $display("================================");
        if (failures == 0)
            $display("ALL TESTS PASSED");
        else
            $display("FAILED TESTS: %0d", failures);

        $finish;
    end

endmodule
