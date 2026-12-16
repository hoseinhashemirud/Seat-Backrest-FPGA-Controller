
module uart_transmitter #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD_RATE = 115200
)(
    input  wire clk,
    input  wire tx_start,
    input  wire [7:0] tx_data,
    output reg tx = 1'b1,
    output reg tx_busy = 1'b0,
    output reg tx_done = 1'b0
);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0] state = IDLE;
    reg [15:0] count = 0;
    reg [2:0] bit_index = 0;
    reg [7:0] tx_shift = 0;

    always @(posedge clk) begin

        tx_done <= 1'b0;

        case (state)

            IDLE: begin
                tx <= 1'b1;
                tx_busy <= 1'b0;
                count <= 0;
                bit_index <= 0;

                if (tx_start) begin
                    tx_shift <= tx_data;
                    tx_busy <= 1'b1;
                    tx <= 1'b0;
                    state <= START;
                end
            end

            START: begin
                if (count == CLKS_PER_BIT - 1) begin
                    count <= 0;
                    tx <= tx_shift[0];
                    state <= DATA;
                end else begin
                    count <= count + 1'b1;
                end
            end

            DATA: begin
                if (count == CLKS_PER_BIT - 1) begin
                    count <= 0;

                    if (bit_index == 3'd7) begin
                        tx <= 1'b1;
                        state <= STOP;
                    end else begin
                        bit_index <= bit_index + 1'b1;
                        tx_shift <= {1'b0, tx_shift[7:1]};
                        tx <= tx_shift[1];
                    end

                end else begin
                    count <= count + 1'b1;
                end
            end

            STOP: begin
                if (count == CLKS_PER_BIT - 1) begin
                    count <= 0;
                    tx_done <= 1'b1;
                    tx_busy <= 1'b0;
                    state <= IDLE;
                end else begin
                    count <= count + 1'b1;
                end
            end

            default: state <= IDLE;

        endcase
    end

endmodule
