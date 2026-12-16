`timescale 1ns/1ps

module tb_position_calculator;

    reg clk = 0;
    reg rst = 1;

    reg signed [31:0] encoder_count = 0;
    reg position_update = 0;
    reg zero_position = 0;

    wire signed [31:0] position_mdeg;
    wire position_valid;
    wire limit_min;
    wire limit_max;

    // Test configuration: 4096 counts per revolution.
    position_calculator #(
        .COUNTS_PER_OUTPUT_REV(4096),
        .MAX_ANGLE_MDEG(45000)
    ) dut (
        .clk(clk),
        .rst(rst),
        .encoder_count(encoder_count),
        .position_update(position_update),
        .zero_position(zero_position),
        .position_mdeg(position_mdeg),
        .position_valid(position_valid),
        .limit_min(limit_min),
        .limit_max(limit_max)
    );

    always #5 clk = ~clk;

    initial begin

        $dumpfile("position_test.vcd");
        $dumpvars(0, tb_position_calculator);

        // Reset
        #20;
        rst = 0;

        // Establish zero position
        @(negedge clk);
        zero_position = 1;

        @(negedge clk);
        zero_position = 0;

        // Move 512 counts = 45 degrees
        encoder_count = 512;

        @(negedge clk);
        position_update = 1;

        @(negedge clk);
        position_update = 0;

        #1;
        $display("Position = %0d mdeg", position_mdeg);
        $display("Position valid = %b", position_valid);
        $display("Maximum limit = %b", limit_max);

        if (position_mdeg !== 32'sd45000)
            $display("FAIL: Position calculation");

        else if (limit_max !== 1'b1)
            $display("FAIL: Maximum limit");

        else
            $display("PASS: Position calculation");

        // Reverse movement: 256 counts = -22.5 degrees
        encoder_count = -256;

        @(negedge clk);
        position_update = 1;

        @(negedge clk);
        position_update = 0;

        #1;
        $display("Reverse position = %0d mdeg", position_mdeg);

        if (position_mdeg !== -32'sd22500)
            $display("FAIL: Reverse calculation");
        else
            $display("PASS: Reverse calculation");

        #20;
        $finish;

    end

endmodule
