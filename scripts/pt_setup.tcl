# PrimeTime final round-2 validation: RISC-V, FF 1.25 V / 0 C, 125 MHz (8 ns).
# Run from the PrimeTime directory; override paths if your project layout differs.
set design riscv_core
set sc_dir $::env(NANGATE_ROOT)
set link_path [list * $sc_dir/lib/Front_End/Liberty/NLDM/NangateOpenCellLibrary_ff1p25v0c.db]
set netlist ../output_ff_125MHz_round2/${design}_icc_nopg.v
set sdc ./riscv_core_pt_125MHz.sdc
set spef ../output_ff_125MHz_round2/${design}.spef.max
foreach f [list $netlist $sdc $spef] {
    if {![file exists $f]} { error "Missing input: $f (check project paths)" }
}
file mkdir report
file mkdir output
read_verilog $netlist
current_design $design
link
read_sdc $sdc
read_parasitics $spef
update_timing
report_clock
report_timing -delay_type max
report_constraint -all_violators -significant_digits 6 > ./report/${design}.ff0_125MHz_round2_setup_constr.rpt
report_timing -delay_type max -nworst 40 -significant_digits 6 > ./report/${design}.ff0_125MHz_round2_setup_timing.rpt
# Final validation only: no fix_eco_timing or write_changes.

report_global_timing
report_analysis_coverage
report_annotated_parasitics
report_timing -delay_type max -significant_digits 6
report_timing -delay_type min -significant_digits 6
exit
