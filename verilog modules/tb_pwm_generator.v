
`timescale 1ns/1ps

module tb_pwm_generator;

    reg clk = 0;
    reg [7:0] duty = 0;
    wire pwm;

    integer high_count;
    integer i;

    // Instantiate PWM generator
    pwm_generator #(
        .CLK_FREQ(1000),
        .PWM_FREQ(10)
    ) dut (
        .clk(clk),
        .duty(duty),
        .pwm(pwm)
    );

    // 100 MHz equivalent simulation clock is unnecessary.
    // We use a 100 Hz? No: 1 kHz clock.
    always #5 clk = ~clk;

    task check_duty;
        input [7:0] duty_value;
        input integer expected_high;

        begin
            duty = duty_value;
            high_count = 0;

            // Wait for the beginning of a PWM period
            @(negedge clk);
            while (dut.pwm_counter != 0)
                @(negedge clk);

            // Measure one complete PWM period
            for (i = 0; i < 100; i = i + 1) begin

                if (pwm == 1'b1)
                    high_count = high_count + 1;

                @(negedge clk);
            end

            $display(
                "Duty=%0d | HIGH cycles=%0d | Expected=%0d",
                duty_value, high_count, expected_high
            );

            if (high_count == expected_high)
                $display("PASS");
            else
                $display("FAIL");
        end
    endtask

    initial begin

        $display("Starting PWM testbench...");

        check_duty(8'd0,   0);
        check_duty(8'd64,  25);
        check_duty(8'd128, 50);
        check_duty(8'd192, 75);
        check_duty(8'd255, 99);

        $display("PWM TEST COMPLETED");

        $finish;
    end

endmodule


//iverilog -o pwm_test pwm_generator.v tb_pwm_generator.v
//vvp pwm_test
//sudo apt install iverilog
