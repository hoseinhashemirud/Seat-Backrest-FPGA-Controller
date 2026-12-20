
`timescale 1ns/1ps

module encoder_tb;

    reg clk;
    reg rst;
    reg enc_a;
    reg enc_b;

    wire signed [31:0] position_count;
    wire direction;
    wire step_pulse;

    // Instantiate existing encoder module
    encoder uut (
        .clk(clk),
        .rst(rst),
        .enc_a(enc_a),
        .enc_b(enc_b),
        .position_count(position_count),
        .direction(direction),
        .step_pulse(step_pulse)
    );

    // 100 MHz clock: 10 ns period
    initial clk = 0;
    always #5 clk = ~clk;

    // Apply one encoder state and check the result
    task move_to;
        input a;
        input b;
        input signed [31:0] expected_position;
        input expected_direction;

        begin
            @(negedge clk);
            enc_a = a;
            enc_b = b;

            // Allow synchronizers and decoder to process the transition
            repeat (3) @(posedge clk);
            #1;

            if (position_count !== expected_position) begin
                $display("FAIL: A=%b B=%b Position=%0d Expected=%0d",
                         a, b, position_count, expected_position);
                $finish;
            end

            if (step_pulse !== 1'b1) begin
                $display("FAIL: Step pulse was not generated");
                $finish;
            end

            if (direction !== expected_direction) begin
                $display("FAIL: Direction incorrect");
                $finish;
            end

            $display("PASS: A=%b B=%b Position=%0d Direction=%b",
                     a, b, position_count, direction);
        end
    endtask

    initial begin

        enc_a = 0;
        enc_b = 0;
        rst = 1;

        repeat (3) @(posedge clk);
        #1;
        rst = 0;

        // -------------------------
        // TEST 1: Forward rotation
        // -------------------------

        $display("\nTEST 1: FORWARD ROTATION");

        move_to(0,1, 1,1);
        move_to(1,1, 2,1);
        move_to(1,0, 3,1);
        move_to(0,0, 4,1);

        // -------------------------
        // TEST 2: Reverse rotation
        // -------------------------

        $display("\nTEST 2: REVERSE ROTATION");

        move_to(1,0, 3,0);
        move_to(1,1, 2,0);
        move_to(0,1, 1,0);
        move_to(0,0, 0,0);

        // -------------------------
        // TEST 3: No movement
        // -------------------------

        $display("\nTEST 3: NO MOVEMENT");

        repeat (4) @(posedge clk);
        #1;

        if (position_count !== 0 || step_pulse !== 0) begin
            $display("FAIL: Position changed without encoder movement");
            $finish;
        end

        $display("PASS: Position remains unchanged");

        // -------------------------
        // TEST 4: Invalid transition
        // -------------------------

        $display("\nTEST 4: INVALID TRANSITION");

        @(negedge clk);
        enc_a = 1;
        enc_b = 1;

        repeat (3) @(posedge clk);
        #1;

        if (position_count !== 0) begin
            $display("FAIL: Invalid transition changed position");
            $finish;
        end

        if (step_pulse !== 0) begin
            $display("FAIL: Invalid transition generated a step pulse");
            $finish;
        end

        $display("PASS: Invalid transition did not change position");

        $display("\nALL TESTS PASSED");

        $finish;
    end

endmodule
