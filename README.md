# JSSC2021 · 65 nm noise-shaping SAR ADC layout and post-layout simulation

This project uses GPT-6.3 Astra and Claude Code (Fable 5.2) to reproduce the noise-shaping SAR ADC of the JSSC 2021 paper [doi: 10.1109/JSSC.2021.3108620](//doi.org/10.1109/JSSC.2021.3108620), from schematic to layout and post-layout simulation.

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

The requirement is an ENOB of at least 13 bit, preferably above 13.5 bit. The final layout reaches 13.01 bit with 4096 points and conservative accuracy: the minimum of 13 bit is met, 13.5 bit is not. Details are in [NS-SAR ADC results](#ns-sar-adc-results).

The SAR core alone (`S5_sar`) reaches 11.61 bit in band; see [Basic SAR ADC results](#basic-sar-adc-results).

One LSB is defined at 10 bits, 2.148 mV. C + CC means parasitic capacitance plus coupling capacitance; R + C + CC adds the parasitic resistance. The original requirements are in [prompt.md](prompt.md) (Chinese).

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

![Block diagram of the SAR core: input switches, bridge CDAC, comparator, SAR logic with sequencer and reference selectors, digital weight calibration](data/diagram_sar.png)

## Ports

The SAR core `S5_sar` has 31 ports. The complete converter `S5_core` has the same ports plus four clocks of the noise-shaping loop and the trim bits of the FIDA, 43 in total. All clocks come from the testbench.

| Port | Direction | Role |
| --- | --- | --- |
| `VINP`, `VINN` | analog input | Differential input, sampled directly on the bottom plates of the CDAC |
| `VCM` | reference input | Common-mode reference, 0.55 V |
| `VDD`, `VSS` | supply | 1.1 V supply and ground, also the positive and negative references of the CDAC |
| `CLKS1` | digital input | Sampling clock 1. While high, the top plates are tied to VCM and the latches and the sequencer are cleared. The falling edge is the sampling instant |
| `CLKS2` | digital input | Sampling clock 2. While high, the bottom plates are tied to the input through the input switches |
| `CLK` | digital input | Comparator clock, 11 pulses per conversion |
| `TP0`–`TP5`, `TN0`–`TN5` | digital input | Offset trim codes for the two sides of the comparator, active low |
| `D10`–`D0` | digital output | Results of the 11 decisions. `D10` is the first decision, the MSB. `D10` is 1 when `VINP` is above `VINN` |
| `CLKSNC` | digital input, `S5_core` only | Connects CSNC to the FIDA output, which stores the amplified sampling error |
| `CLKAMP` | digital input, `S5_core` only | Fires the FIDA, twice per conversion |
| `CLKNS` | digital input, `S5_core` only | During the conversion, puts CSNC and CFIR across CEF and CIIR across CINT |
| `CLKEX` | digital input, `S5_core` only | After the conversion, connects CFIR and CIIR to the FIDA output, which stores the amplified residue |
| `TR0`–`TR7` | digital input, `S5_core` only | Trim of the FIDA reservoir capacitor, thermometer code. A high bit connects one trim capacitor (0.112 pF, 4%) |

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

The data flow is: Python generators on the local PC, `scp` and `ssh` to the server, Virtuoso for schematics and layout, Calibre for DRC, LVS and extraction, Spectre for simulation, `scp` of the CSV files back, MATLAB for calibration, FFT and figures.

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

StrongARM latch. Random mismatch is far above the 0.5 LSB limit, so six small capacitors per side load the drains of the input pair and trim the offset to within 0.1 LSB. All transistors sit in one row pair that is mirrored about the centre line, and each trim switch sits right below its capacitor.

| Item (extraction with resistance) | Result | Preferred target |
| --- | ---: | ---: |
| Input-referred noise, RMS | 284 µV, 0.132 LSB | ≤ 0.1 LSB |
| Nominal offset | 214 µV, 0.10 LSB | ≤ 0.25 LSB |
| Mismatch offset sigma (200 Monte Carlo runs, untrimmed) | 3.36 mV, 1.56 LSB | — |
| Worst offset after trim (40 mismatch samples) | 110 µV, 0.051 LSB | ≤ 0.1 LSB |
| Trim step, trim range | 0.09 LSB, ±6.0 LSB | — |
| Slowest decision inside `S5_sar` (R + C + CC netlist) | 179 ps at TT, 145–252 ps over the five corners | — |
| Layout | 39.20 µm × 7.41 µm | DRC clean, LVS correct |

The noise is inside the 0.2 LSB limit but misses the preferred 0.1 LSB. Lowering it needs more capacitance on the two integration nodes and larger trim capacitors to keep the trim range; this circuit change was not made.

**Calibration** With the inputs shorted, the trim code is searched from the largest bit down. A bit is kept when it flips the decision, and the lowest three bits are refined once at the end. The weights are sub-binary, and the largest gap between adjacent reachable thresholds is 0.19 LSB.

![Comparator noise fit, threshold shift of each trim bit, and offset of 40 mismatch samples before and after trim](data/s3_comparator.png)

![Layout of the comparator and its two 6-bit trim arrays](data/s3_layout_cmp.png)

Apart from the decision time, these numbers come from the extracted netlist of the comparator cell alone, loaded with the 11 bit latches and the idle detector it drives in the core.

## CDAC

The circuit follows Fig. 6 and Fig. 7 of the paper: a 10-bit CDAC with 1 bit of redundancy. The MSB segment is 32, 16, 8, 4, 2, 1, the bridge is 2C, and the LSB segment is 16, 8, 4, 2, 1, 1, so the nominal attenuation of the LSB weights is 1/17 as in the paper. The unit capacitor matches the paper and is not enlarged to buy noise margin. The CDAC itself is the sampling capacitor; there is no separate one.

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
| Switched groups | 11, one per decision: 6 in the MSB segment (32 to 1) and 5 in the LSB segment (16 to 1). The last 1C is sampled but never switched |
| Sampling capacitance per side | 64.9 units seen at the top plate, 400 fF |
| Units per side | 97 active, 55 dummy, in a complete 8 × 19 rectangle with one ring of dummies |
| Input switches | Transmission gates, one per group |
| Array layout | 27.57 µm × 46.50 µm |

![Assignment of every unit capacitor in one array](data/s5_cdac_map.png)

**Calibration** The LSB segment is attenuated through the bridge capacitor, and the parasitic capacitance on its top plate changes the LSB weights by a few percent. Plain binary decoding therefore gives only 8.81 bit. The output is written as a weighted sum of the 11 bits `D10`–`D0`. The weights are solved by least squares against a known sine in a calibration sequence and then applied unchanged to a separate evaluation sequence.

| Output bit | Ideal weight | Extracted weight | Deviation |
| --- | ---: | ---: | ---: |
| D10 | 32.000 | 32.000 | reference |
| D9 | 16.000 | 15.923 | −0.5% |
| D8 | 8.000 | 7.967 | −0.4% |
| D7 | 4.000 | 3.985 | −0.4% |
| D6 | 2.000 | 2.003 | +0.1% |
| D5 | 1.000 | 0.996 | −0.4% |
| D4 | 0.941 | 0.949 | +0.9% |
| D3 | 0.471 | 0.476 | +1.3% |
| D2 | 0.235 | 0.238 | +1.3% |
| D1 | 0.118 | 0.121 | +2.6% |
| D0 | 0.059 | 0.063 | +6.4% |

| Evaluation sequence, in band, noise off | ENOB | SNDR |
| --- | ---: | ---: |
| Binary weights | 8.81 bit | 54.82 dB |
| Calibrated weights | 12.10 bit | 74.61 dB |

## SAR logic and sequencer

Static CMOS. Each decision is stored in a dual-rail latch, and a reference selector then moves the bottom plates of the matching group from VCM to VDD or VSS. During sampling all three paths of every selector are off, so only the input switches drive the bottom plates. The logic needs no calibration.

The latch of each decision must open for exactly one comparison. The 11 enable signals come from an on-chip sequencer, a chain of 11 small stages that hand a token from one stage to the next:

1. Reset puts the token in stage 0, so only latch 0 is open.
2. The comparator fires and latch 0 stores the result.
3. The comparator returns to reset. An idle detector sees `CLK` low and both comparator outputs low.
4. Stage 0 sees "my bit is stored" and "comparator idle", closes latch 0 and hands the token to stage 1.

The handover waits for the comparator to be idle, so one comparator pulse can never fall through two latches. The testbench supplies only the comparator clock `CLK` and the two sampling clocks `CLKS1` and `CLKS2`.

| Item | Value |
| --- | --- |
| Content | 11 bit latches (330 MOS), 11 reference selectors (220 MOS), sequencer with idle detector (186 MOS), input and top-plate switches (60 MOS) |
| Layout | 9 logic row pairs, 1 switch row pair, and 1 row pair at the bottom for the selector of the last group and the top-plate switches |
| Time per decision | 6.5 ns |

The interconnect of this block is long, so its timing was checked on the R + C + CC netlist in all five corners. Each corner runs 8 full conversions. "Race margin" is the time between the latch output and the earliest moment the token could move on; "token margin" is the time the next token is ready before the next clock edge. Both must stay positive. "Code error" compares the output codes, decoded with nominal weights, with the sampled input. Its unit is one unit capacitor, so a wrong decision in the MSB segment would show up as 1 or more.

| Corner | Comparator delay | Latch delay | Race margin | Token margin | Code error, RMS | Failed conversions |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| TT | 179 ps | 122 ps | 139 ps | 2.17 ns | 0.15 | 0 |
| SS | 252 ps | 158 ps | 178 ps | 2.10 ns | 0.29 | 0 |
| FF | 145 ps | 97 ps | 113 ps | 2.22 ns | 0.10 | 0 |
| SF | 179 ps | 126 ps | 138 ps | 2.18 ns | 0.15 | 0 |
| FS | 180 ps | 118 ps | 141 ps | 2.17 ns | 0.13 | 0 |

## Basic SAR ADC results

![Output spectrum of S5_sar after extraction, C + CC netlist, transient noise on](data/s5_sar_fft.png)

![Layout of S5_sar, 105.34 um by 51.80 um: capacitor arrays on both sides, logic, sequencer and switches in the middle, comparator on top](data/s5_sar_layout.png)

| SAR core `S5_sar` (post-layout) | Value |
| --- | --- |
| Process and supply | TSMC 65 nm CMOS, 1.1 V |
| Architecture | Differential bridge-CDAC SAR, 11 decisions, input sampled directly on the CDAC bottom plates, on-chip sequencer |
| Sample rate, OSR, signal bandwidth | 10 MS/s, 8, 625 kHz |
| Differential full scale | 2.2 V peak to peak |
| In-band ENOB, SNDR, SFDR (C + CC netlist, transient noise on, 256 points, four sets of noise seeds combined) | **11.61 bit**, 71.68 dB, 78.4 dBc |
| Same, range of the single sets | 11.49–11.93 bit |
| In-band ENOB, SNDR (transient noise off, 256 points) | 12.10 bit, 74.61 dB |
| In-band ENOB (1024 points) | 11.36 bit with transient noise, 11.63 bit without |
| Core power | 61.91 µW. Measured on the previous version of the basic SAR ADC, not simulated again for `S5_sar` |
| Unit capacitor | 6.16 fF (paper: 6 fF) |
| Sampling capacitance per side | 400 fF, which is the CDAC itself (paper: 0.4 pF) |
| Layout area | 105.34 µm × 51.80 µm, 0.0055 mm² |
| Layout verification | DRC clean, LVS correct against the schematic netlist |
| Process corners | TT, SS, FF, SF, FS all convert correctly on the R + C + CC netlist |
| Simulation conditions | TT, 27 °C, digital weight calibration. The ENOB includes parasitic capacitance, coupling capacitance and transient noise, not parasitic resistance or mismatch |

## Noise-shaping loop

Three parts from Fig. 6, 9 and 10 of the paper are added around the SAR core: second-order error feedback (EF), sampling-noise cancellation (SNC) and a first-order CIFF path. All three share one floating-inverter dynamic amplifier (FIDA).

![Block diagram of the noise-shaping loop: CEF and CINT in series between the CDAC and the comparator, the FIDA at VX1, and the capacitors CSNC, CFIR and CIIR that it charges](data/diagram_ns.png)

After the last decision the node VX1 holds the residue `e[n]`, which is the quantisation error of this conversion. The loop amplifies the residue, stores it on small capacitors and adds it to the input of the following conversions. The errors of successive conversions then cancel at low frequencies, and the quantisation noise moves out of the signal band, where the digital filter removes it.

**Operation.** One conversion takes 100 ns and the FIDA fires twice.

1. Sampling. The top plate and VX1 are tied to VCM while the bottom plates follow the input. When `CLKS1` falls the top plate is released; the kT/C noise and the sampling error are frozen and show up as a fixed voltage on VX1.
2. Extraction of the sampling error. The bottom plates are still connected to the input. The FIDA fires for the first time and stores the amplified error of VX1 on CSNC.
3. Conversion. CSNC, CFIR1 and the CFIR2 whose turn it is are put across CEF: CSNC cancels the sampling error, CFIR1 and CFIR2 carry the residues of the previous and the second-previous conversion and form `a1·e[n−1] − a2·e[n−2]`. Then the bottom plates leave the input and the 11 decisions run.
4. Extraction of the residue. After the conversion VX1 holds the residue `e[n]`. The FIDA fires a second time and stores it on CFIR1, on the other CFIR2 and on CIIR.
5. During the next conversion CIIR shares its charge with CINT. CINT sits in series between VX1 and the comparator, so the comparator sees the residue plus a leaky integral of the earlier residues.

The noise transfer function is

$$
\mathrm{NTF}(z) = \left(1 - a_1 z^{-1} + a_2 z^{-2}\right) \cdot \frac{1 - p\,z^{-1}}{1 - (p - c)\,z^{-1}}
$$

The first factor comes from EF: `a1` and `a2` are the weights of the previous and the second-previous residue, ideally 2 and 1, which gives $`(1 - z^{-1})^2`$. The second factor comes from CIFF: `p` is the pole of the leaky integrator formed by CINT and CIIR, and `c` is the share of the amplified residue that is added to it in every conversion.

### Simulation results

Schematic simulation at TT, 512-point evaluation sequence at 136.7 kHz and −0.24 dBFS. `S4_ns1` and `S4_ns2` are the two schematic cells. Results with noise average the noise power over several sets of noise seeds; "calculated" is a behavioural model with the fitted loop coefficients.

![Output spectra of four configurations, transient noise off (left) and on (right)](data/s4_fft.png)

| Configuration | SNDR without noise: calculated | simulated | SNDR with noise: calculated | simulated | SNR with noise | ENOB with noise | Seed sets |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| SAR | 72.1 dB | 72.2 dB | 69.3 dB | 68.5 dB | 68.7 dB | 11.09 bit | 1 |
| SAR + SNC | 72.2 dB | 73.3 dB | 69.7 dB | 69.7 dB | 71.4 dB | 11.28 bit | 1 |
| SAR + EF | 96.7 dB | 87.2 dB | 78.6 dB | 79.5 dB | 80.1 dB | 12.91 bit | 2 |
| SAR + EF + SNC (`S4_ns1`) | 97.6 dB | 97.7 dB | 84.9 dB | **82.7 dB** | 82.9 dB | **13.45 bit** | 4 |
| SAR + EF + SNC + CIFF (`S4_ns2`) | 110.8 dB | 96.9 dB | 85.2 dB | **83.7 dB** | 84.3 dB | **13.60 bit** | 4 |

**Problems met in the design**

| Symptom | Cause | Remedy |
| --- | --- | --- |
| The FIDA gain differs between the two firings, so SNC does not cancel exactly | The first firing drives CSNC only, the second CFIR1 and CFIR2: different loads | A dummy load of 32 units during the SNC firing |
| a1 is only 1.44 once CIFF is added | The plate of CIIR that had sampled the FIDA output was connected to VX1, and its parasitic injected the opposite charge into VX1 | The two plates of CIIR are swapped, CINT and CIIR shrink to 32 and 2 units, and the trim code becomes 6: a1 returns to 1.94 |
| A static error of −130 µV near full scale, starting above 0.68 of full scale | At the start of the conversion the top plate and VX1 float at a large swing; switches that are off and the gates of the input devices leak | First decision moved to 0.8 ns after the bottom plates switch; top-plate switch 200 nm long; reset switch of VX1 halved. The error drops to about −30 µV |
| A noise-free "floor" at 89–93 dB | An analysis effect: shaped quantisation noise is not periodic, and a rectangular window leaks about −105 dBc per bin | Hann window for fits and spectra; the circuit is unchanged |
| A third harmonic of −88 dBc with noise | The noise of the switches shifts the effective weights of the upper bits by 0.1–0.4 mV; weights from a noise-free calibration sequence do not contain this shift | Noise is on in the calibration sequence as well |

**Comparison with the paper**

| | Paper (measured) | This design, `S4_ns2` (schematic simulation) |
| --- | ---: | ---: |
| SNDR | 84.8 dB | 83.7 dB |
| SNR | 85.1 dB | 84.3 dB |
| ENOB | 13.8 bit | 13.60 bit |
| Power | 119 µW | 59.7 µW, without clock generation and references |
| SNR from the noise budget | About 89 dB | 84.9–85.2 dB (kT/C of the switched capacitors included) |

## Layout of the noise-shaping SAR

![Full layout of S5_core, 105.34 um by 136.10 um: SAR core at the bottom, FIDA and reservoir capacitor right above the comparator, noise-shaping capacitor arrays on both sides](data/s5_layout.png)

## NS-SAR ADC results

![Output spectrum of S5_core after extraction, C + CC netlist, transient noise on, 4096 points, 10 MS/s, OSR 8](data/s5_ns_fft.png)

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

## Effect of the parasitics

The loop works by charge sharing between floating nodes, so parasitic capacitance on these nodes changes its coefficients directly. The values are those of the final layout, per side. Each effect was found by adding the parasitic to the schematic as a lumped capacitor.

| Node | Parasitic capacitance | Effect |
| --- | ---: | --- |
| CDAC top plate | 56.6 fF | The gain `k` from the input to VX1 drops 8% |
| VX1 | 48.1 fF | `k` drops 9%, `a1` and `a2` drop 10% |
| Comparator input (behind CINT) | 22.4 fF | `k` drops 4%, `a1` and `a2` drop 6% |
| FIDA output | 48.2 fF | `a1` and `a2` drop 5–7% |
| Coupling from VX1 to the inverting FIDA output | 2.26 fF | `a1` and `a2` drop 5–6% (Miller effect). A wire that couples 2.19 fF to the non-inverting output cancels it |
| Coupling from a top-plate track to the reference line of the last capacitor group | 1.1 fF, 0.009 fF after rerouting | The step of the last bit was 3.4 mV instead of 2.0 mV; 2.14 mV after rerouting |

`a1` and `a2` were brought back by resizing the loop capacitors (1.96 and 1.00 in the final layout). `k` was not: it is 0.51 in the layout against 0.64 in the schematic. The signal at VX1 is therefore about 2 dB smaller while the noise of the FIDA and of the switched capacitors stays the same. This is the largest single reason why the post-layout SNDR (80.1 dB) is below the schematic simulation (83.7 dB).

Parasitic resistance matters much less. On the R + C + CC netlist the FIDA gain of the second firing is 13.1 instead of 13.4 and the residue is 0.84 mV RMS instead of 0.73 mV, and the loop works as on the C + CC netlist.

## Conclusion

The noise-shaping SAR ADC of the paper was reproduced in TSMC 65 nm from schematic to a layout of 0.0143 mm² that passes DRC and LVS. After extraction the SAR core alone reaches 11.61 bit, and the complete converter reaches 13.01 bit (SNDR 80.1 dB) in a 625 kHz band at 10 MS/s and 97.1 µW, against 13.60 bit in schematic simulation and 13.8 bit measured in the paper. The result is limited by noise: parasitic capacitance on the CDAC top plate and on VX1 attenuates the signal in front of the loop. The ENOB was simulated at TT with parasitic capacitance only; process corners, mismatch and parasitic resistance are not included.
