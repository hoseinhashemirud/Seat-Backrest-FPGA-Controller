module uart_receiver #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD_RATE = 115200
)(
    input  wire clk,
    input  wire rx,
    output reg [7:0] data = 8'd0,
    output reg valid = 1'b0
    

);

    localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    reg [1:0] state = IDLE;
    reg [9:0] count = 10'd0;
    reg [2:0] bit_index = 3'd0;
    reg [7:0] rx_shift = 8'd0;

    reg rx_meta = 1'b1;
    reg rx_sync = 1'b1;

    always @(posedge clk) begin
        rx_meta <= rx;
        rx_sync <= rx_meta;
    end

    always @(posedge clk) begin
        valid <= 1'b0;

        case (state)

            IDLE: begin
                count <= 0;
                bit_index <= 0;

                if (rx_sync == 1'b0)
                    state <= START;
            end

            START: begin
                if (count == (CLKS_PER_BIT/2 - 1)) begin
                    count <= 0;

                    if (rx_sync == 1'b0)
                        state <= DATA;
                    else
                        state <= IDLE;

                end else begin
                    count <= count + 1'b1;
                end
            end

            DATA: begin
                if (count == CLKS_PER_BIT - 1) begin
                    count <= 0;

                    rx_shift <= {rx_sync, rx_shift[7:1]};

                    if (bit_index == 3'd7)
                        state <= STOP;
                    else
                        bit_index <= bit_index + 1'b1;

                end else begin
                    count <= count + 1'b1;
                end
            end

            STOP: begin
                if (count == CLKS_PER_BIT - 1) begin
                    count <= 0;
                    data <= rx_shift;

                    if (rx_sync == 1'b1)
                        valid <= 1'b1;

                    state <= IDLE;

                end else begin
                    count <= count + 1'b1;
                end
            end

            default: state <= IDLE;

        endcase
    end

endmodule





