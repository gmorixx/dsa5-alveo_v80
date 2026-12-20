# SPDX-License-Identifier: MIT
# Independent 128 KiB BARs on the two card-edge Gen5 x8 endpoints.
set old_instance [current_bd_instance .]
current_bd_instance /

set cips [get_bd_cells cips]
set cpm_config [get_property CONFIG.CPM_CONFIG $cips]
set bar4_base 0x0000020240000000
set bar0_base 0x0000020280000000

# Preserve PCIe1's AMR functions and add the PL window on PF1.
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_ENABLED 1
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_64BIT 1
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_PREFETCHABLE 1
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_SCALE Kilobytes
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_SIZE 128
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_TYPE AXI_Bridge_Master
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_STEERING CPM_PCIE_NOC_1
dict set cpm_config CPM_PCIE1_PF1_PCIEBAR2AXIBAR_QDMA_4 $bar4_base

# PCIe0 is an inbound-only bridge. Keep MSI-X tables out of the BRAM.
dict set cpm_config CPM_SHARE_GTREFCLK 0
dict set cpm_config CPM_PCIE0_MODES DMA
dict set cpm_config CPM_PCIE0_FUNCTIONAL_MODE AXI_Bridge
dict set cpm_config CPM_PCIE0_MODE_SELECTION Advanced
dict set cpm_config CPM_PCIE0_MAX_LINK_SPEED 32.0_GT/s
dict set cpm_config CPM_PCIE0_PL_LINK_CAP_MAX_LINK_WIDTH X8
dict set cpm_config CPM_PCIE0_TL_PF_ENABLE_REG 1
dict set cpm_config CPM_PCIE0_BRIDGE_AXI_SLAVE_IF 0
dict set cpm_config CPM_PCIE0_PF0_MSIX_ENABLED 0
dict set cpm_config CPM_PCIE0_PF0_MSI_ENABLED 0
dict set cpm_config CPM_PCIE0_PF0_BAR0_BRIDGE_ENABLED 1
dict set cpm_config CPM_PCIE0_PF0_BAR0_BRIDGE_64BIT 1
dict set cpm_config CPM_PCIE0_PF0_BAR0_BRIDGE_PREFETCHABLE 1
dict set cpm_config CPM_PCIE0_PF0_BAR0_BRIDGE_SCALE Kilobytes
dict set cpm_config CPM_PCIE0_PF0_BAR0_BRIDGE_SIZE 128
dict set cpm_config CPM_PCIE0_PF0_BAR0_BRIDGE_STEERING CPM_PCIE_NOC_0
dict set cpm_config CPM_PCIE0_PF0_PCIEBAR2AXIBAR_BRIDGE_0 $bar0_base

# Advertise separate reference clocks on both links. Disable SSC at the hosts.
dict set cpm_config CPM_PCIE0_PF0_LINK_STATUS_SLOT_CLOCK_CONFIG 0
dict set cpm_config CPM_PCIE0_ASYNC_MODE SRNS
dict set cpm_config CPM_PCIE1_PF0_LINK_STATUS_SLOT_CLOCK_CONFIG 0
dict set cpm_config CPM_PCIE1_ASYNC_MODE SRNS
set_property CONFIG.CPM_CONFIG $cpm_config $cips

# The V80 distributes the edge clock to both controllers (DS1013).
set refclk0 [create_bd_intf_port -mode Slave -vlnv xilinx.com:interface:diff_clock_rtl:1.0 gt_pcie_refclk0]
set_property CONFIG.FREQ_HZ 100000000 $refclk0
connect_bd_intf_net $refclk0 [get_bd_intf_pins cips/gt_refclk0]
set gt0 [create_bd_intf_port -mode Master -vlnv xilinx.com:interface:gt_rtl:1.0 gt_pciea0]
connect_bd_intf_net $gt0 [get_bd_intf_pins cips/PCIE0_GT]

set_property -dict [list CONFIG.NUM_MI 3 CONFIG.NUM_CLKS 10] [get_bd_cells axi_noc_cips]

proc add_pcie_bram {name base cpm_port mi} {
    set master [get_bd_intf_pins axi_noc_cips/$mi]
    set_property -dict [list CONFIG.CATEGORY pl CONFIG.DATA_WIDTH 512 \
        CONFIG.APERTURES [list [list $base 128K]]] $master

    # Only the specified CPM port gets a route. Retain HBM/DDR reservations.
    set slave [get_bd_intf_pins [format "axi_noc_cips/S%02d_AXI" $cpm_port]]
    set connections [get_property CONFIG.CONNECTIONS $slave]
    dict set connections $mi {read_bw {500} write_bw {500} read_avg_burst {16} write_avg_burst {16}}
    set_property CONFIG.CONNECTIONS $connections $slave

    set ctrl [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl ${name}_bram_ctrl]
    set_property -dict [list CONFIG.DATA_WIDTH 512 CONFIG.SINGLE_PORT_BRAM 0 CONFIG.PROTOCOL AXI4] $ctrl
    set bram [create_bd_cell -type ip -vlnv xilinx.com:ip:emb_mem_gen ${name}_bram]
    set_property -dict [list CONFIG.USE_MEMORY_BLOCK Memory_Controller \
        CONFIG.MEMORY_TYPE True_Dual_Port_RAM CONFIG.MEMORY_PRIMITIVE BRAM] $bram
    set reset [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset ${name}_reset]

    connect_bd_intf_net $master [get_bd_intf_pins $ctrl/S_AXI]
    foreach port {BRAM_PORTA BRAM_PORTB} {
        connect_bd_intf_net [get_bd_intf_pins $ctrl/$port] [get_bd_intf_pins $bram/$port]
    }
    connect_bd_net [get_bd_pins cips/pl2_ref_clk] \
        [get_bd_pins $ctrl/s_axi_aclk] [get_bd_pins $reset/slowest_sync_clk]
    connect_bd_net [get_bd_pins cips/pl0_resetn] [get_bd_pins $reset/ext_reset_in]
    connect_bd_net [get_bd_pins $reset/peripheral_aresetn] [get_bd_pins $ctrl/s_axi_aresetn]

    assign_bd_address -offset $base -range 128K \
        -target_address_space [get_bd_addr_spaces cips/CPM_PCIE_NOC_$cpm_port] \
        [get_bd_addr_segs $ctrl/S_AXI/Mem0] -force
}

add_pcie_bram pcie_bar4  $bar4_base 1 M01_AXI
add_pcie_bram pcie0_bar0 $bar0_base 0 M02_AXI
set_property CONFIG.ASSOCIATED_BUSIF {M01_AXI:M02_AXI} [get_bd_pins axi_noc_cips/aclk9]
connect_bd_net [get_bd_pins cips/pl2_ref_clk] [get_bd_pins cips/dma0_intrfc_clk] \
    [get_bd_pins axi_noc_cips/aclk9]
connect_bd_net [get_bd_pins pcie0_bar0_reset/peripheral_aresetn] [get_bd_pins cips/dma0_intrfc_resetn]

current_bd_instance $old_instance
