`timescale 1ns/1ps

module tb_top;

    reg clk = 0;
    reg rst = 1;

    reg uart_rx = 1;
    reg encoder_a = 0;
    reg encoder_b = 0;

    reg emergency_stop = 0;
    reg zero_position = 0;

    wire motor_pwm;
    wire motor_dir;
    wire status_led;

    integer i;
    integer errors = 0;

    localparam CLK_FREQ = 100000;
    localparam BAUD_RATE = 10000;
    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    top #(
        .CLK_FREQ_HZ(CLK_FREQ),
        .UART_BAUD_RATE(BAUD_RATE),
        .COUNTS_PER_OUTPUT_REV(2400),
        .SPEED_MEASUREMENT_HZ(10),
        .POSITION_CONTROL_HZ(20),
        .PWM_FREQ_HZ(2000)
    ) dut (
        .clk(clk),
        .rst(rst),
        .uart_rx(uart_rx),
        .encoder_a(encoder_a),
        .encoder_b(encoder_b),
        .emergency_stop(emergency_stop),
        .zero_position(zero_position),
        .motor_pwm(motor_pwm),
        .motor_dir(motor_dir),
        .status_led(status_led)
    );

    always #5000 clk = ~clk;
    
	// -------------------------------------------------
	// SIMULATED ENCODER RESPONSE
	// Ideal motor follows motion-profile position.
	// -------------------------------------------------

    always @(posedge dut.position_tick) begin
	    #1;
	    force dut.encoder_count =
		(dut.profile_position_mdeg * 2400) / 360000;
    end

    // -------------------------------------------------
    // UART TRANSMITTER
    // -------------------------------------------------

    task send_uart_byte;
        input [7:0] data;
        integer k;
        begin

            @(negedge clk);
            uart_rx = 0;

            repeat(CLKS_PER_BIT)
                @(negedge clk);

            for (k = 0; k < 8; k = k + 1) begin
                uart_rx = data[k];

                repeat(CLKS_PER_BIT)
                    @(negedge clk);
            end

            uart_rx = 1;

            repeat(CLKS_PER_BIT)
                @(negedge clk);

        end
    endtask

    // -------------------------------------------------
    // QUADRATURE ENCODER: FORWARD
    // -------------------------------------------------

    task encoder_forward;
        input integer counts;
        integer k;
        begin

            for (k = 0; k < counts; k = k + 1) begin

                @(negedge clk);
                encoder_a = 0;
                encoder_b = 1;
                repeat(4) @(negedge clk);

                encoder_a = 1;
                encoder_b = 1;
                repeat(4) @(negedge clk);

                encoder_a = 1;
                encoder_b = 0;
                repeat(4) @(negedge clk);

                encoder_a = 0;
                encoder_b = 0;
                repeat(4) @(negedge clk);

            end

        end
    endtask

    // -------------------------------------------------
    // TEST
    // -------------------------------------------------

    initial begin

        $display("----------------------------------");
        $display(" ARTIN 7 INTEGRATED TEST");
        $display("----------------------------------");

	// Reset
	repeat(10) @(negedge clk);
	rst = 0;

	// Wait until motor is detected as stopped.
	repeat(35000) @(negedge clk);

	// Initialize encoder position using UART Z command.
	$display("Initializing position...");

	send_uart_byte(8'h5A); // Z

	repeat(10) @(negedge clk);

	if (dut.position_valid) begin
	    $display("PASS: Position initialized");
	end
	else begin
	    $display("FAIL: Position initialization");
	    errors = errors + 1;
	end

	// Wait for system to settle.
	repeat(100) @(negedge clk);
        $display("DEBUG INITIAL:");
	$display("position_valid = %b", dut.position_valid);
	$display("motor_stopped  = %b", dut.motor_stopped);
	$display("encoder_count  = %0d", dut.encoder_count);
	$display("position       = %0d", dut.actual_position_mdeg);
	$display("speed_valid    = %b", dut.speed_valid);
	$display("speed_rpm_q8   = %0d", dut.actual_speed_rpm_q8);

        if (dut.position_valid && dut.motor_stopped) begin
            $display("PASS: Initial position and stopped detection");
        end
        else begin
            $display("FAIL: Initial system state");
            errors = errors + 1;
        end


	// ---------------------------------------------
	// TEST 1: START FIVE-SECOND MOTION PROFILE
	// ---------------------------------------------

	$display("TEST 1: Five-second outward motion");

	send_uart_byte(8'h4F); // O

	wait(dut.profile_active);

	if (dut.run_enable) begin
	    $display("PASS: Outward command accepted");
	end
	else begin
	    $display("FAIL: Run enable");
	    errors = errors + 1;
	end

	// ---------------------------------------------
	// TEST 2: PROFILE MIDPOINT
	// ---------------------------------------------

	$display("TEST 2: Acceleration midpoint");

	// Wait until profile reaches step 50.
	wait(dut.motion_unit.step == 50);
	#1;

	$display("Midpoint position = %0d mdeg",
		 dut.profile_position_mdeg);

	$display("Midpoint speed = %0d Q8 RPM",
		 dut.profile_speed_rpm_q8);

	if (dut.profile_position_mdeg == 22500 &&
	    dut.profile_speed_rpm_q8 == 768) begin

	    $display("PASS: Midpoint = 22.5 degrees, 3 RPM");

	end
	else begin

	    $display("FAIL: Incorrect midpoint");
	    errors = errors + 1;

	end

	// ---------------------------------------------
	// TEST 3: PROFILE COMPLETION
	// ---------------------------------------------

	$display("TEST 3: Five-second profile completion");

	wait(dut.profile_done);
	#1;

	if (dut.profile_position_mdeg == 45000 &&
	    dut.profile_speed_rpm_q8 == 0) begin

	    $display("PASS: Profile completed at 45 degrees");
	    $display("PASS: Reference speed returned to zero");

	end
	else begin

	    $display("FAIL: Incorrect final profile reference");
	    errors = errors + 1;

	end

	// ---------------------------------------------
	// TEST 4: AUTOMATIC STOP
	// ---------------------------------------------

	$display("TEST 4: Automatic position stop");

	wait(!dut.run_enable);
	#1;
	$display("DEBUG STOP:");
	$display("profile_active       = %b", dut.profile_active);
	$display("profile_done         = %b", dut.profile_done);
	$display("profile_position     = %0d", dut.profile_position_mdeg);
	$display("actual_position      = %0d", dut.actual_position_mdeg);
	$display("in_position          = %b", dut.in_position);
	$display("profile_complete_seen= %b", dut.profile_complete_seen);
	$display("run_enable           = %b", dut.run_enable);
	$display("fault_active         = %b", dut.fault_active);
	$display("encoder_count        = %0d", dut.encoder_count);
	if (!dut.run_enable &&
  	  (dut.actual_position_mdeg >= 44500) &&
   	  (dut.actual_position_mdeg <= 45000)) begin

	    $display("PASS: Motor stopped at 45 degrees");

	end
	else begin

	    $display("FAIL: Automatic stopping");
	    errors = errors + 1;

	end




        // ---------------------------------------------
        // TEST 4: INVALID UART COMMAND
        // ---------------------------------------------

        $display("TEST 4: Invalid command");

        send_uart_byte(8'h58); // X

        repeat(10) @(negedge clk);

        if (dut.fault_latched &&
            dut.fault_code == 4'b0011) begin

            $display("PASS: Invalid command fault latched");

        end
        else begin

            $display("FAIL: Invalid command fault");
            errors = errors + 1;

        end

        if (motor_pwm == 0) begin
            $display("PASS: PWM inhibited during fault");
        end
        else begin
            $display("FAIL: PWM not inhibited");
            errors = errors + 1;
        end

        // ---------------------------------------------
        // TEST 5: REARM
        // ---------------------------------------------

        $display("TEST 5: Fault rearm");

        // Ensure motor stopped.
        repeat(50000) @(negedge clk);

        send_uart_byte(8'h52); // R

        repeat(10) @(negedge clk);
	$display("DEBUG REARM:");
	$display("fault_latched  = %b", dut.fault_latched);
	$display("fault_active   = %b", dut.fault_active);
	$display("motor_stopped  = %b", dut.motor_stopped);
	$display("run_enable     = %b", dut.run_enable);
	$display("cmd_rearm      = %b", dut.cmd_rearm);
	$display("encoder_timeout= %b", dut.encoder_timeout);
	$display("stopped_windows = %0d",
         dut.speed_unit.stopped_windows);

	$display("speed_window_counter = %0d",
		 dut.speed_unit.window_counter);
        if (!dut.fault_latched) begin
            $display("PASS: Fault successfully rearmed");
        end
        else begin
            $display("FAIL: Fault rearm");
            errors = errors + 1;
        end

        // ---------------------------------------------
        // TEST 6: EMERGENCY STOP
        // ---------------------------------------------

        $display("TEST 6: Emergency stop");

        emergency_stop = 1;

        #1;

        if (motor_pwm == 0 && dut.fault_active) begin
            $display("PASS: Emergency stop inhibits PWM");
        end
        else begin
            $display("FAIL: Emergency stop");
            errors = errors + 1;
        end

        emergency_stop = 0;

        // ---------------------------------------------
        // FINAL RESULT
        // ---------------------------------------------

        $display("----------------------------------");

        if (errors == 0) begin
            $display("ALL INTEGRATED TESTS PASSED");
        end
        else begin
            $display("TEST FAILED: %0d errors", errors);
        end

        $display("----------------------------------");

        $finish;

    end

    // Simulation timeout
    initial begin
        #20000000000;
        $display("ERROR: Simulation timeout");
        $finish;
    end

endmodule
