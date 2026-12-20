# Copyright (C) 2026, Advanced Micro Devices, Inc.
# SPDX-License-Identifier: MIT

SHELL := /bin/bash
.DEFAULT_GOAL := help
.DELETE_ON_ERROR:

RM = rm -rf
PWD = $(shell readlink -f .)

VIVADO = $(XILINX_VIVADO)/bin/vivado
SDTGEN = $(XILINX_VIVADO)/bin/sdtgen
JOBS ?= 8
VIV_PRJ_DIR = project
VIV_SCRIPTS_DIR = scripts

VIV_TIMING_ERROR = "CRITICAL WARNING: \[Timing 38-282\] The design failed to meet the timing requirements"
VIV_DESIGN = v80_base
VIV_XSA = $(VIV_PRJ_DIR)/$(VIV_DESIGN).xsa
VIV_XPR = $(VIV_PRJ_DIR)/$(VIV_DESIGN).xpr
VIV_SRC = $(VIV_SCRIPTS_DIR)/main.tcl
VIV_CONFIG = $(VIV_SCRIPTS_DIR)/config_bd.tcl $(VIV_SCRIPTS_DIR)/add_pcie_bram.tcl
VIV_BD = $(shell find bd -type f \( -name '*.bd' -o -name '*.xci' \) 2>/dev/null)
VIV_IP = $(shell find ip -type f)
VIV_XDC = $(wildcard xdc/*.xdc)

# SDT generation
VIV_SDT = project_sdt
SDT_SCRIPT_DIR = scripts
SDT_SRC = $(SDT_SCRIPT_DIR)/gen_sdt.tcl

AMC_SCRIPT := $(CURDIR)/external/amr/fw/AMC/scripts/build.sh
AMC_DIR := build/build_amc

.PHONY: help
help:
	@echo 'Usage:'
	@echo ''
	@echo '  make project'
	@echo '    Generate an editable Vivado project'
	@echo ''
	@echo '  make gui'
	@echo '    Open the Vivado project'
	@echo ''
	@echo '  make xsa [JOBS=<n>]'
	@echo '    Generate xsa '
	@echo ''
	@echo '  make sdt'
	@echo '    Generate sdt files'
	@echo ''
	@echo '  make all [JOBS=<n>]'
	@echo '    Generate xsa and sdt files'
	@echo '  make amr'
	@echo '    Fetch or verify the AMR revision in revisions.lock'
	@echo '  make amc-check'
	@echo '    Check AMR and the V80 build tools without building hardware'
	@echo '  make amc [JOBS=<n>]'
	@echo '    Build XSA, AMC firmware and $(AMC_DIR)/amr_ospi.bin for AMI'
	@echo ''
	@echo '  Options:'
	@echo '    JOBS: optional param to set number of synthesis jobs (default: 8)'
	@echo ''

.PHONY: all project gui xsa sdt
all: xsa sdt

project:
	$(VIVADO) -mode batch -notrace -source $(VIV_SRC) -tclargs -project-only -jobs $(JOBS)

gui:
	@test -f $(VIV_XPR) || $(MAKE) project
	$(VIVADO) $(VIV_XPR)

xsa: $(VIV_XSA)
$(VIV_XSA): Makefile $(VIV_SRC) $(VIV_CONFIG) $(VIV_BD) $(VIV_IP) $(VIV_XDC)
	$(VIVADO) -mode batch -notrace -source $(VIV_SRC) -tclargs -jobs $(JOBS)
	@test -s "$@" && test -s vivado.log
	@if grep $(VIV_TIMING_ERROR) vivado.log; then exit 1; fi

sdt: $(SDT_SRC) $(VIV_XSA)
	$(SDTGEN) $(SDT_SRC) -xsa_path $(VIV_XSA)

.PHONY: amr amc-check amc
amr:
	@bash scripts/fetch_amr.sh

amc-check: amr
	@bash scripts/check_amc.sh

# Check the R5 toolchain before starting implementation, even under make -j.
amc: amc-check
	$(MAKE) xsa
	mkdir -p build
	cd build && "$(AMC_SCRIPT)" -profile v80 -xsa "$(abspath $(VIV_XSA))"
	@test -s "$(AMC_DIR)/amc.elf" && test -s "$(AMC_DIR)/amr_ospi.bin" && test -s "$(AMC_DIR)/amr_ospi_fpt.bin"
	@echo "AMI image: $(AMC_DIR)/amr_ospi.bin"

.PHONY: clean
clean:
	$(RM) $(VIV_PRJ_DIR) vivado* .Xil *dynamic* *.log* *.xpe .crashReporter hd_visual *.swp *.logfile
	$(RM) $(VIV_SDT)
	$(RM) build/amc_bsp $(AMC_DIR)
