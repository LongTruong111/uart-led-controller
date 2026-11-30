# Nạp tín hiệu theo thứ tự từ đầu vào UART đến đầu ra LED.
set signals {
    tb_uart_led.dut.rst_n
    tb_uart_led.dut.rx_pin
    tb_uart_led.dut.rx_data[7:0]
    tb_uart_led.dut.rx_done
    tb_uart_led.dut.frame_err
    tb_uart_led.dut.u_led.mode_q[1:0]
    tb_uart_led.dut.led_out
}
gtkwave::addSignalsFromList $signals
