#!/usr/bin/env bash
# Runs every self-checking testbench with Icarus Verilog.
# Usage (from the repository root):  bash sim/run_all.sh
set -u
mkdir -p sim/build
status=0
for tb in tb_single_node tb_three_nodes tb_load_shedding tb_port_check tb_buzzer tb_telemetry tb_decoder_resync; do
  if ! iverilog -g2012 -o sim/build/$tb.vvp sim/$tb.v rtl/*.v; then
    echo "$tb: COMPILE ERROR"; status=1; continue
  fi
  vvp -n sim/build/$tb.vvp > sim/build/$tb.log 2>&1
  fail=$(grep -c "FAIL" sim/build/$tb.log)
  summary=$(grep -E "PASS|done" sim/build/$tb.log | tail -1)
  printf "%-20s %s\n" "$tb" "$summary"
  [ "$fail" -eq 0 ] || { echo "  -> FAIL lines found, see sim/build/$tb.log"; status=1; }
done
exit $status
