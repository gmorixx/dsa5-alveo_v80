#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
set -euo pipefail

cd "$(dirname "$0")/.."
missing=0
for tool in cmake python3 sdtgen empyro bootgen armr5-none-eabi-{gcc,g++,ar,size}; do
    if ! command -v "$tool" >/dev/null; then
        echo "Missing tool: $tool" >&2
        missing=1
    fi
done
if [[ -z ${XILINX_VIVADO:-} || ! -x $XILINX_VIVADO/bin/vivado ]]; then
    echo "Set XILINX_VIVADO using Vivado settings64.sh." >&2
    missing=1
fi
if [[ -z ${XILINX_VITIS:-} || ! -d $XILINX_VITIS/data/embeddedsw ]]; then
    echo "Set XILINX_VITIS to a Vitis installation with data/embeddedsw." >&2
    missing=1
fi
if (( missing )); then
    echo "Source the AMD Vitis environment with the Cortex-R5 toolchain, then rerun make amc-check." >&2
    exit 1
fi
test -x external/amr/fw/AMC/scripts/build.sh
test -x external/amr/fw/AMC/scripts/gen_fpt_pdi.py
test -s external/amr/fw/AMC/scripts/v80/isospec.cdo
echo "AMC build prerequisites found."
