# JSSC2021 · 65 nm SAR ADC layout and post-layout simulation

![FFT of the digitally calibrated post-layout bit stream of S3_core10, C + CC netlist, with transient noise, 10 MS/s, OSR 8](data/s3_fft.png)

![Full layout of S3_core10, 104.94 um by 46.50 um: capacitor arrays on both sides, logic, sequencer and switches in the middle, comparator on top](data/s3_layout.png)

| Key metric | Value |
| --- | --- |
| Process and supply | TSMC 65 nm CMOS, 1.1 V |
| Architecture | Differential bridge-CDAC SAR, 11 decisions, input sampled directly on the CDAC bottom plates, on-chip sequencer, no noise shaping yet |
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

Steps 5 and 6 on the R + C + CC netlist each come from a single set of noise seeds. Their difference of 0.25 bit is about as large as the scatter between seed sets (11.39–11.61 bit on the C + CC netlist).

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

## Not covered yet

- ENOB is simulated at TT, 27 °C only. The other four corners are checked for correct conversion, not for ENOB. No temperature or supply sweeps.
- Monte Carlo covers comparator mismatch only, not CDAC capacitor mismatch or the whole ADC.
- The comparator clock `CLK` and the two sampling clocks `CLKS1` and `CLKS2` still come from the testbench. No on-chip calibration logic, no noise shaping.
- The input switches are plain transmission gates without bootstrapping, and the testbench drives them from an ideal voltage source.

## Files

| Path | Content |
| --- | --- |
| `data/` | Bit-stream and waveform CSV files, MATLAB scripts, figures, metric tables |
| `design/sar65.py`, `design/check.py` | Netlist generation and checks of the schematic stage |
| `prompt.md` | Project requirements (Chinese) |
