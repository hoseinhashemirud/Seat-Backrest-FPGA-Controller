module command_decoder (
    input wire clk,
    input wire [7:0] rx_data,
    input wire rx_valid,

    output reg cmd_in = 1'b0,
    output reg cmd_out = 1'b0,
    output reg cmd_stop = 1'b0,
    output reg cmd_zero = 1'b0,
    output reg cmd_rearm = 1'b0,
    output reg cmd_error = 1'b0,
    output reg led = 1'b0
);

    always @(posedge clk) begin

        cmd_in    <= 1'b0;
        cmd_out   <= 1'b0;
        cmd_stop  <= 1'b0;
        cmd_zero  <= 1'b0;
        cmd_rearm <= 1'b0;
        cmd_error <= 1'b0;

        if (rx_valid) begin

            case (rx_data)

                8'h49: begin       // I: Move inward
                    cmd_in <= 1'b1;
                    led <= ~led;
                end

                8'h4F: begin       // O: Move outward
                    cmd_out <= 1'b1;
                    led <= ~led;
                end

                8'h53: begin       // S: Stop
                    cmd_stop <= 1'b1;
                    led <= ~led;
                end

                8'h5A: begin       // Z: Zero position
                    cmd_zero <= 1'b1;
                    led <= ~led;
                end

                8'h52: begin       // R: Rearm
                    cmd_rearm <= 1'b1;
                    led <= ~led;
                end

                default: begin
                    cmd_error <= 1'b1;
                end

            endcase

        end
    end

endmodule
