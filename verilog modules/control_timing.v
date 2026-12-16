module control_timing #(
    parameter integer CLK_FREQ_HZ = 25000000,
    parameter integer SPEED_HZ    = 10,
    parameter integer POSITION_HZ = 20
)(
    input wire clk,
    input wire reset,

    output reg speed_tick,
    output reg position_tick
);

    localparam integer SPEED_PERIOD =
        CLK_FREQ_HZ / SPEED_HZ;

    localparam integer POSITION_PERIOD =
        CLK_FREQ_HZ / POSITION_HZ;

    reg [31:0] speed_counter;
    reg [31:0] position_counter;

    always @(posedge clk) begin

        if (reset) begin
            speed_counter   <= 0;
            position_counter <= 0;

            speed_tick   <= 0;
            position_tick <= 0;
        end

        else begin

            // Speed control timing
            if (speed_counter == SPEED_PERIOD - 1) begin
                speed_counter <= 0;
                speed_tick <= 1;
            end
            else begin
                speed_counter <= speed_counter + 1'b1;
                speed_tick <= 0;
            end

            // Position control timing
            if (position_counter == POSITION_PERIOD - 1) begin
                position_counter <= 0;
                position_tick <= 1;
            end
            else begin
                position_counter <= position_counter + 1'b1;
                position_tick <= 0;
            end

        end
    end

endmodule
