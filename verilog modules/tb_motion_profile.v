`timescale 1ns/1ps

module tb_motion_profile;

    reg clk = 0;
    reg rst = 1;
    reg position_tick = 0;
    reg start = 0;
    reg stop = 0;

    reg signed [31:0] start_position_mdeg;
    reg signed [31:0] target_position_mdeg;

    wire signed [31:0] reference_position_mdeg;
    wire signed [31:0] reference_speed_rpm_q8;
    wire active;
    wire done;

    motion_profile dut (
        .clk(clk),
        .rst(rst),
        .position_tick(position_tick),
        .start(start),
        .stop(stop),
        .start_position_mdeg(start_position_mdeg),
        .target_position_mdeg(target_position_mdeg),
        .reference_position_mdeg(reference_position_mdeg),
        .reference_speed_rpm_q8(reference_speed_rpm_q8),
        .active(active),
        .done(done)
    );

    always #20 clk = ~clk;

    task profile_tick;
    begin
        @(negedge clk);
        position_tick = 1;
        @(posedge clk);
        #1;
        @(negedge clk);
        position_tick = 0;
    end
    endtask

    task start_profile;
        input signed [31:0] start_pos;
        input signed [31:0] target_pos;
    begin
        @(negedge clk);
        start_position_mdeg = start_pos;
        target_position_mdeg = target_pos;
        start = 1;

        @(posedge clk);
        #1;
        start = 0;
    end
    endtask

    integer i;

    initial begin

        $display("--------------------------------");
        $display(" MOTION PROFILE TEST");
        $display("--------------------------------");

        start_position_mdeg = 0;
        target_position_mdeg = 45000;

        repeat (3) @(posedge clk);
        @(negedge clk);
        rst = 0;

        // Forward movement: 0 to 45 degrees
        start_profile(0, 45000);

        if (!active)
            $display("FAIL: Forward profile did not start");
        else
            $display("PASS: Forward profile started");

        // First 50 ticks: acceleration
        for (i = 0; i < 50; i = i + 1)
            profile_tick();

        if (reference_position_mdeg == 22500 &&
            reference_speed_rpm_q8 == 768)
            $display("PASS: Forward midpoint = 22.5 degrees, 3 RPM");
        else
            $display("FAIL: Forward midpoint: position=%d speed=%d",
                reference_position_mdeg,
                reference_speed_rpm_q8);

        // Remaining 50 ticks: deceleration
        for (i = 0; i < 50; i = i + 1)
            profile_tick();

        if (reference_position_mdeg == 45000 &&
            reference_speed_rpm_q8 == 0 &&
            !active && done)
            $display("PASS: Forward profile completed at 45 degrees");
        else
            $display("FAIL: Forward completion: position=%d speed=%d active=%b done=%b",
                reference_position_mdeg,
                reference_speed_rpm_q8,
                active, done);

        // Reverse movement: 45 to 0 degrees
        start_profile(45000, 0);

        if (!active)
            $display("FAIL: Reverse profile did not start");
        else
            $display("PASS: Reverse profile started");

        for (i = 0; i < 50; i = i + 1)
            profile_tick();

        if (reference_position_mdeg == 22500 &&
            reference_speed_rpm_q8 == -768)
            $display("PASS: Reverse midpoint = 22.5 degrees, -3 RPM");
        else
            $display("FAIL: Reverse midpoint: position=%d speed=%d",
                reference_position_mdeg,
                reference_speed_rpm_q8);

        for (i = 0; i < 50; i = i + 1)
            profile_tick();

        if (reference_position_mdeg == 0 &&
            reference_speed_rpm_q8 == 0 &&
            !active && done)
            $display("PASS: Reverse profile completed at 0 degrees");
        else
            $display("FAIL: Reverse completion: position=%d speed=%d active=%b done=%b",
                reference_position_mdeg,
                reference_speed_rpm_q8,
                active, done);
                // Partial movement: 45 to 22.5 degrees
		start_profile(45000, 22500);

		for (i = 0; i < 50; i = i + 1)
		    profile_tick();

		if (reference_position_mdeg == 33750 &&
		    reference_speed_rpm_q8 == -384)
		    $display("PASS: Partial movement midpoint = 33.75 degrees, -1.5 RPM");
		else
		    $display("FAIL: Partial midpoint: position=%d speed=%d",
		        reference_position_mdeg,
		        reference_speed_rpm_q8);

		for (i = 0; i < 50; i = i + 1)
		    profile_tick();

		if (reference_position_mdeg == 22500 &&
		    reference_speed_rpm_q8 == 0 &&
		    !active && done)
		    $display("PASS: Partial movement completed at 22.5 degrees");
		else
		    $display("FAIL: Partial completion");

        $display("--------------------------------");
        $display(" MOTION PROFILE TEST COMPLETED");
        $display("--------------------------------");

        $finish;
    end

endmodule
