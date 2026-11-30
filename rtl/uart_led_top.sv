`timescale 1ns/1ps

module uart_led_top #(
    parameter integer CLK_HZ = 50_000_000,
    parameter integer BLINK_HALF_CYCLES = CLK_HZ / 2
) (
    input  logic clk,
    input  logic rst_n,
    input  logic rx_pin,
    output logic led_out
);
    logic [7:0] rx_data;
    logic rx_done, frame_err, byte_valid;

    // Chỉ chuyển byte cho bộ điều khiển nếu Stop bit hợp lệ.
    assign byte_valid = rx_done && !frame_err;

    uart_rx #(.CLK_HZ(CLK_HZ)) u_rx (
        .clk(clk), .rst_n(rst_n), .rx_pin(rx_pin),
        .rx_data(rx_data), .rx_done(rx_done), .frame_err(frame_err)
    );

    led_controller #(.BLINK_HALF_CYCLES(BLINK_HALF_CYCLES)) u_led (
        .clk(clk), .rst_n(rst_n), .byte_valid(byte_valid),
        .rx_data(rx_data), .led_out(led_out)
    );
endmodule
