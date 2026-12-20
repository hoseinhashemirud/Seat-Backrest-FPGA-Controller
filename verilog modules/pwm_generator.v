
module pwm_generator #(
    parameter CLK_FREQ = 100_000_000,
    parameter PWM_FREQ = 20_000
)(
    input wire clk,
    input wire [7:0] duty,
    output wire pwm
);

    localparam PWM_PERIOD = CLK_FREQ / PWM_FREQ;

    reg [31:0] pwm_counter = 0;

    always @(posedge clk) begin

        if (pwm_counter >= PWM_PERIOD - 1)
            pwm_counter <= 0;

        else
            pwm_counter <= pwm_counter + 1'b1;

    end

    assign pwm = (pwm_counter < (PWM_PERIOD * duty / 256));

endmodule
