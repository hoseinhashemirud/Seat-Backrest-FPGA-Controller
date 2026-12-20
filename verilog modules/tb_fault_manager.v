`timescale 1ns/1ps

module tb_fault_manager;

    reg clk = 0;
    reg rst = 1;

    reg emergency_stop = 0;
    reg encoder_timeout = 0;
    reg invalid_command = 0;
    reg position_limit_violation = 0;

    reg motor_stopped = 1;
    reg run_enable = 0;
    reg rearm_request = 0;

    wire fault_active;
    wire fault_latched;
    wire [3:0] fault_code;

    integer failures = 0;

    fault_manager dut (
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

    always #5 clk = ~clk;

    task check;
        input [255:0] test_name;
        input expected_active;
        input expected_latched;
        input [3:0] expected_code;

        begin
            #1;

            if (
                fault_active !== expected_active ||
                fault_latched !== expected_latched ||
                fault_code !== expected_code
            ) begin
                $display("FAIL: %0s", test_name);
                $display(
                    "ACTIVE=%b LATCHED=%b CODE=%b",
                    fault_active, fault_latched, fault_code
                );
                failures = failures + 1;
            end
            else begin
                $display("PASS: %0s", test_name);
            end
        end
    endtask

    initial begin

        $dumpfile("fault_manager.vcd");
        $dumpvars(0, tb_fault_manager);

        // Reset
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 0;

        check("Normal operation", 0, 0, 4'b0000);

        // Test 1: Emergency stop
        emergency_stop = 1;
        #1;
        check("Emergency immediate inhibition", 1, 0, 4'b0000);

        @(posedge clk);
        #1;
        check("Emergency fault latched", 1, 1, 4'b0001);

        // Release emergency input
        @(negedge clk);
        emergency_stop = 0;
        #1;
        check("Emergency remains latched", 1, 1, 4'b0001);

        // Test 2: Cannot rearm while running
        run_enable = 1;
        rearm_request = 1;

        @(posedge clk);
        #1;
        check("Rearm rejected while running", 1, 1, 4'b0001);

        // Test 3: Safe rearm
        @(negedge clk);
        run_enable = 0;
        motor_stopped = 1;

        @(posedge clk);
        #1;
        check("Safe rearm", 0, 0, 4'b0000);

        @(negedge clk);
        rearm_request = 0;

        // Test 4: Encoder timeout
        encoder_timeout = 1;
        #1;
        check("Encoder timeout inhibition", 1, 0, 4'b0000);

        @(posedge clk);
        #1;
        check("Encoder timeout latched", 1, 1, 4'b0010);

        @(negedge clk);
        encoder_timeout = 0;
        rearm_request = 1;

        @(posedge clk);
        #1;
        check("Encoder fault cleared", 0, 0, 4'b0000);

        @(negedge clk);
        rearm_request = 0;

        // Test 5: Invalid UART command
        invalid_command = 1;

        @(posedge clk);
        #1;
        check("Invalid command latched", 1, 1, 4'b0011);

        @(negedge clk);
        invalid_command = 0;
        rearm_request = 1;

        @(posedge clk);
        #1;
        check("Invalid command cleared", 0, 0, 4'b0000);

        @(negedge clk);
        rearm_request = 0;

        // Test 6: Position limit violation
        position_limit_violation = 1;

        @(posedge clk);
        #1;
        check("Position limit latched", 1, 1, 4'b0100);

        @(negedge clk);
        position_limit_violation = 0;
        rearm_request = 1;

        @(posedge clk);
        #1;
        check("Position limit fault cleared", 0, 0, 4'b0000);

        @(negedge clk);
        rearm_request = 0;

        // Test 7: Cannot rearm while motor is moving
        encoder_timeout = 1;

        @(posedge clk);
        #1;

        @(negedge clk);
        encoder_timeout = 0;
        motor_stopped = 0;
        rearm_request = 1;

        @(posedge clk);
        #1;
        check("Rearm rejected while moving", 1, 1, 4'b0010);

        $display("--------------------------------");

        if (failures == 0)
            $display("ALL FAULT MANAGER TESTS PASSED");
        else
            $display("FAULT MANAGER TEST FAILURES: %0d", failures);

        $finish;
    end

endmodule
