
module encoder_decoder (
    input  wire clk,
    input  wire reset,

    input  wire enc_a,
    input  wire enc_b,

    output reg signed [31:0] position
);

    // Synchronizer registers
    reg [1:0] sync_a;
    reg [1:0] sync_b;

    // Previous encoder state
    reg [1:0] prev_state;

    // Current encoder state
    wire [1:0] curr_state;

    assign curr_state = {sync_a[1], sync_b[1]};

    // Synchronize asynchronous encoder signals
    always @(posedge clk) begin
        if (reset) begin
            sync_a <= 2'b00;
            sync_b <= 2'b00;
        end
        else begin
            sync_a <= {sync_a[0], enc_a};
            sync_b <= {sync_b[0], enc_b};
        end
    end

    // Quadrature decoder
    always @(posedge clk) begin

        if (reset) begin
            prev_state <= 2'b00;
            position   <= 32'sd0;
        end

        else begin

            case ({prev_state, curr_state})

                // Forward direction
                4'b0001,
                4'b0111,
                4'b1110,
                4'b1000:
                    position <= position + 1'b1;

                // Reverse direction
                4'b0010,
                4'b1011,
                4'b1101,
                4'b0100:
                    position <= position - 1'b1;

                default:
                    position <= position;

            endcase

            prev_state <= curr_state;

        end
    end

endmodule
