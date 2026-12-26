# RISC-V FF baseline (40 MHz). Reconstructed flow; run only in a fresh PNR directory.
# Verify synthesis input paths and floorplan power coordinates before execution.
##############################################
########### 1. DESIGN SETUP ##################
##############################################

# set top design
#------------------------------------------------------------------------------------------------------------------
set design riscv_core

# set source directory
#------------------------------------------------------------------------------------------------------------------
set sc_dir $::env(NANGATE_ROOT)

# set search path
#------------------------------------------------------------------------------------------------------------------
set_app_var search_path " \
$sc_dir/lib/Front_End/Liberty/NLDM \
../rtl \
"

# set libraries
#------------------------------------------------------------------------------------------------------------------
set_app_var link_library "* NangateOpenCellLibrary_ff1p25v0c.db"
set_app_var target_library "NangateOpenCellLibrary_ff1p25v0c.db"

# configure work library
#------------------------------------------------------------------------------------------------------------------
if {[file exists $design]} { error "Existing Milkyway library: run in a fresh directory" }
sh mkdir -p work
sh mkdir -p reports output
define_design_lib work -path ./work

# create and open milkyway library
#------------------------------------------------------------------------------------------------------------------
create_mw_lib ./${design} \
              -technology $sc_dir/tech/techfile/milkyway/FreePDK45_10m.tf \
              -mw_reference_library $sc_dir/lib/Back_End/mdb \
              -hier_separator {/} \
              -bus_naming_style {[%d]} \
              -open

# set user-defined variables for the TLU Plus and technology map files
#------------------------------------------------------------------------------------------------------------------
set tlupmax "$sc_dir/tech/rcxt/FreePDK45_10m_Cmax.tlup"
set tlupmin "$sc_dir/tech/rcxt/FreePDK45_10m_Cmin.tlup"
set tech2itf "$sc_dir/tech/rcxt/FreePDK45_10m.map"

# pass the variables to read parasitics files
#------------------------------------------------------------------------------------------------------------------
set_tlu_plus_files -max_tluplus $tlupmax \
                   -min_tluplus $tlupmin \
                   -tech2itf_map $tech2itf

# import the gate-level netlist
#------------------------------------------------------------------------------------------------------------------
import_designs  ../syn/output/${design}.v \
                -format verilog \
                -top ${design} \
                -cel ${design}

# read constraints
#------------------------------------------------------------------------------------------------------------------
read_sdc  ../syn/output/${design}.sdc
# Baseline clock: 25 ns (40 MHz). Preserve other SDC constraints.
create_clock -name clk -period 25 [get_ports clk_i]

# tell the tool that it is dealing with realistic clock tree for accurate timing extraction
#------------------------------------------------------------------------------------------------------------------
set_propagated_clock [get_clocks clk]

# save the design in milkyway format
#------------------------------------------------------------------------------------------------------------------
save_mw_cel -as ${design}_1_imported

# use the next comment to open already saved design
#------------------------------------------------------------------------------------------------------------------
#open_mw_lib $design ${design}_1_imported

##############################################
########### 2. Floorplan #####################
##############################################

# create starting floorplan
#------------------------------------------------------------------------------------------------------------------
create_floorplan -control_type width_and_height \
                 -core_utilization 0.7 \
                 -core_width 235 \
                 -core_height 235 \
                 -start_first_row \
                 -flip_first_row \
                 -left_io2core 10 \
                 -bottom_io2core 10 \
                 -right_io2core 10 \
                 -top_io2core 10

# Floorplan Constraints
#------------------------------------------------------------------------------------------------------------------

# set the maximum routing layer as the 6th highest metal layer (leaving the top 4 for power)
#------------------------------------------------------------------------------------------------------------------
report_ignored_layers
remove_ignored_layers -all
set_ignored_layers -max_routing_layer metal6

# add placement blockage if needed to have specific parts of the die for routing
#------------------------------------------------------------------------------------------------------------------
# Use the gui. Floorplan > Create Placement Blockage

# macro placement
#------------------------------------------------------------------------------------------------------------------
create_fp_placement -timing_driven

# save the design in milkyway format
#------------------------------------------------------------------------------------------------------------------
save_mw_cel -as ${design}_2_fp

##################################################
########### 3. POWER NETWORK #####################
##################################################

# define logical POWER/GROUND connections
#------------------------------------------------------------------------------------------------------------------
derive_pg_connection -power_net VDD  \
                     -ground_net VSS \
                     -power_pin VDD  \
                     -ground_pin VSS

# define power ring 
#------------------------------------------------------------------------------------------------------------------
set_fp_rail_constraints -set_ring -nets  {VDD VSS}               \
                        -horizontal_ring_layer { metal7 metal9 } \
                        -vertical_ring_layer { metal6 metal8 metal10 } \
                        -ring_spacing 0.8                        \
                        -ring_width 5                            \
                        -ring_offset 0.8                         \
                        -extend_strap core_ring

# Define Power Mesh
#------------------------------------------------------------------------------------------------------------------

# first method
#------------------------------------------------------------------------------------------------------------------
#set_fp_rail_constraints -add_layer \
#                        -layer metal10 \
#                        -direction vertical \
#                        -max_strap 128 \
#                        -min_strap 20 \
#                        -min_width 2.5 \
#                        -spacing minimum

#set_fp_rail_constraints -add_layer \
#                        -layer metal9 \
#                        -direction horizontal \
#                        -max_strap 128 \
#                        -min_strap 20 \
#                        -min_width 2.5 \
#                        -spacing minimum

#set_fp_rail_constraints -add_layer \
#                        -layer metal8 \
#                        -direction vertical  \
#                        -max_strap 128 \
#                        -min_strap 20 \
#                        -min_width 2.5 \
#                        -spacing minimum

#set_fp_rail_constraints -add_layer \
#                        -layer metal7 \
#                        -direction horizontal \
#                        -max_strap 128 \
#                        -min_strap 20 \
#                        -min_width 2.5 \
#                        -spacing minimum

#set_fp_rail_constraints -add_layer \
#                        -layer metal6 \
#                        -direction vertical \
#                        -max_strap 128 \
#                        -min_strap 20 \
#                        -min_width 2.5 \
#                       -spacing minimum

# second method
#------------------------------------------------------------------------------------------------------------------
set_fp_rail_constraints -add_layer -layer metal10 -direction vertical   -max_pitch 40 -min_pitch 40 -min_width 3 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal9  -direction horizontal -max_pitch 40 -min_pitch 40 -min_width 3 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal8  -direction vertical   -max_pitch 30 -min_pitch 30 -min_width 2 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal7  -direction horizontal -max_pitch 30 -min_pitch 30 -min_width 2 -spacing minimum
# metal6 left out of the mesh so it stays free for signal routing

# set power network synthesis global constraints
#------------------------------------------------------------------------------------------------------------------
set_fp_rail_constraints -set_global

# create virtual POWER/GROUND pads
#------------------------------------------------------------------------------------------------------------------
# Reconstructed pad locations for 235 um core plus 10 um margins.
# Verify actual die boundary in ICC before running power planning.
foreach edge {0 255} {
    foreach {pos net} {50 VSS 100 VDD 150 VSS 200 VDD} {
        create_fp_virtual_pad -net $net -point [list $edge $pos]
        create_fp_virtual_pad -net $net -point [list $pos $edge]
    }
}

# remove virtual POWER/GROUND pads
#------------------------------------------------------------------------------------------------------------------
#remove_fp_virtual_pad -all


# Analyze IR-drop; Modify power network constraints and re-synthesize, as needed.
#------------------------------------------------------------------------------------------------------------------
# Max IR is 2% of Nominal Supply
synthesize_fp_rail -nets {VDD VSS} \
                   -synthesize_power_plan \
                   -target_voltage_drop 25 \
                   -voltage_supply 1.25 \
                   -power_budget 500

# generate the real POWER/GROUND network
#------------------------------------------------------------------------------------------------------------------
commit_fp_rail

# analyze IR-drop; Modify power network constraints and re-synthesize, as needed
#------------------------------------------------------------------------------------------------------------------
analyze_fp_rail -nets {VDD VSS} \
                -power_budget 500 \
                -voltage_supply 1.25

# set maximum metal layer in DRC for power network connections for standard cells
#------------------------------------------------------------------------------------------------------------------
set_preroute_drc_strategy -max_layer metal6

# connect standard cells power and ground pins to the power and ground rings and straps
#------------------------------------------------------------------------------------------------------------------
preroute_standard_cells -connect horizontal \
                        -fill_empty_rows

create_power_straps -direction vertical -start_at 9.6 -nets {VSS} -layer metal2 -width 0.14 \
                    -start_low_ends coordinate -start_low_ends_coordinate 9.8 \
                    -start_high_ends coordinate -start_high_ends_coordinate 245.2 \
                    -extend_low_ends off -extend_high_ends off

create_power_straps -direction vertical -start_at 245.4 -nets {VDD} -layer metal2 -width 0.14 \
                    -start_low_ends coordinate -start_low_ends_coordinate 9.8 \
                    -start_high_ends coordinate -start_high_ends_coordinate 245.2 \
                    -extend_low_ends off -extend_high_ends off

verify_pg_nets

# Final Floorplan Assessment
#------------------------------------------------------------------------------------------------------------------

# update fp placement after PG mesh creation
#------------------------------------------------------------------------------------------------------------------
create_fp_placement -incremental all

# add well tie cells
#------------------------------------------------------------------------------------------------------------------
add_tap_cell_array -master   TAP \
                   -distance 30  \
                   -pattern  stagger_every_other_row

# save the design in milkyway format
#------------------------------------------------------------------------------------------------------------------
save_mw_cel -as ${design}_3_power

##############################################
########### 4. Placement #####################
##############################################

puts "start_place"

# Checks
#------------------------------------------------------------------------------------------------------------------

# ignored layers
#------------------------------------------------------------------------------------------------------------------
report_ignored_layers

# physical design and constraints
#------------------------------------------------------------------------------------------------------------------
check_physical_design -stage pre_place_opt
# check_physical_constraints

# initial placement
#------------------------------------------------------------------------------------------------------------------
place_opt

# perform incremental timing-driven logic optimization with placement legalization
#------------------------------------------------------------------------------------------------------------------
psynopt

# check legality of current placement
#------------------------------------------------------------------------------------------------------------------
check_legality

# define POWER/GROUND Nets and Pins
#------------------------------------------------------------------------------------------------------------------
derive_pg_connection -power_net VDD  \
                     -ground_net VSS \
                     -power_pin VDD  \
                     -ground_pin VSS

# tie fixed values
#------------------------------------------------------------------------------------------------------------------
set tie_pins [get_pins -all -filter "(constant_value == 0 || constant_value == 1) && name !~ V* && is_hierarchical == false"]

if {[sizeof_collection $tie_pins] > 0 } {
    connect_tie_cells -objects $tie_pins \
                      -obj_type port_inst \
                      -tie_low_lib_cell  */LOGIC0_X1 \
                      -tie_high_lib_cell */LOGIC1_X1
}

derive_pg_connection -power_net VDD  \
                     -ground_net VSS \
                     -tie

# check legality of current placement
#------------------------------------------------------------------------------------------------------------------
check_legality

puts "finish_place"

# save the design in milkyway format
#------------------------------------------------------------------------------------------------------------------
save_mw_cel -as ${design}_4_placed

##############################################
################ 5. CTS ######################
##############################################

puts "start_cts"

# checks
#------------------------------------------------------------------------------------------------------------------
# physical design and constraints
#------------------------------------------------------------------------------------------------------------------
check_physical_design -stage pre_clock_opt 
check_clock_tree 
report_clock_tree


# CTS constraints
#------------------------------------------------------------------------------------------------------------------
set_driving_cell -lib_cell BUF_X16 -pin Z [get_ports clk_i]

# set clock control/targets
#------------------------------------------------------------------------------------------------------------------
set_clock_tree_options -clock_trees clk        \
                       -target_early_delay 0.1 \
                       -target_skew 0.5        \
                       -max_capacitance 300    \
                       -max_fanout 10          \
                       -max_transition 0.3

set_clock_tree_options -clock_trees clk        \
                       -buffer_relocation true \
                       -buffer_sizing true     \
                       -gate_relocation true   \
                       -gate_sizing true 

# select CTS cells
#------------------------------------------------------------------------------------------------------------------
set_clock_tree_references -references [get_lib_cells */CLKBUF*]
#set_clock_tree_references -references [get_lib_cells */BUF*]
#set_clock_tree_references -references [get_lib_cells */INV*]

# check clock tree settings
#------------------------------------------------------------------------------------------------------------------
report_clock_tree -settings

# clock tree synthesis, optimization, and routing
#------------------------------------------------------------------------------------------------------------------
set_fix_hold [all_clocks]
clock_opt -only_cts -no_clock_route
route_zrt_group -all_clock_nets -reuse_existing_global_route true

# report timing
#------------------------------------------------------------------------------------------------------------------
report_timing

# define POWER/GROUND nets and pins
#------------------------------------------------------------------------------------------------------------------
derive_pg_connection -power_net VDD  \
                     -ground_net VSS \
                     -power_pin VDD  \
                     -ground_pin VSS

# save the design in milkyway format
#------------------------------------------------------------------------------------------------------------------
save_mw_cel -as ${design}_5_cts

puts "finish_cts"

##############################################
########### 6. Routing   #####################
##############################################

# add spare cells
#------------------------------------------------------------------------------------------------------------------
insert_spare_cells -lib_cell {NOR2_X4 NAND2_X4} \
                   -num_instances 20 \
                   -cell_name SPARE_PREFIX_NAME \
                   -tie

set_dont_touch  [all_spare_cells] true
set_attribute [all_spare_cells]  is_soft_fixed true

puts "start_route"

# Checks
#------------------------------------------------------------------------------------------------------------------

# physical design, nets and routeability
#------------------------------------------------------------------------------------------------------------------
check_physical_design -stage pre_route_opt
all_ideal_nets
all_high_fanout -nets -threshold 100
check_routeability

# define the delay model used to compute a timing arc delay value for a cell or net
#------------------------------------------------------------------------------------------------------------------
set_delay_calculation_options -arnoldi_effort low

# set routing options
#------------------------------------------------------------------------------------------------------------------
set_route_options -groute_timing_driven true \
                  -groute_incremental true \
                  -track_assign_timing_driven true \
                  -same_net_notch check_and_fix

# set signal integrity options
#------------------------------------------------------------------------------------------------------------------
set_si_options -route_xtalk_prevention true \
               -delta_delay true \
               -min_delta_delay true \
               -static_noise true \
               -timing_window true 

# initial routing
#------------------------------------------------------------------------------------------------------------------
route_opt -effort low
#          -stage track
#          -xtalk_reduction
#          -incremental

# fix DRCs and open nets (Zroute incremental detail routing; replaces the classic route_search_repair)
#------------------------------------------------------------------------------------------------------------------
route_zrt_detail -incremental true \
                 -max_number_iterations 20

# perform optimization for hold and congestion
#------------------------------------------------------------------------------------------------------------------
#psynopt -only_hold_time -congestion   ;# disabled: it moves cells after routing and breaks the wires (opens + shorts)

# define POWER/GROUND nets and pins
#------------------------------------------------------------------------------------------------------------------
derive_pg_connection -power_net VDD  \
                     -ground_net VSS \
                     -power_pin VDD  \
                     -ground_pin VSS

# report the number of DRC violations and open nets after routing
#------------------------------------------------------------------------------------------------------------------
verify_zrt_route

# save the design in milkyway format
#------------------------------------------------------------------------------------------------------------------ 
save_mw_cel -as ${design}_6_routed

puts "finish_route"

##############################################
########### 7. Finishing #####################
##############################################

# add filler cells
#------------------------------------------------------------------------------------------------------------------ 
insert_stdcell_filler \
    -cell_with_metal {FILLCELL_X32 FILLCELL_X16 FILLCELL_X8 FILLCELL_X4 FILLCELL_X2 FILLCELL_X1} \
    -connect_to_power VDD -connect_to_ground VSS

 
# define POWER/GROUND nets and pins
#------------------------------------------------------------------------------------------------------------------
derive_pg_connection -power_net VDD  \
                     -ground_net VSS \
                     -power_pin VDD  \
                     -ground_pin VSS

# save the design in milkyway format
#------------------------------------------------------------------------------------------------------------------ 
save_mw_cel -as ${design}_7_finished
save_mw_cel -as ${design}

##############################################
########### 8. Checks and Outputs ############
##############################################

# Verify that power and ground nets are connected to all cells
#------------------------------------------------------------------------------------------------------------------ 
verify_pg_nets -pad_pin_connection all

# LVS
#------------------------------------------------------------------------------------------------------------------ 
verify_lvs -ignore_floating_port \
           -ignore_floating_net \
           -check_open_locator \
           -check_short_locator \
           -max_error 500

# set options for .gds file
#------------------------------------------------------------------------------------------------------------------ 
set_write_stream_options -map_layer $sc_dir/tech/strmout/FreePDK45_10m_gdsout.map \
                         -output_filling fill \
                         -child_depth 20 \
                         -output_outdated_fill \
                         -output_pin  {text geometry}

# write design in .gds file
#------------------------------------------------------------------------------------------------------------------ 
write_stream -lib $design -format gds -cells $design ./output/${design}.gds

# define rules for names in your gate-level netlist to comply with the netlist reader of the PnR tool
#------------------------------------------------------------------------------------------------------------------ 
define_name_rules  no_case -case_insensitive
change_names -rule no_case -hierarchy
change_names -rule verilog -hierarchy

# enforce ICC to not output any "assign" statements or any "tri" nets in your netlist
#------------------------------------------------------------------------------------------------------------------ 
set verilogout_no_tri    true
set verilogout_equation  false

# write design into .V gate-level netlist
#------------------------------------------------------------------------------------------------------------------
write_verilog -pg -no_physical_only_cells ./output/${design}_icc.v

# write design into .V gate-level netlist without power grid
#------------------------------------------------------------------------------------------------------------------ 
write_verilog -no_physical_only_cells ./output/${design}_icc_nopg.v

# extract parasitics and write them into .spef we take this file and .v file and run in star rc to obtain more accurate estimation then take the output file and apply it in prime time
#------------------------------------------------------------------------------------------------------------------ 
extract_rc
write_parasitics -output ./output/${design}.spef

# write reports
#------------------------------------------------------------------------------------------------------------------ 
report_qor > ./reports/${design}_pnr_qor.rpt
report_area > ./reports/${design}_pnr_area.rpt
report_power > ./reports/${design}_pnr_power.rpt
report_timing -max_paths 10 -delay_type max > ./reports/${design}_pnr_setup_timing.rpt
report_timing -max_paths 10 -delay_type min > ./reports/${design}_pnr_hold_timing.rpt

# close milkyway
#------------------------------------------------------------------------------------------------------------------ 
close_mw_cel
close_mw_lib

#exit

