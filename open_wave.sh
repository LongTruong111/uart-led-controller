#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

# Kiểm tra waveform trước khi mở GTKWave.
if [[ ! -s build/uart_led.vcd ]]; then
    printf 'Chưa có VCD. Chạy bash run_sim.sh trước.\n' >&2
    exit 1
fi
exec gtkwave -S sim/demo_wave.tcl build/uart_led.vcd
