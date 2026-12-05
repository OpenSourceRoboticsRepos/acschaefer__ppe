#!/bin/bash
# Run the PPE demo. Usage: run_demo.sh [gpu|cpu|both]   (default: gpu if CUDA works, else cpu)
set -uo pipefail
mode=${1:-auto}
if [ "$mode" = auto ]; then
  if nvidia-smi -L >/dev/null 2>&1; then mode=gpu; else mode=cpu; fi
fi
rc=0
run() {
  echo "=== PPE plane extraction, device=$1 ==="
  PPE_DEVICE=$1 octave-cli --no-gui --norc --eval "source('/opt/ppe_docker/run_demo.m')" || rc=1
}
case $mode in
  both) run gpu; run cpu ;;
  *) run "$mode" ;;
esac
exit $rc
