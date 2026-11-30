#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

# Biên dịch testbench và lưu kết quả trong thư mục build.
mkdir -p build
iverilog -g2012 -Wall -s tb_uart_led -o build/uart_led_sim.vvp -f sim/files.f
(cd build && vvp uart_led_sim.vvp 2>&1 | tee simulation.log)
printf '\nLog: build/simulation.log\nWaveform: build/uart_led.vcd\n'
