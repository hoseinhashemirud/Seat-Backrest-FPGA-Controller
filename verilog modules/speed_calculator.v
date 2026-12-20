module speed_calculator #(
    parameter integer CLK_FREQ_HZ    = 25000000,
    parameter integer UPDATE_HZ      = 10,
    parameter integer COUNTS_PER_REV = 2400
)(
    input wire clk,
    input wire reset,

    input wire signed [31:0] encoder_count,

    output reg signed [31:0] speed_rpm_q8,
    output reg speed_valid,
    output reg motor_stopped
);

    // Number of FPGA clock cycles in one measurement window.
    localparam integer WINDOW_CYCLES =
        CLK_FREQ_HZ / UPDATE_HZ;

    // RPM multiplied by 256:
    // RPM_Q8 = delta_counts * 60 * UPDATE_HZ * 256
    //          / COUNTS_PER_REV
    localparam signed [63:0] RPM_SCALE =
        64'sd60 * UPDATE_HZ * 256;

    reg [31:0] window_counter;

    reg signed [31:0] previous_count;
    reg signed [32:0] delta_counts;

    reg signed [63:0] rpm_calculation;

    reg initialized;

    // Three consecutive zero-count windows indicate stopped motor.
    reg [1:0] stopped_windows;

    always @(posedge clk) begin

        if (reset) begin

            window_counter <= 0;

            previous_count <= 0;
            delta_counts <= 0;

            speed_rpm_q8 <= 0;
            speed_valid <= 0;

            motor_stopped <= 1'b1;

            initialized <= 1'b0;
            stopped_windows <= 0;

            rpm_calculation <= 0;

        end else begin

            // Default: valid is a one-clock pulse.
            speed_valid <= 1'b0;

            if (window_counter >= WINDOW_CYCLES - 1) begin

                window_counter <= 0;

                speed_valid <= 1'b1;

                // First measurement establishes the initial count.
                if (!initialized) begin

                    previous_count <= encoder_count;
                    initialized <= 1'b1;

                    speed_rpm_q8 <= 0;
                    motor_stopped <= 1'b1;

                    stopped_windows <= 0;

                end else begin

                    // Calculate signed encoder-count difference.
                    delta_counts =
                        {encoder_count[31], encoder_count}
                        -
                        {previous_count[31], previous_count};

                    previous_count <= encoder_count;

                    // Convert count difference into signed Q8 RPM.
                    rpm_calculation =
                        ($signed(delta_counts) * RPM_SCALE)
                        / COUNTS_PER_REV;

                    // Saturate result to signed 32-bit range.
                    if (rpm_calculation > 64'sh000000007FFFFFFF) begin
                        speed_rpm_q8 <= 32'sh7FFFFFFF;
                    end
                    else if (rpm_calculation < -64'sd2147483648) begin
                        speed_rpm_q8 <= 32'sh80000000;
                    end
                    else begin
                        speed_rpm_q8 <= rpm_calculation[31:0];
                    end

                    // Stopped detection.
                    if (delta_counts == 0) begin

                        if (stopped_windows < 3)
                            stopped_windows <= stopped_windows + 1'b1;

                        if (stopped_windows >= 2)
                            motor_stopped <= 1'b1;

                    end else begin

                        stopped_windows <= 0;
                        motor_stopped <= 1'b0;

                    end

                end

            end else begin

                window_counter <= window_counter + 1'b1;

            end

        end
    end

endmodule
