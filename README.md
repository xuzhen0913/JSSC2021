# JSSC2021 · 65 nm SAR ADC layout and post-layout simulation

![FFT of the digitally calibrated post-layout bit stream of S3_core8 with transient noise, 10 MS/s, OSR 8](data/s3_fft.png)

![Full layout of S3_core8, 111.72 um by 45.08 um: capacitor arrays on both sides, logic and switches in the middle, comparator on top](data/s3_layout.png)

| Key metric | Value |
| --- | --- |
| Process and supply | TSMC 65 nm CMOS, 1.1 V |
| Architecture | Differential bridge-CDAC SAR, 11 decisions, input sampled directly on the CDAC bottom plates, no noise shaping yet |
| Sample rate, OSR, signal bandwidth | 10 MS/s, 8, 625 kHz |
| Differential full scale | 2.2 V peak to peak |
| In-band ENOB, SNDR, SFDR (transient noise on) | **11.468 bit**, 70.80 dB, 77.55 dBc |
| In-band ENOB, SNDR, SFDR (transient noise off) | 11.681 bit, 72.08 dB, 78.11 dBc |
| Core power | 45.9 µW |
| Unit capacitor | 6.16 fF (paper: 6 fF) |
| Sampling capacitance per side | 400 fF, which is the CDAC itself (paper: 0.4 pF) |
| Layout area | 111.72 µm × 45.08 µm, 0.0050 mm² |
| Layout verification | DRC clean, LVS correct against the schematic netlist |
| Simulation conditions | TT, 27 °C, capacitive parasitic extraction, digital weight calibration |

One LSB is defined at 10 bits, 2.148 mV. The noise-on ENOB is above the 11-bit minimum and above the preferred 11.3-bit target. A 256-point FFT has only 15 in-band noise bins, so a single run carries a statistical spread of about ±0.1 bit. The original requirements are in [prompt.md](prompt.md) (Chinese).

## Design path

The reference is the noise-shaping SAR ADC published in JSSC 2021. This project first rebuilds its SAR core. Each step adds one class of non-ideality and has to pass an ENOB check before the next one starts.

| Step | What is added | ENOB |
| --- | --- | ---: |
| 1 | Ideal CDAC with transistor-level comparator and logic, 10 bit | 9.954 bit |
| 2 | MOM-capacitor CDAC, complete schematic, 10 bit | 10.007 bit |
| 3 | Bridge CDAC of Fig. 6 and Fig. 7 in the paper, which also is the sampling capacitor; 11 decisions, schematic simulation, digital weight calibration, in band | 11.500 bit |
| 4 | Layout and parasitic extraction of step 3 | 11.681 bit |
| 5 | Step 4 with transient noise | 11.468 bit |

```mermaid
flowchart LR
  IN["Differential input"] --> SW["Input switches<br/>one per capacitor group"]
  SW --> DAC["Bridge CDAC x2<br/>also the sampling capacitor, 400 fF"]
  REF["Reference selectors<br/>VDD, VCM, VSS"] --> DAC
  DAC --> CMP["StrongARM comparator<br/>6-bit offset trim per side"]
  CMP --> LOG["SAR logic<br/>11 dual-rail bit latches"]
  LOG --> REF
  LOG --> CAL["Digital weight calibration"]
  CAL --> OUT["Output code"]
```

## Tools and automated flow

| Tool | Runs on | Role |
| --- | --- | --- |
| Python 3 | Local PC, server | Generates SKILL, netlists and simulation decks; chains the server-side tools |
| OpenSSH (`ssh`, `scp`) | Local PC | Sends commands to the server and moves files both ways |
| Cadence Virtuoso (`-nograph`) | Server | Runs SKILL to build schematics and layouts, streams out GDS |
| Calibre | Server | DRC, LVS, density fill and parasitic extraction (xRC) |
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

## Comparator

StrongARM latch. Random mismatch is far above the 0.5 LSB limit, so six small capacitors per side load the drains of the input pair and trim the offset to within 0.1 LSB.

| Item | Result | Preferred target |
| --- | ---: | ---: |
| Input-referred noise, RMS | 210 µV, 0.098 LSB | ≤ 0.1 LSB |
| Nominal offset | 60–64 µV, 0.03 LSB | ≤ 0.25 LSB |
| Mismatch offset sigma (200 Monte Carlo runs, untrimmed) | 3.18 mV, 1.48 LSB | — |
| Worst offset after trim (40 mismatch samples) | 160 µV, 0.074 LSB | ≤ 0.1 LSB |
| Trim step, trim range | 0.13 LSB, ±5.4 LSB | — |
| Decision delay (in the full post-layout ADC) | 99–158 ps | — |
| Layout | 47.32 µm × 13.3 µm | DRC clean, LVS correct |

**Calibration** With the inputs shorted, the trim code is searched from the largest bit down. A bit is kept when it flips the decision, and the lowest three bits are refined once at the end. The weights are sub-binary, and the largest gap between adjacent reachable thresholds is 0.16 LSB.

![Comparator noise fit, threshold shift of each trim bit, and offset of 40 mismatch samples before and after trim](data/s3_comparator.png)

![Layout of the comparator and its two 6-bit trim arrays](data/s3_layout_cmp.png)

These numbers come from the extracted netlist of the comparator cell alone. The full layout instantiates that cell unchanged and it was not re-measured there.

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
| Units per side | 97 active, 65 dummy, in a complete 9 × 18 rectangle |
| Input switches | Transmission gates, one per group, with 8, 4, 2 or 1 fingers according to the group size |
| Top-plate parasitic | 27 fF; the signal reaches the comparator with a gain of 0.91 |
| Array layout | 30.96 µm × 45.08 µm |

The paper does not say whether the last two 1C capacitors are switched. This design treats them as unswitched, because 11 decisions need only 10 switched groups.

![Assignment of every unit capacitor in one array](data/s3_cdac_map.png)

![Layout of the P-side capacitor array and its routing](data/s3_layout_cdac.png)

**Calibration** The LSB segment is attenuated through the bridge capacitor, and the parasitic capacitance on its top plate makes most LSB weights 3% to 4% smaller than ideal. The bottom-plate wire of the largest group runs next to the top-plate wire, which adds about 2 fF and makes a0 about 1% too large. Plain binary decoding therefore gives only 9.124 bit. The output is written as a weighted sum of the 11 decisions. The weights are solved by least squares against a known sine in a calibration sequence and then applied unchanged to a separate evaluation sequence.

| Decision | Ideal weight | Extracted weight | Deviation |
| --- | ---: | ---: | ---: |
| a0 | 32.000 | 32.000 | reference |
| a1 | 16.000 | 15.896 | −0.7% |
| a2 | 8.000 | 7.954 | −0.6% |
| a3 | 4.000 | 3.988 | −0.3% |
| a4 | 2.000 | 2.013 | +0.6% |
| a5 | 1.000 | 0.999 | −0.1% |
| a6 | 0.941 | 0.900 | −4.4% |
| a7 | 0.471 | 0.451 | −4.1% |
| a8 | 0.235 | 0.228 | −3.1% |
| a9 | 0.118 | 0.118 | +0.3% |
| a10 | 0.059 | 0.056 | −4.1% |

| Evaluation sequence, in band | ENOB | SNDR |
| --- | ---: | ---: |
| Binary weights | 9.124 bit | 56.69 dB |
| Calibrated weights | 11.681 bit | 72.08 dB |

## SAR logic

Static CMOS. Each decision is stored in a dual-rail latch, and a reference selector then moves the bottom plates of the matching group from VCM to VDD or VSS. During sampling all three paths of every selector are off, so only the input switches drive the bottom plates. The logic needs no calibration. The clock and the per-bit enables still come from the testbench.

| Item | Value |
| --- | --- |
| Content | 11 bit latches (330 MOS), 10 reference selectors (200 MOS), input and top-plate reset switches (56 MOS) |
| Layout | 7 logic row pairs plus 1 switch row pair, 42.6 µm × 31.3 µm |
| Time per decision | 6.5 ns |
| Latch delay (enable to output) | 89–103 ps |
| Functional check | All outputs complementary and at valid levels in 640 post-layout conversions |

![Waveforms of one post-layout conversion: bottom plates following the input and then switching to the references, top plates converging, comparator outputs, 11 bit latches](data/s3_conversion.png)

![Layout of the SAR logic, the reference selectors and the switch row on top](data/s3_layout_logic.png)

## Whole-ADC results

Two independent bit streams at 10 MS/s with comparator trim code 0. The calibration sequence is used only to solve the weights, and the evaluation sequence only to compute the metrics.

| Sequence | Points | Input frequency | Differential amplitude |
| --- | ---: | ---: | ---: |
| Calibration | 128 | 234.375 kHz | 1.075 V |
| Evaluation | 256 | 507.8125 kHz | 1.07 V |

| Evaluation sequence after digital calibration | SNDR (dB) | ENOB (bit) | SFDR (dBc) |
| --- | ---: | ---: | ---: |
| Schematic, in band | 70.99 | 11.500 | 73.62 |
| Post-layout, in band | 72.08 | 11.681 | 78.11 |
| Post-layout, in band, transient noise on | 70.80 | 11.468 | 77.55 |
| Post-layout, full Nyquist band | 62.18 | 10.036 | 75.43 |
| Post-layout, full Nyquist band, transient noise on | 60.93 | 9.830 | 74.52 |

Transient noise adds about 0.31 mV RMS referred to the input. Because the CDAC samples the input itself, the full signal appears on the top plate, and comparator noise is multiplied by only 1.10 when referred to the input, about 0.23 mV. Sampling kT/C noise is about 0.16 mV. The two add up to 0.28 mV, close to the simulated value. An earlier version with a separate sampling capacitor halved the signal on the top plate and reached only 11.03 bit with noise.

## Not covered yet

- Only the TT corner with capacitive parasitics. No other corners, temperature or supply sweeps, and no parasitic resistance.
- Monte Carlo covers comparator mismatch only, not CDAC capacitor mismatch or the whole ADC.
- No on-chip timing generator, no on-chip calibration logic, no noise shaping.
- The input switches are plain transmission gates without bootstrapping, and the testbench drives them from an ideal voltage source.
- The comparator cell still has unused area and will be redrawn in the next stage.

## Files

| Path | Content |
| --- | --- |
| `data/` | Bit-stream and waveform CSV files, MATLAB scripts, figures, metric tables |
| `design/sar65.py`, `design/check.py` | Netlist generation and checks of the schematic stage |
| `prompt.md` | Project requirements (Chinese) |
