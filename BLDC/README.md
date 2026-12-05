# Lab 2.3 — BLDC Motor

FRA271 | Section A | Group 02

- `Raw_Data/SetA/`: 50 original screenshots used as evidence: 33 waveform, 14 Motor Pilot, 2 zoom and 1 PWM. Other captures not required for the reported calculations are omitted from this compact copy. The original index and notes are retained as received; they may refer to omitted images or older estimates.
- `Data/`: tables transcribed from the latest report and appendix (rounded values). Use these rather than the older estimates in the original index.
- `Figures/`: report and appendix PNGs extracted from Word; theoretical plots are not measured signals.
- `MATLAB/recalculate_from_report_tables.m`: supplementary script to check statistics and speed calculations from the rounded tables. It is not the original image-measurement script and was not run in MATLAB in this packaging environment.

Electrical frequency is estimated from recurring features in oscilloscope screenshots. Mechanical speed magnitude is n = 60f/7 rpm, using 14 magnetic poles (7 pole pairs). Motor Pilot and scope readings are compared by condition, not as synchronized pairs. All captures are from one experiment session. The measured board voltage is not isolated back-EMF; phase-channel mapping and neutral-referenced zero crossing remain unconfirmed.

Run the supplementary MATLAB script to check the report calculations. Small rounding differences are possible. For the full reproducibility submission, add the original Phase 2 MATLAB scripts, full-precision data, MAT and FIG files from the original local analysis workspace. This compact archive does not contain those original outputs.

The combined group report `A02.pdf` belongs at the repository root after all three labs are merged.
