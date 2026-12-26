# RISC-V physical design and timing closure

**Sondos Ahmed & Mahitab Swid** · Zewail City · Nangate 45 nm

We took a RISC-V core from a **40 MHz baseline to a verified 125 MHz clock target** at the fast corner. Two hold ECOs added buffers in the MMU and decode logic. After legalization, ECO routing and RC extraction, PrimeTime reported no setup or hold violations on the tested paths in either parasitic run.

[Project report with Spartan-7 comparison](docs/RISC-V_Implementation_Report.pdf) · [Baseline reports](reports/baseline-40mhz) · [Final reports](reports/optimized-125mhz) · [Tcl scripts](scripts)

![Power grid, placement, clock tree, routing and IR-drop maps](docs/layout.png)

## What changed

| IC Compiler | 40 MHz | 125 MHz |
|---|---:|---:|
| Period | 25 ns | 8 ns |
| Setup slack | +17.90 ns | +0.90 ns |
| Leaf cells | 21,962 | 22,024 |
| Cell area | 44,613.79 µm² | 44,726.04 µm² |
| Estimated total power | 4.5573 mW | 7.6809 mW |

The target increased **3.125×**, with a 0.25% area increase. The baseline had substantial setup headroom. The two late ECO buffers account for only part of the 62-cell difference between snapshots. The runs establish a passing frequency, not a measured maximum or a 3.125× application speedup.

## Post-route analysis

PrimeTime used the FF library at 1.25 V and 0 °C. Both runs used an 8 ns clock, 0.10 ns uncertainty and 2 ns I/O constraints.

| Extracted parasitics | Setup slack | Hold slack |
|---|---:|---:|
| [MAX](reports/optimized-125mhz/round2_setup_summary.rpt) | +0.995483 ns | +0.000071 ns |
| [MIN](reports/optimized-125mhz/round2_hold_summary.rpt) | +1.028211 ns | +0.000011 ns |

The MAX setup path runs from `mem_d_resp_tag_i[7]` to `mem_i_rd_o`. The smallest hold margin is only 0.011 ps. PrimeTime left 2,366 checks untested per run, mostly minimum pulse width. The [routing check](reports/optimized-125mhz/drc.rpt) found zero DRC violations or opens. Antenna rules were unavailable. [LVS](reports/optimized-125mhz/lvs.rpt) reported zero shorts and opens but hit the floating-port reporting limit. These are single-corner results.

The [exploratory 8 ns reports](reports/exploratory-125mhz) show negative slack. Their corner is not established by those files, so they are excluded from the FF comparison. Report filenames and local paths were normalized. The two summary files are excerpts from the final logs.

## Working with the scripts

This repository documents implementation and analysis. The RTL, synthesized and routed netlists, SDCs, SPEFs, PDK, and licensed tools are external prerequisites. The reconstructed scripts do not replay the intermediate ECO sessions.

1. Set `NANGATE_ROOT` to the local PDK root containing `lib` and `tech`.
2. Review [pnr.tcl](scripts/pnr.tcl) before running in a fresh ICC working directory. It expects `../syn/output/riscv_core.v`, the matching baseline SDC and a sibling RTL directory. Check the floorplan and power grid against your technology.
3. For final validation, use a separate PrimeTime working directory with `riscv_core_pt_125MHz.sdc`. Its sibling `output_ff_125MHz_round2` must contain `riscv_core_icc_nopg.v`, `riscv_core.spef.max` and `riscv_core.spef.min`. Run each script in a fresh process, replacing the script path below.

```sh
pt_shell -f /path/to/scripts/pt_setup.tcl
pt_shell -f /path/to/scripts/pt_hold.tcl
```

Tools used in the original implementation include Synopsys IC Compiler L-2016.03-SP1, PrimeTime K-2015.06 and Vivado 2019.2.
