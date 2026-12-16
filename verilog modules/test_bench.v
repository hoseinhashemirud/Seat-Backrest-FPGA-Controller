
`timescale 1ns/1ps

module uart_testbench;

    reg clk = 0;
    reg rx = 1;

    wire [7:0] rx_data;
    wire rx_valid;

    wire cmd_in;
    wire cmd_out;
    wire cmd_stop;
    wire cmd_error;

    integer in_count = 0;
    integer out_count = 0;
    integer stop_count = 0;
    integer error_count = 0;

    // 100 MHz clock
    always #5 clk = ~clk;

    // UART receiver
    uart_receiver receiver (
        .clk(clk),
        .rx(rx),
        .data(rx_data),
        .valid(rx_valid)
    );

    // Command decoder
    command_decoder decoder (
        .clk(clk),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .cmd_in(cmd_in),
        .cmd_out(cmd_out),
        .cmd_stop(cmd_stop),
        .cmd_error(cmd_error)
    );

    // Monitor command pulses
    always @(posedge clk) begin
        if (cmd_in)    in_count <= in_count + 1;
        if (cmd_out)   out_count <= out_count + 1;
        if (cmd_stop)  stop_count <= stop_count + 1;
        if (cmd_error) error_count <= error_count + 1;
    end

    // Send one UART byte
    task send_byte;
        input [7:0] byte_data;
        integer i;
        begin
            @(negedge clk);
            rx = 0;
            repeat(868) @(posedge clk);

            for (i = 0; i < 8; i = i + 1) begin
                @(negedge clk);
                rx = byte_data[i];
                repeat(868) @(posedge clk);
            end

            @(negedge clk);
            rx = 1;
            repeat(868) @(posedge clk);
        end
    endtask

    initial begin

        $dumpfile("uart_test.vcd");
        $dumpvars(0, uart_testbench);

        repeat(20) @(posedge clk);

        $display("Starting Artin 7 UART test...");

        send_byte(8'h49); // I
        send_byte(8'h4F); // O
        send_byte(8'h53); // S
        send_byte(8'h42); // B

        repeat(10) @(posedge clk);
        #1;

        $display("IN commands:    %0d", in_count);
        $display("OUT commands:   %0d", out_count);
        $display("STOP commands:  %0d", stop_count);
        $display("ERROR commands: %0d", error_count);

        if (in_count == 1 &&
            out_count == 1 &&
            stop_count == 1 &&
            error_count == 1)
            $display("TEST PASSED");
        else
            $display("TEST FAILED");

        $finish;
    end

endmodule


//sudo apt update
//sudo apt install iverilog gtkwave
//iverilog -g2012 -o uart_test uart_testbench.v top.v command_decoder.v
//vvp uart_test
//gtkwave uart_test.vcd
