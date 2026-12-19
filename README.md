# JSSC2021 · 65 nm noise-shaping SAR ADC layout and post-layout simulation

![Output spectrum of S5_core after extraction, C + CC netlist, transient noise on, 4096 points, 10 MS/s, OSR 8](data/s5_ns_fft.png)

![Full layout of S5_core, 105.34 um by 136.10 um: SAR core at the bottom, FIDA and reservoir capacitor right above the comparator, noise-shaping capacitor arrays on both sides](data/s5_layout.png)

| Noise-shaping SAR `S5_core` (final layout) | Value |
| --- | --- |
| Process and supply | TSMC 65 nm CMOS, 1.1 V |
| Architecture | Bridge-CDAC SAR with 11 decisions plus second-order error feedback, sampling-noise cancellation and a first-order CIFF path, all three served by one floating-inverter dynamic amplifier |
| Sample rate, OSR, signal bandwidth | 10 MS/s, 8, 625 kHz |
| Differential full scale | 2.2 V peak to peak |
| In-band ENOB, SNDR (post-layout, C + CC netlist, transient noise on, 4096 points, conservative accuracy) | **13.01 bit**, 80.10 dB |
| Same, SNR and SFDR | 80.46 dB, 91.1 dBc |
| In-band ENOB, SNDR (same, 1024 points, moderate accuracy) | 13.20 bit, 81.21 dB |
| In-band ENOB, SNDR (transient noise off, 4096 points) | 15.29 bit, 93.80 dB |
| For comparison: schematic simulation `S4_ns2`; paper, measured | 13.60 bit, 83.7 dB; 13.8 bit, 84.8 dB |
| Core power | 97.1 µW, without clock generation and reference |
| Layout area | 105.34 µm × 136.10 µm, 0.0143 mm² |
| Layout verification | DRC clean, LVS correct against the schematic netlist |
| Loop waveforms | Work on the R + C + CC netlist |
| Simulation conditions | TT, 27 °C, digital weight calibration |

The requirement is an ENOB of at least 13 bit, preferably above 13.5 bit. The final layout reaches 13.01 bit with 4096 points and conservative accuracy: the minimum of 13 bit is met, 13.5 bit is not. Details are in [stage 5](#layout-of-the-noise-shaping-sar-stage-5).

The SAR core alone (`S3_core10` of stage 3) has these metrics.

| Key metric | Value |
| --- | --- |
| Process and supply | TSMC 65 nm CMOS, 1.1 V |
| Architecture | Differential bridge-CDAC SAR, 11 decisions, input sampled directly on the CDAC bottom plates, on-chip sequencer |
| Sample rate, OSR, signal bandwidth | 10 MS/s, 8, 625 kHz |
| Differential full scale | 2.2 V peak to peak |
| In-band ENOB, SNDR (transient noise on, C + CC netlist, four sets of noise seeds combined) | **11.504 bit**, 71.01 dB |
| Same, range of the single sets | 11.39–11.61 bit |
| In-band ENOB, SNDR (transient noise on, R + C + CC netlist, one set) | 11.361 bit, 70.15 dB |
| In-band ENOB (transient noise off) | 12.000 bit on the C + CC netlist, 11.695 bit on the R + C + CC netlist |
| Core power | 61.91 µW |
| Unit capacitor | 6.16 fF (paper: 6 fF) |
| Sampling capacitance per side | 400 fF, which is the CDAC itself (paper: 0.4 pF) |
| Layout area | 104.94 µm × 46.50 µm, 0.0049 mm² |
| Layout verification | DRC clean, LVS correct against the schematic netlist |
| Simulation conditions | TT, 27 °C, digital weight calibration. Performance on the C + CC extracted netlist, timing on the R + C + CC extracted netlist |
| Process corners | TT, SS, FF, SF, FS all convert correctly on the R + C + CC netlist |

One LSB is defined at 10 bits, 2.148 mV. C + CC means parasitic capacitance plus coupling capacitance; R + C + CC adds the parasitic resistance. A 256-point FFT has only 15 in-band noise bins, so the ENOB of a single run scatters; the table gives the range over four sets of noise seeds. Every result is above the 11-bit minimum and above the preferred 11.3-bit target. The original requirements are in [prompt.md](prompt.md) (Chinese).

## Design path

The reference is the noise-shaping SAR ADC published in JSSC 2021. This project first rebuilds its SAR core. Each step adds one class of non-ideality and has to pass an ENOB check before the next one starts.

| Step | What is added | ENOB |
| --- | --- | ---: |
| 1 | Ideal CDAC with transistor-level comparator and logic, 10 bit | 9.954 bit |
| 2 | MOM-capacitor CDAC, complete schematic, 10 bit | 10.007 bit |
| 3 | Bridge CDAC of Fig. 6 and Fig. 7 in the paper, which also is the sampling capacitor; 11 decisions, schematic simulation, digital weight calibration, in band | 11.500 bit |
| 4 | Layout of step 3, capacitive extraction, transient noise on (S3_core8) | 11.468 bit |
| 5 | On-chip sequencer instead of testbench enables; extraction now includes parasitic resistance (R + C + CC); transient noise on (S3_core9) | 11.615 bit |
| 6 | Comparator redrawn without blank area, core re-floorplanned; transient noise on (S3_core10) | R + C + CC: 11.361 bit; C + CC: 11.504 bit |
| 7 | Second-order error feedback and sampling-noise cancellation added to the schematic; schematic simulation, transient noise on (S4_ns1) | 13.45 bit |
| 8 | First-order CIFF added; schematic simulation, transient noise on (S4_ns2) | 13.60 bit |
| 9 | Layout adapted to the SAR part of stage 4; C + CC netlist, transient noise on (S5_sar) | 11.61 bit |
| 10 | Noise-shaping loop added to the layout; C + CC netlist, transient noise on, 4096 points (S5_core) | 13.01 bit |

Steps 5 and 6 on the R + C + CC netlist each come from a single set of noise seeds. Their difference of 0.25 bit is about as large as the scatter between seed sets (11.39–11.61 bit on the C + CC netlist). Steps 7 and 8 are schematic simulations averaged over four sets of noise seeds each, with noise in the calibration sequence as well. Steps 9 and 10 are post-layout simulations.

```mermaid
flowchart LR
  IN["Differential input"] --> SW["Input switches<br/>one per capacitor group"]
  SW --> DAC["Bridge CDAC x2<br/>also the sampling capacitor, 400 fF"]
  REF["Reference selectors<br/>VDD, VCM, VSS"] --> DAC
  DAC --> CMP["StrongARM comparator<br/>6-bit offset trim per side"]
  CMP --> LOG["SAR logic<br/>11 dual-rail bit latches"]
  CMP --> SEQ["Sequencer<br/>one token per decision"]
  SEQ --> LOG
  LOG --> REF
  LOG --> CAL["Digital weight calibration"]
  CAL --> OUT["Output code"]
```

## Ports

The final cell is `S3_core11`, with 31 ports. Its devices, placement and routing are identical to `S3_core10`. Only the port list differs: the names are in upper case and a single group of digital outputs is brought out. All simulation data in this document was obtained on `S3_core10`.

| Port | Direction | Role |
| --- | --- | --- |
| `VINP`, `VINN` | analog input | Differential input, sampled directly on the bottom plates of the CDAC |
| `VCM` | reference input | Common-mode reference, 0.55 V |
| `VDD`, `VSS` | supply | 1.1 V supply and ground, also the positive and negative references of the CDAC |
| `CLKS1` | digital input | Sampling clock 1. While high, the top plates are tied to VCM and the latches and the sequencer are cleared. The falling edge is the sampling instant |
| `CLKS2` | digital input | Sampling clock 2. While high, the bottom plates are tied to the input through the input switches. It rises 0.5 ns and falls 1 ns after `CLKS1` |
| `CLK` | digital input | Comparator clock, 11 pulses per conversion |
| `TP0`–`TP5`, `TN0`–`TN5` | digital input | Offset trim codes for the two sides of the comparator, active low |
| `D10`–`D0` | digital output | Results of the 11 decisions. `D10` is the first decision, the MSB. `D10` is 1 when `VINP` is above `VINN` |

Each bit latch also has a complementary output. It is used only inside the core and is not a port. The analog value is rebuilt from `D10`–`D0` alone.

## Tools and automated flow

| Tool | Runs on | Role |
| --- | --- | --- |
| Python 3 | Local PC, server | Generates SKILL, netlists and simulation decks; chains the server-side tools |
| OpenSSH (`ssh`, `scp`) | Local PC | Sends commands to the server and moves files both ways |
| Cadence Virtuoso (`-nograph`) | Server | Runs SKILL to build schematics and layouts, streams out GDS |
| Calibre | Server | DRC, LVS, density fill and parasitic extraction (xRC; two netlists, R + C + CC and C + CC) |
| Cadence Spectre | Server | Schematic and post-layout simulation |
| MATLAB | Local PC | Digital calibration, FFT, metrics and figures |

```mermaid
flowchart LR
  subgraph L["Local Windows PC"]
    PY["Python generators"]
    ML["MATLAB<br/>calibration, FFT, figures"]
  end
  subgraph S["Linux EDA server"]
    VIR["Virtuoso -nograph<br/>schematics, layout"]
    CAL["Calibre DRC, LVS, xRC"]
    SP["Spectre"]
  end
  PY -- "scp scripts, ssh commands" --> VIR
  VIR -- "GDS, netlists" --> CAL
  CAL -- "extracted netlist" --> SP
  SP -- "scp CSV back" --> ML
```

No GUI is opened anywhere in the flow. Four local commands run one full round: schematics, schematic simulation, layout generation, verification, extraction, post-layout simulation and plotting. `eda-host` is an SSH alias for the server, `EDA_SETUP` is the user's own csh script that loads the licensed tools, and `flow.py` stands for the generator scripts.

```powershell
$dir = 'SAR_DEMO/run'

# 1 upload the generators
scp design\*.py "eda-host:$dir/"
# 2 on the server: build schematics and layout, run DRC and LVS, fill, extract, simulate; results go to out/
ssh eda-host "cd $dir && source `$EDA_SETUP && python3 flow.py"
# 3 bring the bit streams and waveforms back
scp "eda-host:$dir/out/*.csv" data\
# 4 compute the metrics and draw the figures locally, headless
matlab -wait -noFigureWindows -batch "cd data; s3_fft; s3_modules; s3_comparator"
```

The circuit is described once, in a single generator script. The schematics, the simulation netlist, the LVS source netlist and the device list of the layout all come from that description. The layout generators contain site-specific and PDK-specific paths and are not part of this public repository. The schematic-stage generator `design/sar65.py`, all exported data and all MATLAB scripts are included, so step 4 can be rerun as is.

Two extracted netlists are produced from the same layout.

| Netlist | Content | Run time of 16 noisy conversions | Used for |
| --- | --- | ---: | --- |
| R + C + CC | Parasitic resistance, capacitance and coupling capacitance; about 78,000 capacitors and 31,000 resistors | About 65 minutes | Timing checks over a few conversions in every process corner; power and waveforms |
| C + CC | Capacitance and coupling capacitance only; about 5,000 capacitors | About 4 minutes | ENOB and SNR |

A 256-point record is simulated as 16 pieces of 16 conversions that run in parallel; every noisy piece has its own noise seed. The C + CC netlist is fast enough to repeat the noisy evaluation sequence with four different sets of seeds. In this round the whole-ADC sequences were also run once on the R + C + CC netlist as a cross-check.

## Comparator

StrongARM latch. Random mismatch is far above the 0.5 LSB limit, so six small capacitors per side load the drains of the input pair and trim the offset to within 0.1 LSB.

The cell was redrawn in this round. All transistors sit in one row pair that is mirrored about the centre line, each trim switch sits right below its capacitor, and the unused area inside the old cell is gone. The circuit is unchanged.

| Layout | Old cell S3_trim6 | New cell S3_trim7 |
| --- | ---: | ---: |
| Size | 47.32 µm × 13.3 µm | 39.20 µm × 7.41 µm |
| Area | 629 µm² | 290 µm², 46% of the old cell |
| Nominal offset, capacitive extraction | 0.06 mV | — |
| Nominal offset, extraction with resistance | 4.24 mV, 1.98 LSB | 0.21 mV, 0.10 LSB |

The second half of this table is the reason to extract resistance. With capacitance only, the old cell looked perfectly balanced. Its two halves are not mirror images, though, and once wire resistance is included they differ by 4 mV. The new cell is symmetric by construction.

The noise is higher than the 0.098 LSB reported earlier for the old cell. That number came from a capacitance-only netlist. With the present extraction and test bench the old cell gives 328 µV (0.153 LSB) and the new cell 284 µV (0.132 LSB). This is inside the 0.2 LSB limit but misses the preferred 0.1 LSB. In a trial, 5 fF added to each integration node lowered the noise by about 15%. Reaching the preferred value therefore needs more capacitance on these nodes and larger trim capacitors to keep the trim range. That is a circuit change and was left out of this layout round.

The nominal offset of 0.21 mV is mostly an artefact of how the extractor cuts wires into RC segments. The mirror image of the same layout extracts to −0.28 mV, which leaves about −0.03 mV for the layout itself. Contacting the gate straps of the input pair at both ends reduced this effect from 0.52 mV.

| Item (S3_trim7, extraction with resistance) | Result | Preferred target |
| --- | ---: | ---: |
| Input-referred noise, RMS | 284 µV, 0.132 LSB | ≤ 0.1 LSB |
| Nominal offset | 214 µV, 0.10 LSB | ≤ 0.25 LSB |
| Mismatch offset sigma (200 Monte Carlo runs, untrimmed) | 3.36 mV, 1.56 LSB | — |
| Worst offset after trim (40 mismatch samples) | 110 µV, 0.051 LSB | ≤ 0.1 LSB |
| Trim step, trim range | 0.09 LSB, ±6.0 LSB | — |
| Decision delay (in the full post-layout ADC, TT) | 99–164 ps | — |
| Layout | 39.20 µm × 7.41 µm | DRC clean, LVS correct |

**Calibration** With the inputs shorted, the trim code is searched from the largest bit down. A bit is kept when it flips the decision, and the lowest three bits are refined once at the end. The weights are sub-binary, and the largest gap between adjacent reachable thresholds is 0.19 LSB.

![Comparator noise fit, threshold shift of each trim bit, and offset of 40 mismatch samples before and after trim](data/s3_comparator.png)

![Layout of the comparator and its two 6-bit trim arrays](data/s3_layout_cmp.png)

These numbers come from the extracted netlist of the comparator cell alone, loaded with the 11 bit latches and the idle detector it drives in the core.

## CDAC

The circuit follows Fig. 6 and Fig. 7 of the paper. The MSB segment is 32, 16, 8, 4, 2, 1, the bridge is 2C, and the LSB segment is 16, 8, 4, 2, 1, 1. The unit capacitor matches the paper and is not enlarged to buy noise margin. The CDAC itself is the sampling capacitor; there is no separate one.

Every bottom plate has two switches: an input switch, and a reference selector that picks VDD, VCM or VSS.

| Phase | Top plate | Bottom plates |
| --- | --- | --- |
| Sampling | Tied to VCM | All tied to the input through their input switches |
| End of sampling | Opens first; this instant takes the sample | Leave the input 1 ns later and go to VCM |
| Conversion | Floating, drives the comparator | After each decision, one group goes to VDD or VSS |

| Item | Value |
| --- | --- |
| Unit capacitor | MOM, M3–M7, 8 × 8 fingers, 6.16 fF |
| MSB segment, bridge, LSB segment | 63 units, 2 units, 32 units |
| Switched groups | 6 in the MSB segment and 4 in the LSB segment, for the first 10 decisions. The final 1C and 1C are sampled but never switched |
| Sampling capacitance per side | 64.9 units seen at the top plate, 400 fF |
| Units per side | 97 active, 55 dummy, in a complete 8 × 19 rectangle |
| Input switches | Transmission gates, one per group, with 8, 4, 2 or 1 fingers according to the group size |
| Array layout | 27.57 µm × 46.50 µm |

The paper does not say whether the last two 1C capacitors are switched. This design treats them as unswitched, because 11 decisions need only 10 switched groups.

![Assignment of every unit capacitor in one array](data/s3_cdac_map.png)

![Layout of the P-side capacitor array and its routing](data/s3_layout_cdac.png)

**Calibration** The LSB segment is attenuated through the bridge capacitor, and the parasitic capacitance on its top plate changes the LSB weights by a few percent. Plain binary decoding therefore gives only 8.803 bit. The output is written as a weighted sum of the 11 bits `D10`–`D0`. The weights are solved by least squares against a known sine in a calibration sequence and then applied unchanged to a separate evaluation sequence.

| Output bit | Ideal weight | Extracted weight | Deviation |
| --- | ---: | ---: | ---: |
| D10 | 32.000 | 32.000 | reference |
| D9 | 16.000 | 15.927 | −0.5% |
| D8 | 8.000 | 7.974 | −0.3% |
| D7 | 4.000 | 3.983 | −0.4% |
| D6 | 2.000 | 2.027 | +1.3% |
| D5 | 1.000 | 1.002 | +0.2% |
| D4 | 0.941 | 0.954 | +1.4% |
| D3 | 0.471 | 0.482 | +2.5% |
| D2 | 0.235 | 0.228 | −2.9% |
| D1 | 0.118 | 0.118 | +0.5% |
| D0 | 0.059 | 0.067 | +14.0% |

| Evaluation sequence, in band | ENOB | SNDR |
| --- | ---: | ---: |
| Binary weights | 8.803 bit | 54.75 dB |
| Calibrated weights | 12.000 bit | 74.00 dB |

## SAR logic and sequencer

Static CMOS. Each decision is stored in a dual-rail latch, and a reference selector then moves the bottom plates of the matching group from VCM to VDD or VSS. During sampling all three paths of every selector are off, so only the input switches drive the bottom plates. The logic needs no calibration.

The latch of each decision must open for exactly one comparison. Earlier versions took these 11 enable signals from the testbench. They now come from an on-chip sequencer, a chain of 11 small stages that hand a token from one stage to the next:

1. Reset puts the token in stage 0, so only latch 0 is open.
2. The comparator fires and latch 0 stores the result.
3. The comparator returns to reset. An idle detector sees `CLK` low and both comparator outputs low.
4. Stage 0 sees "my bit is stored" and "comparator idle", closes latch 0 and hands the token to stage 1.

The handover waits for the comparator to be idle, so one comparator pulse can never fall through two latches. The testbench now supplies only the comparator clock `CLK` and the two sampling clocks `CLKS1` and `CLKS2`.

| Item | Value |
| --- | --- |
| Content | 11 bit latches (330 MOS), 10 reference selectors (200 MOS), sequencer with idle detector (186 MOS), input and top-plate reset switches (56 MOS) |
| Layout | 9 logic row pairs plus 1 switch row pair, 43.4 µm × 38.8 µm |
| Time per decision | 6.5 ns |
| Latch delay (comparator output to latch output, TT) | 104–119 ps |
| Token ready before the next clock edge (TT) | 2202–2228 ps |
| Functional check | In 2,088 post-layout conversions every output is at a valid level and is the exact complement of its internal counterpart |

The interconnect of this block is long, so its timing was checked on the extracted netlist in all five corners. Each corner runs 8 full conversions. "Race margin" is the time between the latch output and the earliest moment the token could move on; "token margin" is the time the next token is ready before the next clock edge. Both must stay positive. "Code error" compares the output codes, decoded with nominal weights, with the sampled input. Its unit is one unit capacitor, so a wrong decision in the MSB segment would show up as 1 or more.

| Corner | Comparator delay | Latch delay | Race margin | Token margin | Code error, RMS | Failed conversions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| TT | 178 ps | 121 ps | 138 ps | 2.17 ns | 0.06 | 0 |
| SS | 232 ps | 157 ps | 177 ps | 2.10 ns | 0.19 | 0 |
| FF | 147 ps | 96 ps | 112 ps | 2.22 ns | 0.06 | 0 |
| SF | 203 ps | 126 ps | 138 ps | 2.18 ns | 0.11 | 0 |
| FS | 187 ps | 117 ps | 140 ps | 2.17 ns | 0.06 | 0 |

![Waveforms of one post-layout conversion: bottom plates following the input and then switching to the references, top plates converging, clock and comparator outputs, sequencer tokens and 11 bit latches](data/s3_conversion.png)

![Layout of the SAR logic, the reference selectors, the sequencer and the switch row on top](data/s3_layout_logic.png)

## Whole-ADC results

![FFT of the digitally calibrated post-layout bit stream of S3_core10, C + CC netlist, with transient noise, 10 MS/s, OSR 8](data/s3_fft.png)

![Full layout of S3_core10, 104.94 um by 46.50 um: capacitor arrays on both sides, logic, sequencer and switches in the middle, comparator on top](data/s3_layout.png)

Two independent bit streams at 10 MS/s with comparator trim code 0. The calibration sequence is used only to solve the weights, and the evaluation sequence only to compute the metrics.

| Sequence | Points | Input frequency | Differential amplitude |
| --- | ---: | ---: | ---: |
| Calibration | 128 | 234.375 kHz | 1.075 V |
| Evaluation | 256 | 507.8125 kHz | 1.07 V |

| Evaluation sequence after digital calibration | SNDR (dB) | ENOB (bit) | SFDR (dBc) |
| --- | ---: | ---: | ---: |
| Schematic, in band | 70.19 | 11.368 | 75.22 |
| C + CC netlist, in band | 74.00 | 12.000 | 77.33 |
| C + CC netlist, in band, transient noise on, seed set 0 (the FFT above) | 71.21 | 11.537 | 79.33 |
| C + CC netlist, in band, transient noise on, seed set 1 | 70.35 | 11.393 | 75.31 |
| C + CC netlist, in band, transient noise on, seed set 2 | 70.93 | 11.491 | 79.14 |
| C + CC netlist, in band, transient noise on, seed set 3 | 71.66 | 11.611 | 78.28 |
| C + CC netlist, in band, transient noise on, four sets combined | 71.01 | **11.504** | 75.31 |
| C + CC netlist, full Nyquist band | 61.25 | 9.883 | 69.97 |
| C + CC netlist, full Nyquist band, transient noise on, seed set 0 | 60.11 | 9.693 | 74.64 |
| R + C + CC netlist, in band | 72.16 | 11.695 | 77.79 |
| R + C + CC netlist, in band, transient noise on, one set | 70.15 | 11.361 | 77.05 |

"Four sets combined" averages the noise-plus-distortion power of the four sets before converting to ENOB; its SFDR is the worst of the four.

With the same set of noise seeds, the noisy ENOB on the R + C + CC netlist is 0.18 bit lower than on the C + CC netlist, slightly below the 11.39–11.61 bit range of the four seed sets on the C + CC netlist. With noise off the two netlists also differ by 0.30 bit in band, while their full-Nyquist ENOB is almost the same (9.88 and 10.02 bit): there are only 15 in-band bins, and which of them the quantization error falls into changes slightly with the netlist. This single comparison shows a gap of 0.2–0.3 bit, but it cannot yet separate how much of it comes from the parasitic resistance and how much from this scatter.

From the four combined sets on the C + CC netlist, transient noise adds about 0.42 mV RMS referred to the input. Because the CDAC samples the input itself, the full signal appears on the top plate, and comparator noise is multiplied by only 1.10 when referred to the input, about 0.31 mV. Sampling kT/C noise is about 0.16 mV. The two add up to 0.35 mV, the same order as the simulated value.

## Noise-shaping loop (stage 4, schematic simulation)

Three parts from Fig. 6, 9 and 10 of the paper are added around the SAR core: second-order error feedback (EF), sampling-noise cancellation (SNC) and a first-order CIFF path. All three share one floating-inverter dynamic amplifier (FIDA). This stage stops at schematic level and comes in two steps: `S4_ns1` adds EF and SNC, `S4_ns2` adds CIFF.

```mermaid
flowchart LR
  IN["Differential input"] --> DAC["Bridge CDAC<br/>400 fF, also the sampling capacitor"]
  DAC --- CEF["CEF 1.12 pF<br/>in series between top plate and VX1"]
  CEF --> X(("VX1"))
  X --> CINT["CINT 197 fF<br/>in series, CIFF integrating capacitor"]
  CINT --> CMP["Comparator"]
  CMP --> LOG["SAR logic<br/>11 decisions"]
  LOG --> DAC
  X --> AMP["FIDA<br/>gain about 15.5"]
  AMP -- "end of sampling: sampling error" --> CSNC["CSNC"]
  AMP -- "after the conversion: residue" --> FIR["CFIR1, CFIR2a/b"]
  AMP -- "after the conversion: residue" --> CIIR["CIIR"]
  CSNC -- "put across CEF during the conversion" --> CEF
  FIR -- "put across CEF during the conversion" --> CEF
  CIIR -- "put across CINT during the conversion" --> CINT
```

**Operation.** One conversion takes 100 ns and the FIDA fires twice.

1. Sampling. The top plate and VX1 are tied to VCM while the bottom plates follow the input. When `CLKS1` falls the top plate is released; the kT/C noise and the sampling error are frozen and show up as a fixed voltage on VX1.
2. Extraction of the sampling error. The bottom plates are still connected to the input. The FIDA fires for the first time and stores the amplified error of VX1 on CSNC.
3. Conversion. CSNC, CFIR1 and the CFIR2 whose turn it is are put across CEF: CSNC cancels the sampling error, CFIR1 and CFIR2 carry the residues of the previous and the second-previous conversion and form `a1·e[n−1] − a2·e[n−2]`. Then the bottom plates leave the input and the 11 decisions run.
4. Extraction of the residue. After the conversion VX1 holds the residue `e[n]`. The FIDA fires a second time and stores it on CFIR1, on the other CFIR2 and on CIIR.
5. During the next conversion CIIR shares its charge with CINT. CINT sits in series between VX1 and the comparator, so the comparator sees the residue plus a leaky integral of the earlier residues.

The noise transfer function is `NTF = (1 − a1·z⁻¹ + a2·z⁻²) · (1 − p·z⁻¹) / (1 − (p − c)·z⁻¹)`. The first factor comes from EF, the second from CIFF, and `p` is the pole of the CIFF integrator.

![One conversion: testbench clocks, top plate and VX1, residue and comparator input, FIDA output and reservoir voltage](data/s4_timing.png)

| Clock (ns within the 100 ns cycle) | High | Purpose |
| --- | --- | --- |
| `CLKS1` | 0.1–16.6 | Top plate and VX1 tied to VCM; the falling edge freezes the sampling error |
| `CLKS2` | 0.6–30.1 | Bottom plates connected to the input |
| `CLKSNC` | 2.0–28.6 | CSNC connected to the FIDA output |
| `CLKAMP` | 17.0–29.0, 87.2–99.2 | FIDA fires |
| `CLKNS` | 29.2–85.8 | CSNC, CFIR and CIIR put across CEF and CINT |
| `CLK` | 11 pulses from 30.9, period 5 ns | Comparator clock |
| `CLKEX` | 86.2–98.8 | CFIR and CIIR connected to the FIDA output |

**Component values.** All capacitors are built from the unit capacitor of the CDAC (6.16 fF MOM) in parallel; the reservoir capacitors are MIM.

| Component | Paper | This design | Note |
| --- | ---: | ---: | --- |
| CEF | 1.12 pF | 182 units, 1.121 pF | |
| CFIR1 | 84 fF | 16 units, 98.6 fF | Raised from 14 units to make up for the attenuation by the parasitic capacitance of VX1 |
| CFIR2 (two, alternating) | 42 fF | 8 units, 49.3 fF | As above |
| CSNC | 42 fF | 8 units, 49.3 fF | Same as CFIR2 |
| Dummy load during the SNC firing | — | 32 units | Gives the FIDA the same load, and so the same gain, in both firings |
| CINT | 576 fF | 32 units, 197 fF | Same ratio as the paper, pole 0.94; smaller to load VX1 less |
| CIIR | 36 fF | 2 units, 12.3 fF | |
| CRSV | 2.8 pF MIM, 8 trim steps of 4% | Same | Nominal value is the fixed part plus 4 steps |
| Neutralisation capacitor CC | 6 fF | 1 unit, 6.16 fF | |
| FIDA load | 500 fF | 48 units between the outputs, 296 fF | |
| FIDA gain | 15 | 15.5 | After 11.6 ns |

The FIDA has the structure of Fig. 10 of the paper: two inverters (NMOS 4 µm, PMOS 8 µm, 200 nm long) supplied from floating reservoir capacitors, cross-coupled neutralisation capacitors between inputs and outputs, and an 8-bit trim `TR0`–`TR7` of the reservoir. Simulated alone, its input-referred noise is 29.5 µV RMS and each firing takes 1.17 pC.

`S4_ns1` and `S4_ns2` have the ports of `S3_core11` plus four clocks `CLKNS`, `CLKEX`, `CLKSNC` and `CLKAMP` and the trim bits `TR0`–`TR7`, 43 ports in total. The SAR logic, comparator, reference selectors and sequencer are the cells of stage 3. The CDAC differs in one point: the 11th decision also switches a 1C capacitor, so that VX1 holds the complete residue after the last decision.

### Simulation results

The evaluation sequence has 512 points at 136.7 kHz and −0.24 dBFS; TT, 27 °C, 1.1 V. The digital weights come from an in-band least-squares fit to a calibration sequence, one calibration per step, and are applied unchanged to the evaluation sequences. Evaluation sequences without noise use a noise-free calibration sequence (1024 points, 107.4 kHz); those with noise use calibration sequences with noise (four records of 512 points at 97.7 kHz, fitted together). Shaped quantisation noise is not periodic within the record, so the fit and the spectra use a Hann window. Results with noise average the noise power over several sets of noise seeds.

![Output spectra of four configurations, transient noise off (left) and on (right)](data/s4_fft.png)

![Calculated and simulated in-band SNDR of each configuration](data/s4_summary.png)

| Configuration | SNDR without noise: calculated | simulated | SNDR with noise: calculated | simulated | SNR with noise | ENOB with noise | Seed sets |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| SAR | 72.1 dB | 72.2 dB | 69.3 dB | 68.5 dB | 68.7 dB | 11.09 bit | 1 |
| SAR + SNC | 72.2 dB | 73.3 dB | 69.7 dB | 69.7 dB | 71.4 dB | 11.28 bit | 1 |
| SAR + EF | 96.7 dB | 87.2 dB | 78.6 dB | 79.5 dB | 80.1 dB | 12.91 bit | 2 |
| SAR + EF + SNC (`S4_ns1`) | 97.6 dB | 97.7 dB | 84.9 dB | **82.7 dB** | 82.9 dB | **13.45 bit** | 4 |
| SAR + EF + SNC + CIFF (`S4_ns2`) | 110.8 dB | 96.9 dB | 85.2 dB | **83.7 dB** | 84.3 dB | **13.60 bit** | 4 |

"Calculated" is a behavioural model. Its loop coefficients are fitted to the residues of the noise-free simulation, and it has four noise sources: sampling kT/C noise of 143 µV on VX1, 29.5 µV per FIDA firing, 284.5 µV of comparator noise, and the kT/C noise of the switched capacitors CFIR and CSNC (estimated from the capacitances, see the noise sources below). The rows SAR, SAR + SNC and SAR + EF are `S4_ns1` with the corresponding clocks held off.

| Loop coefficients (fitted to the residues) | a1 | a2 | CIFF pole p | CIFF gain | Gain from the input to VX1 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ideal | 2 | 1 | 0.94 | — | — |
| `S4_ns1` | 1.920 | 1.005 | — | — | 0.665 |
| `S4_ns2` | 1.935 | 0.990 | 0.916 | 14.0 | 0.636 |

**Step 1: EF and SNC**

- EF does what the calculation says. Without noise the in-band SNDR rises from 72.2 dB to 97.7 dB, a gain of 25.5 dB; the calculation also gives 25.5 dB. With noise, EF alone adds 10.9 dB against a calculated 9.3 dB.
- Without noise, SAR + EF simulates 9.5 dB below the calculation. This is a calibration effect, not a loop effect: the weights were calibrated with SNC on, and turning SNC off moves the sampling instant and changes the static error. With weights of its own this configuration reaches 99.9 dB.
- SNC does less than calculated. With noise it adds 3.3 dB; the calculation gives 6.3 dB and the paper measured 6 dB. Each of the two simulated values scatters by about ±1 dB between seeds; the rest of the difference comes from the noise sources below.

**Step 2: CIFF**

- Without noise the SNR rises from 98.5 dB to 101.9 dB, only 3.4 dB against a calculated 13 dB, and the SNDR drops by 0.8 dB because of the third harmonic (−99 dBc). The residue carries about 10 µV of error that the loop does not shape: a static error from leakage of the floating nodes at large swing, and leakage at the comparator input node, which is shaped to second order only. Once CIFF has pushed the quantisation noise below this error, a higher order no longer shows.
- With noise the SNDR rises by 0.9 dB and the SNR by 1.3 dB against a calculated 0.3 dB; the difference lies within the scatter between seeds (about ±1 dB). A small gain is expected: the in-band floor is now set by thermal noise that is not shaped, and third-order shaping only lowers quantisation and comparator noise.

**Where the noise comes from**

To find what sets the floor with noise, `S4_ns1` was simulated with the transient noise of one group of devices at a time, one evaluation sequence each. The table gives the in-band noise referred to the input (RMS), without harmonics and with the floor of the noise-free record subtracted. The estimates follow from the capacitances and the loop coefficients (kT/C). Values from a single set of seeds scatter by about ±12%.

| Devices with noise | Estimated | Simulated | Third harmonic |
| --- | ---: | ---: | ---: |
| FIDA, both firings | 21.9 µV | 30.1 µV | −103 dBc |
| Comparator, shaped by EF | 8.5 µV | 18.8 µV | −100 dBc |
| Input switches and top-plate switch | — | 15.6 µV | −106 dBc |
| Reference selectors | — | 7.8 µV | −108 dBc |
| EF block: reset switch of VX1, what SNC leaves | 11.5 µV | 16.0 µV | −107 dBc |
| EF block: switches that sample CFIR and CSNC | 13.8 µV | 25.2 µV | −99 dBc |
| EF block: switches that put CFIR and CSNC across CEF | 27.2 µV | 38.7 µV | −78 dBc |
| EF block in total (four seed sets) | 32.6 µV | 48.1 µV | −82 dBc |
| Everything except the EF block | — | 30.5 µV | −92 dBc |
| All devices (four seed sets) | 40.2 µV | 52.2 µV | −88 dBc |

- The floor is set by the switched capacitors of the EF block, followed by the FIDA. The largest term is the kT/C noise left when the sharing switches open at the end of the conversion. They open before the residue is extracted, so this noise is stored on CFIR together with the residue and comes back in the next conversions through `a1·z⁻¹ − a2·z⁻²`. The in-band gain of that transfer function is about 1, so the noise is not shaped. The estimate has two parts: the charge redistributed on CEF (28 µV, full bandwidth at VX1) and the charge on the plate parasitics of the capacitors (43 µV for 8 fF per plate).
- A first calculation with sampling kT/C, FIDA and comparator noise only gave 89.6 dB. That is the level of the noise budget in the appendix of the paper (0.62 nV² in total, about 89 dB), while the paper measured an SNR of 85.1 dB. With the kT/C of the switched capacitors included the calculation gives 84.9 dB; the simulated SNR is 82.9 dB.
- The simulation is still about 2 dB above the estimate. The estimate is first order: the FIDA noise is that of the stand-alone testbench, the sampling switches are taken without plate parasitics, and the comparator noise is the post-layout value.

**The calibration sequence needs noise as well**

The third harmonic in the last column of the noise table appears when the data are rebuilt with weights from the noise-free calibration. With the noise of the sharing switches on, the effective weights of the upper bits shift by 0.1–0.4 mV. Weights from a noise-free calibration do not contain this shift, so it shows up as a third harmonic in data with noise and puts the SNDR 1–2.5 dB below the SNR.

The shift is almost proportional to the noise bandwidth of the simulation (with the noise of the EF block only, the third-harmonic amplitude is 41, 84 and 186 µV for a bandwidth of 10, 30 and 60 GHz). It is wide-band noise rectified by the non-linear switches, and its simulated size cannot be taken as the value on silicon. The noise of the switched capacitors itself has nearly converged (32, 48 and 57 µV for the same three bandwidths; all other simulations use 30 GHz). The shift is static, so weights fitted to calibration data with noise absorb it, and calibration data of a real chip always contain noise.

| Evaluation sequences with noise, four seed sets | Weights from the noise-free calibration | Weights from the calibration with noise |
| --- | ---: | ---: |
| `S4_ns1`: SNDR, SFDR | 82.2 dB, 88.4 dBc | 82.7 dB, 91.7 dBc |
| `S4_ns2`: SNDR, SFDR | 81.7 dB, 85.9 dBc | 83.7 dB, 91.5 dBc |

**Problems met in the design**

| Symptom | Cause | Remedy |
| --- | --- | --- |
| The FIDA gain differs between the two firings, so SNC does not cancel exactly | The first firing drives CSNC only, the second CFIR1 and CFIR2: different loads | A dummy load of 32 units during the SNC firing |
| a1 is only 1.44 once CIFF is added | The plate of CIIR that had sampled the FIDA output was connected to VX1, and its parasitic injected the opposite charge into VX1 | The two plates of CIIR are swapped, CINT and CIIR shrink to 32 and 2 units, and the trim code becomes 6: a1 returns to 1.94 |
| A static error of −130 µV near full scale, starting above 0.68 of full scale | At the start of the conversion the top plate and VX1 float at a large swing; switches that are off and the gates of the input devices leak | First decision moved to 0.8 ns after the bottom plates switch; top-plate switch 200 nm long; reset switch of VX1 halved. The error drops to about −30 µV |
| A noise-free "floor" at 89–93 dB | An analysis effect: shaped quantisation noise is not periodic, and a rectangular window leaks about −105 dBc per bin | Hann window for fits and spectra; the circuit is unchanged |
| A third harmonic of −88 dBc with noise | See the previous section | Noise is on in the calibration sequence as well |

**Comparison with the paper**

| | Paper (measured) | This design, `S4_ns2` (schematic simulation) |
| --- | ---: | ---: |
| SNDR | 84.8 dB | 83.7 dB |
| SNR | 85.1 dB | 84.3 dB |
| ENOB | 13.8 bit | 13.60 bit |
| Power | 119 µW | 59.7 µW, without clock generation and references |
| SNR from the noise budget | About 89 dB | 84.9–85.2 dB (kT/C of the switched capacitors included) |

## Layout of the noise-shaping SAR (stage 5)

This stage draws the stage-4 schematic as a layout and simulates it after extraction. It has two steps. The layout of `S3_core11` is first adapted to the SAR part of stage 4 (`S5_sar`). Once that meets the stage-3 requirement after extraction, the noise-shaping loop is added above it (`S5_core`). Both are new cells; the schematics and layouts of `S3_*` and `S4_*` are unchanged.

### SAR core `S5_sar`

The SAR part of stage 4 differs from `S3_core11` in three places. The 11th decision also switches a 1C capacitor (11 switched groups of 32, 16, 8, 4, 2, 1, 16, 8, 4, 2, 1 units plus one unswitched unit), there are 11 reference selectors instead of 10, and the top-plate switches have a 200 nm channel. The layout changes as little as possible: the 9 logic rows, the comparator, the active units of the capacitor arrays and the M4 trunks through the logic stay at their coordinates.

![Layout of S5_sar, 105.34 um by 51.80 um. One row is added at the bottom; the rest is that of S3_core11](data/s5_sar_layout.png)

| Place | Change |
| --- | --- |
| Capacitor arrays | Still 8 × 19 cells with one ring of dummies, at the same place. The first unswitched unit becomes group 10; the two units of group 4 that shared its row move to two free cells of the top row |
| Inner edge of the arrays | One more trunk per side for the bottom plates of group 10, so each array sits 0.2 µm further out |
| New row at the bottom | Reference selector of group 10, the two top-plate switches (200 nm channel, too long for the switch row) and their inverter |
| Switch row | The top-plate switches leave; one input switch per side for group 10 comes in |
| Top-plate tracks in the new row | They get routing tracks of their own at the far end. At first they ran next to the reference line of group 10 and coupled 1.1 fF to it; now 0.009 fF |

| Verification (corners other than TT check function only) | Result |
| --- | --- |
| DRC after fill, LVS against the schematic netlist | Clean, correct |
| Five process corners, R + C + CC netlist, 8 conversions each | All correct. Comparator decision time 179 ps at TT, 252 ps at SS, 145 ps at FF, 179 ps at SF, 180 ps at FS |

| In-band ENOB, C + CC netlist, TT | Noise off | Transient noise on |
| --- | ---: | ---: |
| 256-point evaluation sequence | 12.10 bit | **11.61 bit** (four sets of noise seeds combined; single sets 11.49–11.93 bit) |
| 1024-point evaluation sequence | 11.63 bit | 11.36 bit |
| Same 1024-point sequence on `S3_core11` | 11.52 bit | 11.25 bit |

![Output spectrum of S5_sar after extraction, C + CC netlist, transient noise on](data/s5_sar_fft.png)

The results with noise are above the preferred 11.3 bit and not below `S3_core11`. The numbers include parasitic capacitance, coupling capacitance and transient noise. They do not include parasitic resistance or mismatch.

### Full layout `S5_core`

![Full layout of S5_core, 105.34 um by 136.10 um. S5_sar at the bottom; the FIDA and the loop switches right above the comparator with the reservoir capacitor (MIM) on top of them; one MOM capacitor array on each side](data/s5_layout.png)

| Block | Place and style |
| --- | --- |
| SAR core | `S5_sar` as it is, at the bottom, same coordinates |
| FIDA and loop switches | Right above the comparator and touching it, 8 transistor rows, mirror-symmetric about the comparator axis. From the bottom: FIDA, CIFF switches, CEF reset and FIR1 switches, FIR2a, FIR2b, SNC and dummy load, clock buffers of the FIDA, ping-pong select |
| Reservoir capacitor CRSV | MIM between M7 and M8. The 8 trim capacitors (0.112 pF each) lie over the 8 transistor rows; the fixed part is split into two rectangles (1.18 pF each) above them |
| Noise-shaping capacitor arrays | One on each side of the FIDA, 11 × 34 unit MOM capacitors, outer edges in line with the CDAC arrays. Drawn like the CDAC: the outermost ring is grounded dummies and free cells are filled with grounded dummies |
| Order inside an array, from the bottom | CINT, CIIR and the neutralisation capacitor, CFIR1, CFIR2a, CFIR2b, CSNC, dummy load, CEF (16 rows), grounded dummies (5 rows) |
| Wiring | The capacitor plates leave the arrays on M4 trunks at the inner edge (16 per side); the transistor rows reach the trunks on M5; the MIM plates come down to M6 in the gaps between the capacitors |

| Layout data | Value |
| --- | --- |
| Outline | 105.34 µm × 136.10 µm, 0.0143 mm², height to width 1.29 |
| DRC after fill, LVS against the schematic netlist | Clean, correct |
| Ports | Those of `S4_ns2`, 43 in total |
| Devices | 744 NMOS, 864 PMOS, 1064 unit MOM capacitors, 10 MIM capacitors |
| R + C + CC extraction | About 110,000 parasitic capacitors and 48,000 parasitic resistors |

Three remarks:

- There are 5 rows of grounded dummies at the top of each array. CEF went from 182 units to 144 during the iterations (next section) and the array outline was not shrunk again; it keeps the height of the MIM stack in the middle.
- There are no transistors under the two fixed MIM rectangles, so that silicon is empty. The 8 transistor rows only reach under the trim capacitors.
- The area is that of the outline of devices and wiring, 105.34 µm × 136.10 µm. The recognition layer of the MIM devices and the M8 fill inside it reach 8.6 µm beyond the top edge and are not counted.

### Effect of the parasitics and layout iterations

Three quantities of the loop are fitted from the residue: the gain `k` from the input to VX1, the error-feedback coefficients `a1` and `a2` (ideal 2 and 1), and the real step of the last bit (about 2.0 mV nominal, referred to the input). On the first layout all of them were far from the schematic.

| Version (C + CC netlist, noise off) | k | a1 | a2 | Step of the last bit |
| --- | ---: | ---: | ---: | ---: |
| Schematic `S4_ns2` | 0.636 | 1.935 | 0.990 | 2.0 mV |
| First: drawn with the capacitor values of the schematic | 0.49 | 1.57 | 0.77 | 5.2 mV |
| Second: no fill metal over the sensitive wires, neutralisation wire, top-plate tracks moved | 0.50 | 1.58 | 0.82 | 3.1 mV |
| Third: loop capacitor values adjusted | 0.49 | 1.86–1.97 | 1.00 | 3.4 mV |
| **Fourth (final)**: top-plate tracks on far-end tracks of their own | 0.504 | 1.932 | 0.9985 | 2.14 mV |

The cause is parasitic capacitance on a few floating nodes. Put back into the schematic as lumped capacitors, these parasitics reproduce the deviation of the layout.

| Node (final layout, per side) | Parasitic capacitance | Effect when added to the schematic |
| --- | ---: | --- |
| CDAC top plate | 56.6 fF, of which 29.3 fF to the supplies | k drops 8% |
| VX1 | 48.1 fF | k drops 9%, a1 and a2 drop 10% |
| Comparator input (behind CINT) | 22.4 fF | k drops 4%, a1 and a2 drop 6% |
| FIDA output | 48.2 fF | a1 and a2 drop 5–7% |
| Coupling from VX1 to the inverting FIDA output | 2.26 fF | a1 and a2 drop 5–6% (Miller effect) |

| Measure | How | Effect |
| --- | --- | --- |
| Fill exclusion | Fill-exclusion layers over the trunk channels and over the 6 rows of the FIDA; the density checks still pass | 10–14 fF less on each sensitive node |
| Neutralisation wire | A 16.5 µm piece of M4 on the non-inverting FIDA output runs next to the VX1 trunk | VX1 couples 2.19 fF to the non-inverting output, which nearly cancels the 2.26 fF to the inverting one |
| Top-plate tracks moved | See `S5_sar` | Step of the last bit back from 3.4 mV to 2.14 mV |
| Capacitor values | CEF 182 → 144 units, CFIR1 16 → 18, CFIR2 and CSNC 8 → 9, dummy load 32 → 36 | a1 and a2 back at 1.93 and 1.00 |

The capacitor values were changed only after rerouting alone did not reach the target. The new values live in the new cell `S5_ef`; `S4_ef` is unchanged. `k` did not recover and stays at 0.50 (schematic 0.64): the signal at VX1 is about 2 dB smaller while the noise of the FIDA and of the switched capacitors stays the same, so the SNDR with noise is expected about 2 dB below the schematic. The final simulation is 3.6 dB below it (83.7 dB to 80.1 dB).

The FIDA trim code was swept again on the final layout:

| Trim code | 4 | 5 | **6** | 7 | 8 |
| --- | ---: | ---: | ---: | ---: | ---: |
| a1 | 1.871 | 1.910 | 1.932 | 1.968 | 1.985 |
| a2 | 0.962 | 0.980 | 0.9985 | 1.025 | 1.038 |

### Loop waveforms (R + C + CC netlist)

![Waveforms of one conversion and the residue of 16 conversions: top plate and VX1, residue and comparator input, FIDA output and reservoir voltage](data/s5_timing.png)

| Netlist (16 conversions, noise off) | FIDA gain, first firing | Second firing | Residue RMS | Largest residue | FIDA output common mode |
| --- | ---: | ---: | ---: | ---: | ---: |
| Schematic | 6.33 | 14.39 | 0.75 mV | 1.47 mV | 549 mV |
| Final layout, C + CC | 5.68 | 13.36 | 0.73 mV | 1.48 mV | 578 mV |
| Final layout, R + C + CC | 5.70 | 13.11 | 0.84 mV | 1.44 mV | 573 mV |
| First layout, R + C + CC | 6.23 | 13.58 | 2.15 mV | 4.26 mV | 575 mV |

On the first layout the residue alternates in sign from one conversion to the next and reaches ±4.3 mV, with nearly three times the RMS of the schematic. On the final layout it stays within ±1.5 mV as in the schematic, and the parasitic resistance changes little: the loop works on the R + C + CC netlist. Clocks and timing are those of stage 4.

### Performance (C + CC netlist)

Sample rate 10 MS/s, TT, 27 °C, 1.1 V, FIDA trim code 6. The digital weights come from an in-band least-squares fit on the calibration sequence and are applied unchanged to the evaluation sequence; evaluation sequences with noise use the weights of calibration sequences with noise. Fit and spectra use a Hann window. The numbers include parasitic capacitance, coupling capacitance and transient noise (30 GHz noise bandwidth). They do not include parasitic resistance or mismatch.

| Sequence | Points | Input frequency | Differential amplitude | Simulator accuracy | Purpose |
| --- | ---: | ---: | ---: | --- | --- |
| Calibration sequence | 1024 | 107.4 kHz | 1.075 V | Same as the evaluation sequence it serves | Digital weights. With conservative accuracy and noise there are two records (starting phases 90° apart, different noise seeds) that share one fit |
| Evaluation sequence | 1024 | 126.95 kHz | 1.07 V | moderate | Check against the target |
| Final evaluation sequence | 4096 | 129.39 kHz | 1.07 V | conservative | Final metrics and spectrum |

![Output spectrum of S5_core after extraction, 4096 points, C + CC netlist, conservative accuracy](data/s5_ns_fft.png)

| Evaluation sequence | Transient noise | SNDR | SNR | SFDR | ENOB |
| --- | --- | ---: | ---: | ---: | ---: |
| 1024 points, moderate | On, one set of seeds | 81.21 dB | 81.44 dB | 89.7 dBc | 13.20 bit |
| 4096 points, conservative | On, one set of seeds | **80.10 dB** | 80.46 dB | 91.1 dBc | **13.01 bit** |
| 4096 points, conservative | Off | 93.80 dB | 94.95 dB | 100.2 dBc | 15.29 bit |

With 4096 points and conservative accuracy the ENOB is 13.01 bit: the minimum of 13 bit is met, 13.5 bit is not. SNR and SNDR differ by 0.4 dB, so noise is the limit, not distortion. The result is 1.1 dB below the 1024-point record with moderate accuracy. The two records differ in simulator accuracy and in noise seeds, and each has a single set of seeds (the in-band noise power scatters by about ±0.5 dB and ±0.3 dB), so the data cannot tell how much of the 1.1 dB comes from accuracy and how much from the seeds.

The 93.80 dB without noise is set by what the blend at the joints leaves behind (see below), not by the quantisation noise of the circuit; a continuous 256-point record reaches 100.7 dB.

**Weights need the same simulator accuracy as the record**

The two accuracy settings give slightly different effective bit weights (0.04 mV to 0.12 mV for D9 to D3). Weights from the moderate calibration sequence applied to the conservative record leave a third harmonic at −84 dBc; with weights from conservative calibration sequences it drops to −91 dBc. The two conservative calibration records, used alone or together, agree within 0.4 dB.

| Weights applied to the conservative 4096-point record | SNDR | Third harmonic |
| --- | ---: | ---: |
| Moderate calibration sequence with noise, one record | 78.89 dB | −84.0 dBc |
| Conservative calibration sequence with noise, first record | 79.92 dB | −90.9 dBc |
| Conservative calibration sequence with noise, second record | 79.75 dB | −92.5 dBc |
| Conservative calibration sequence with noise, both records (used) | 80.10 dB | −91.1 dBc |

| Loop coefficients (fitted from the residue of a record without noise) | k | a1 | a2 | CIFF pole | CIFF gain |
| --- | ---: | ---: | ---: | ---: | ---: |
| Schematic `S4_ns2` | 0.636 | 1.935 | 0.990 | 0.916 | 14.0 |
| Layout `S5_core`, 4096 points, conservative | 0.508 | 1.963 | 0.995 | 0.891 | 12.7 |

The fit for the layout has two terms more than the one for the schematic: an offset that alternates because the two CFIR2 capacitors take turns (about 0.25 mV), and a small third tap (−0.034, not a designed path). The values 0.504, 1.932 and 0.9985 given for the fourth layout version above come from the same fit on a 256-point record with moderate accuracy.

| | Paper (measured) | Schematic simulation `S4_ns2` | Post-layout simulation `S5_core` |
| --- | ---: | ---: | ---: |
| SNDR | 84.8 dB | 83.7 dB | 80.10 dB |
| SNR | 85.1 dB | 84.3 dB | 80.46 dB |
| ENOB | 13.8 bit | 13.60 bit | 13.01 bit |
| Power | 119 µW | 59.7 µW | 97.1 µW |

The power comes from waveform runs of 16 conversions (97.1 µW on the C + CC netlist, 96.3 µW on the R + C + CC netlist) and excludes clock generation and the reference. What the layout adds over the schematic is the charging of wire and plate parasitics.

**Records simulated in pieces, blended at the joints**

With conservative accuracy one conversion with noise takes 21 s to 25 s to simulate, and the circuit is too small for APS multithreading to help (8 threads are only 1.3 times faster). A continuous 4096-point run would take more than a day, so long records are cut into pieces that run in parallel, each behind 60 warm-up conversions. The 4096-point record ran as 32 single-threaded pieces in 1 h 18 min.

Pieces of a noise-shaped record cannot simply be put end to end. The loop keeps its last two quantisation errors; a piece that starts from its own warm-up does not continue the piece in front of it, and every joint leaves an error that is not shaped. Instead, the last 16 warm-up conversions of every piece repeat the end of the piece in front of it, and the two are blended over these 16 samples with raised-cosine weights. Where two pieces are averaged their noise power drops by a factor that follows from the weights, and the analysis divides it out again (0.28 dB for 1024 points in 16 pieces, 0.14 dB for 4096 points in 32 pieces). A plain SAR has no such memory, so the pieces of the `S5_sar` records are joined directly.

| In-band SNDR | One continuous run | Pieces joined directly | Pieces blended |
| --- | ---: | ---: | ---: |
| 256 points, noise off, 4 pieces | 100.7 dB | 81.3 dB | 98.1 dB |
| 1024 points, noise on, 16 pieces | — | 72.3 dB | 81.5 dB (81.2 dB after the correction) |

The error left by the blend is about −94 dBc, some 13 dB below the noise floor with noise on. The 93.80 dB of the 4096-point record without noise is this level.

The layout generators and simulation drivers of this stage contain site-specific and PDK-specific paths and are not part of this public repository, like those of stage 3. The bit streams, the waveforms and the MATLAB analysis are: `data/s5_sar.m` and `data/s5_sar_long.m` for the SAR core, `data/s5_timing.m` for the loop waveforms, `data/s5_ns.m` for calibration, metrics and the spectrum.

## Not covered yet

- ENOB is simulated at TT, 27 °C only. The other four corners are checked for correct conversion, not for ENOB. No temperature or supply sweeps.
- Monte Carlo covers comparator mismatch only, not CDAC capacitor mismatch or the whole ADC.
- The comparator clock `CLK` and the two sampling clocks `CLKS1` and `CLKS2` still come from the testbench, and so do the four clocks of the noise-shaping loop. No on-chip calibration logic.
- The ENOB of the noise-shaping SAR is simulated on the C + CC netlist at TT only. On the R + C + CC netlist only the waveforms of 16 conversions were checked, not the ENOB. The five process corners were checked for function on `S5_sar` only, not with the loop. The trim code of the FIDA was chosen at TT.
- In the layout the gain from the input to VX1 is 0.50 instead of 0.64 in the schematic. To first order this costs about 2 dB, the largest single reason why the ENOB stays below 13.5 bit. The post-layout result is 3.6 dB below the schematic simulation in total; the remaining 1.6 dB has not been broken down. No iteration has targeted k yet; options are to cut the parasitics on the top plate and on VX1 further, or to scale up CEF.
- The 1024-point and 4096-point records are simulated in pieces and blended at the joints, not in one continuous run, and each result with noise comes from a single set of noise seeds.
- `S5_core` has a height-to-width ratio of 1.29 and is not square, and the silicon under the two fixed MIM rectangles is empty.
- The floor is set by the kT/C noise of the switched capacitors, and no design iteration has targeted it yet. Options are to scale up CEF together with CFIR and CSNC, to raise the FIDA gain, or to build CFIR and CSNC from MIM capacitors with less plate parasitic.
- The input switches are plain transmission gates without bootstrapping, and the testbench drives them from an ideal voltage source.

## Files

| Path | Content |
| --- | --- |
| `data/` | Bit-stream and waveform CSV files, MATLAB scripts, figures, metric tables |
| `design/sar65.py`, `design/check.py` | Netlist generation and checks of the schematic stage |
| `prompt.md` | Project requirements (Chinese) |
