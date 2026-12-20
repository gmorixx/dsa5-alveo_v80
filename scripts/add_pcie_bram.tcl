# SPDX-License-Identifier: MIT
# Add a 128 KiB PCIe PF1 BAR4 backed by a 512-bit AXI4 BRAM at 250 MHz.

set old_instance [current_bd_instance .]
current_bd_instance /

set cips [get_bd_cells cips]
set cpm_config [get_property CONFIG.CPM_CONFIG $cips]
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_ENABLED 1
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_64BIT 1
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_PREFETCHABLE 1
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_SCALE Kilobytes
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_SIZE 128
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_TYPE AXI_Bridge_Master
dict set cpm_config CPM_PCIE1_PF1_BAR4_QDMA_STEERING CPM_PCIE_NOC_1
dict set cpm_config CPM_PCIE1_PF1_PCIEBAR2AXIBAR_QDMA_4 0x0000020240000000
set_property CONFIG.CPM_CONFIG $cpm_config $cips

set noc [get_bd_cells axi_noc_cips]
set_property -dict [list CONFIG.NUM_MI {2} CONFIG.NUM_CLKS {10}] $noc
set bram_noc [get_bd_intf_pins axi_noc_cips/M01_AXI]
set_property -dict [list \
    CONFIG.CATEGORY {pl} \
    CONFIG.DATA_WIDTH {512} \
    CONFIG.APERTURES {{0x202_4000_0000 128K}} \
] $bram_noc

set pcie_noc [get_bd_intf_pins axi_noc_cips/S01_AXI]
set connections [get_property CONFIG.CONNECTIONS $pcie_noc]
# Keep the existing HBM/DDR bandwidth requirements within the CPM NoC limit.
dict set connections M01_AXI {read_bw {500} write_bw {500} read_avg_burst {16} write_avg_burst {16}}
set_property CONFIG.CONNECTIONS $connections $pcie_noc
set_property CONFIG.ASSOCIATED_BUSIF {M01_AXI} [get_bd_pins axi_noc_cips/aclk9]

set bram_ctrl [create_bd_cell -type ip -vlnv xilinx.com:ip:axi_bram_ctrl pcie_bar4_bram_ctrl]
set_property -dict [list CONFIG.DATA_WIDTH {512} CONFIG.SINGLE_PORT_BRAM {0} CONFIG.PROTOCOL {AXI4}] $bram_ctrl

set bram [create_bd_cell -type ip -vlnv xilinx.com:ip:emb_mem_gen pcie_bar4_bram]
set_property -dict [list \
    CONFIG.USE_MEMORY_BLOCK {Memory_Controller} \
    CONFIG.MEMORY_TYPE {True_Dual_Port_RAM} \
    CONFIG.MEMORY_PRIMITIVE {BRAM} \
] $bram

set bar_reset [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset pcie_bar4_reset]

connect_bd_intf_net $bram_noc [get_bd_intf_pins pcie_bar4_bram_ctrl/S_AXI]
connect_bd_intf_net [get_bd_intf_pins pcie_bar4_bram_ctrl/BRAM_PORTA] [get_bd_intf_pins pcie_bar4_bram/BRAM_PORTA]
connect_bd_intf_net [get_bd_intf_pins pcie_bar4_bram_ctrl/BRAM_PORTB] [get_bd_intf_pins pcie_bar4_bram/BRAM_PORTB]

connect_bd_net [get_bd_pins cips/pl2_ref_clk] \
    [get_bd_pins axi_noc_cips/aclk9] \
    [get_bd_pins pcie_bar4_bram_ctrl/s_axi_aclk] \
    [get_bd_pins pcie_bar4_reset/slowest_sync_clk]
connect_bd_net [get_bd_pins cips/pl0_resetn] [get_bd_pins pcie_bar4_reset/ext_reset_in]
connect_bd_net [get_bd_pins pcie_bar4_reset/peripheral_aresetn] [get_bd_pins pcie_bar4_bram_ctrl/s_axi_aresetn]

assign_bd_address -offset 0x020240000000 -range 128K \
    -target_address_space [get_bd_addr_spaces cips/CPM_PCIE_NOC_1] \
    [get_bd_addr_segs pcie_bar4_bram_ctrl/S_AXI/Mem0] -force

current_bd_instance $old_instance
