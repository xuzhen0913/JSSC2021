# JSSC2021 · 65 nm SAR ADC layout and post-layout simulation

![FFT of the digitally calibrated post-layout bit stream of S3_core7 with transient noise, 10 MS/s, OSR 8](data/s3_fft.png)

![Full layout of S3_core7, 137.04 um by 44.06 um: capacitor arrays on both sides, logic in the middle, comparator above the logic](data/s3_layout.png)

| Key metric | Value |
| --- | --- |
| Process and supply | TSMC 65 nm CMOS, 1.1 V |
| Architecture | Differential bridge-CDAC SAR, 11 decisions, bottom-plate sampling on a separate sampling capacitor, no noise shaping yet |
| Sample rate, OSR, signal bandwidth | 10 MS/s, 8, 625 kHz |
| Differential full scale | 2.2 V peak to peak |
| In-band ENOB, SNDR, SFDR (transient noise on) | **11.031 bit**, 68.16 dB, 74.03 dBc |
| In-band ENOB, SNDR, SFDR (transient noise off) | 11.558 bit, 71.34 dB, 78.44 dBc |
| Core power | 40.8 µW |
| Unit capacitor | 6.16 fF (paper: 6 fF) |
| Top-plate capacitance per side | 400 fF sampling capacitor plus about 400 fF of DAC capacitors (paper: a single 0.4 pF CDAC that also samples) |
| Layout area | 137.04 µm × 44.06 µm, 0.0060 mm² |
| Layout verification | DRC clean, LVS correct |
| Simulation conditions | TT, 27 °C, capacitive parasitic extraction, digital weight calibration |

One LSB is defined at 10 bits, 2.148 mV. The noise-on ENOB clears the 11-bit minimum by only 0.03 bit. A 256-point FFT has 15 in-band noise bins, so that margin is within the statistical spread. The original requirements are in [prompt.md](prompt.md) (Chinese).

## Design path

The reference is the noise-shaping SAR ADC published in JSSC 2021. This project first rebuilds its SAR core. Each step adds one class of non-ideality and has to pass an ENOB check before the next one starts.

| Step | What is added | ENOB |
| --- | --- | ---: |
| 1 | Ideal CDAC with transistor-level comparator and logic, 10 bit | 9.954 bit |
| 2 | MOM-capacitor CDAC, complete schematic, 10 bit | 10.007 bit |
| 3 | Bridge CDAC of Fig. 7 in the paper, 11 decisions, layout and parasitic extraction, digital weight calibration, in band | 11.558 bit |
| 4 | Step 3 with transient noise | 11.031 bit |

```mermaid
flowchart LR
  IN["Differential input"] --> SW["Sampling switches"]
  SW --> CS["Sampling capacitor x2<br/>65 units, 400 fF"]
  CS --> CMP
  DAC["Bridge CDAC x2<br/>6.16 fF unit"] --> CMP["StrongARM comparator<br/>6-bit offset trim per side"]
  CMP --> LOG["SAR logic<br/>11 dual-rail bit latches"]
  LOG --> DRV["Bottom-plate drivers"]
  DRV --> DAC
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
    VIR["Virtuoso -nograph"]
    CAL["Calibre DRC, LVS, xRC"]
    SP["Spectre"]
  end
  PY -- "scp scripts, ssh commands" --> VIR
  VIR -- "GDS" --> CAL
  CAL -- "extracted netlist" --> SP
  SP -- "scp CSV back" --> ML
```

No GUI is opened anywhere in the flow. Four local commands run one full round of layout generation, verification, extraction, post-layout simulation and plotting. `eda-host` is an SSH alias for the server, `EDA_SETUP` is the user's own csh script that loads the licensed tools, and `flow.py` stands for the generator scripts.

```powershell
$dir = 'SAR_DEMO/run'

# 1 upload the generators
scp design\*.py "eda-host:$dir/"
# 2 on the server: build the layout, run DRC and LVS, fill, extract, simulate; results go to out/
ssh eda-host "cd $dir && source `$EDA_SETUP && python3 flow.py"
# 3 bring the bit streams and waveforms back
scp "eda-host:$dir/out/*.csv" data\
# 4 compute the metrics and draw the figures locally, headless
matlab -wait -noFigureWindows -batch "cd data; s3_fft; s3_modules; s3_comparator"
```

The layout generators contain site-specific and PDK-specific paths and are not part of this public repository. The schematic-stage generator `design/sar65.py`, all exported data and all MATLAB scripts are included, so step 4 can be rerun as is.

## Comparator

StrongARM latch. Random mismatch is far above the 0.5 LSB limit, so six small capacitors per side load the drains of the input pair and trim the offset to within 0.1 LSB.

| Item | Result | Preferred target |
| --- | ---: | ---: |
| Input-referred noise, RMS | 210 µV, 0.098 LSB | ≤ 0.1 LSB |
| Nominal offset | 60–64 µV, 0.03 LSB | ≤ 0.25 LSB |
| Mismatch offset sigma (200 Monte Carlo runs, untrimmed) | 3.18 mV, 1.48 LSB | — |
| Worst offset after trim (40 mismatch samples) | 160 µV, 0.074 LSB | ≤ 0.1 LSB |
| Trim step, trim range | 0.13 LSB, ±5.4 LSB | — |
| Decision delay (in the full post-layout ADC) | 104–169 ps | — |
| Layout | 47.32 µm × 13.3 µm | DRC clean, LVS correct |

**Calibration** With the inputs shorted, the trim code is searched from the largest bit down. A bit is kept when it flips the decision, and the lowest three bits are refined once at the end. The weights are sub-binary, and the largest gap between adjacent reachable thresholds is 0.16 LSB.

![Comparator noise fit, threshold shift of each trim bit, and offset of 40 mismatch samples before and after trim](data/s3_comparator.png)

![Layout of the comparator and its two 6-bit trim arrays](data/s3_layout_cmp.png)

These numbers come from the extracted netlist of the comparator cell alone. The full layout instantiates that cell unchanged and it was not re-measured there.

## CDAC

Bridge structure of Fig. 7 in the paper. The unit capacitor matches the paper and is not enlarged to buy noise margin. Each side is a complete 13 × 18 rectangle, and every blank position and the whole outer ring is a grounded dummy.

**Difference from the paper** In the paper the input is sampled directly on the bottom plates of the CDAC, so the CDAC is the sampling capacitor. This design keeps the approach of its schematic stage: a separate group of 65 sampling units (S in the map) shares the top plate with the DAC capacitors. The DAC capacitors never see the input and are only switched by the bottom-plate drivers. The cost is 65 extra units per side and half the signal at the comparator. The LSB segment is also grouped slightly differently; the paper uses 16, 8, 4, 2, 1, 1.

| Item | Value |
| --- | --- |
| Unit capacitor | MOM, M3–M7, 8 × 8 fingers, 6.16 fF |
| Sampling capacitor (separate from the DAC) | 65 units, 400 fF |
| DAC MSB segment, bridge, LSB segment | 32 to 1 (63 units), 2 units, 16 to 2 (30 units), plus 2 units tied to Vcm |
| Units per side | 162 active, 72 dummy |
| Top-plate parasitic | 34 fF, about 4% of the top-plate capacitance |
| Array layout | 44.52 µm × 44.06 µm |

![Assignment of every unit capacitor in one array](data/s3_cdac_map.png)

![Layout of the P-side capacitor array](data/s3_layout_cdac.png)

**Calibration** The LSB segment is attenuated through the bridge capacitor, and parasitics make the weights of the last five decisions 5% to 10% smaller than ideal. Plain binary decoding therefore gives only 8.7 bit. The output is written as a weighted sum of the 11 decisions. The weights are solved by least squares against a known sine in a calibration sequence and then applied unchanged to a separate evaluation sequence.

| Decision | Ideal weight | Extracted weight | Deviation |
| --- | ---: | ---: | ---: |
| a0 | 32.000 | 32.000 | reference |
| a1 | 16.000 | 15.991 | −0.1% |
| a2 | 8.000 | 8.009 | +0.1% |
| a3 | 4.000 | 4.000 | 0.0% |
| a4 | 2.000 | 2.020 | +1.0% |
| a5 | 1.000 | 1.017 | +1.7% |
| a6 | 0.941 | 0.879 | −6.6% |
| a7 | 0.471 | 0.431 | −8.4% |
| a8 | 0.235 | 0.224 | −4.8% |
| a9 | 0.118 | 0.106 | −10.3% |
| a10 | 0.059 | 0.053 | −9.8% |

| Evaluation sequence, in band | ENOB | SNDR |
| --- | ---: | ---: |
| Binary weights | 8.744 bit | 54.40 dB |
| Calibrated weights | 11.558 bit | 71.34 dB |

## SAR logic

Static CMOS. Each decision is stored in a dual-rail latch, and a bottom-plate driver then switches the matching capacitors. The logic needs no calibration. The clock and the per-bit enables still come from the testbench.

| Item | Value |
| --- | --- |
| Content | 11 bit latches (330 MOS), 10 bottom-plate drivers (180 MOS) |
| Layout | 7 row pairs, 40.2 µm × 26.25 µm |
| Time per decision | 6.5 ns |
| Latch delay (enable to output) | 88–102 ps |
| Functional check | All outputs complementary and at valid levels in 640 post-layout conversions |

![Waveforms of one post-layout conversion: top plates converging, comparator outputs, 11 bit latches](data/s3_conversion.png)

![Layout of the SAR logic and bottom-plate drivers](data/s3_layout_logic.png)

## Whole-ADC post-layout results

Two independent post-layout bit streams at 10 MS/s with comparator trim code 0. The calibration sequence is used only to solve the weights, and the evaluation sequence only to compute the metrics.

| Sequence | Points | Input frequency | Differential amplitude |
| --- | ---: | ---: | ---: |
| Calibration | 128 | 234.375 kHz | 1.075 V |
| Evaluation | 256 | 507.8125 kHz | 1.07 V |

| Evaluation sequence after digital calibration | SNDR (dB) | ENOB (bit) | SFDR (dBc) |
| --- | ---: | ---: | ---: |
| In band | 71.34 | 11.558 | 78.44 |
| In band, transient noise on | 68.16 | 11.031 | 74.03 |
| Full Nyquist band | 62.61 | 10.108 | 74.94 |
| Full Nyquist band, transient noise on | 60.13 | 9.696 | 74.03 |

Transient noise adds about 0.49 mV RMS referred to the input. The sampling capacitors are only half of the top-plate capacitance, so comparator noise is multiplied by about 2.1 when referred to the input. The estimated split is 0.44 mV from the comparator and 0.21 mV from sampling kT/C noise.

## Not covered yet

- Only the TT corner with capacitive parasitics. No other corners, temperature or supply sweeps, and no parasitic resistance.
- Monte Carlo covers comparator mismatch only, not CDAC capacitor mismatch or the whole ADC.
- No on-chip timing generator, no on-chip calibration logic, no noise shaping.
- The CDAC does not yet double as the sampling capacitor as it does in the paper. The separate sampling capacitor costs area and raises the input-referred comparator noise.
- The comparator cell still has unused area and will be redrawn in the next stage.

## Files

| Path | Content |
| --- | --- |
| `data/` | Bit-stream and waveform CSV files, MATLAB scripts, figures, metric tables |
| `design/sar65.py`, `design/check.py` | Netlist generation and checks of the schematic stage |
| `prompt.md` | Project requirements (Chinese) |
