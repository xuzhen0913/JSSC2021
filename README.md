# JSSC2021 · 65 nm SAR ADC 原理图、版图与后仿

![S3_core7 版图后仿比特流经数字权重校准后的 FFT，含瞬态热噪声和比较器失调，10 MS/s，OSR 8](data/s3_fft.png)

![S3_core7 整体版图，137.04 × 44.06 µm，两侧为带接地 dummy 外圈的 13 × 18 单位电容阵列，中间为逻辑块，比较器在逻辑正上方](data/s3_layout.png)

| 核心指标 | 数值 |
| --- | --- |
| 工艺与电源 | TSMC 65 nm CMOS，1.1 V |
| 结构 | 差分桥接电容阵列 SAR，11 次判决，底板采样，无噪声整形 |
| 采样率、过采样率、信号带宽 | 10 MS/s、8、625 kHz |
| 差分输入满量程 | 2.2 V 峰峰值 |
| 带内 ENOB、SNDR、SFDR（含瞬态噪声和失调） | **11.031 bit**、68.16 dB、74.03 dBc，高于 11 bit 的最低要求，低于 11.3 bit 的优选目标 |
| 带内 ENOB、SNDR、SFDR（关闭瞬态噪声） | 11.558 bit、71.34 dB、78.44 dBc |
| 核心功耗 | 40.8 µW |
| 单位电容、单侧采样电容 | 6.16 fF、400 fF（论文为 6 fF、0.4 pF） |
| 版图面积 | 137.04 × 44.06 µm，0.0060 mm² |
| 版图验证 | DRC 0 条，LVS 通过 |
| 比较器输入等效噪声 | 0.098 LSB |
| 比较器失调（标称、失配 σ、校准后最大值） | 0.03、1.48、0.074 LSB |
| 比较器失调校准 | 每侧 6 位电容阵列，最小步长 0.13 LSB，范围 ±5.4 LSB |
| 仿真条件 | TT、27 °C、电容寄生后仿、数字权重校准 |

指标的测量方法和未覆盖的范围见[第三阶段](#第三阶段-s3-版图与后仿)。LSB 按 10 位计，1 LSB = 2.148 mV。

## 项目简介

本项目以 JSSC 2021 的噪声整形 SAR ADC 论文为参考，分阶段复现原理图和版图。第二阶段完成基础 10 位差分 SAR 原理图 `SAR65_core`。第三阶段完成版图与后仿。论文图 7 形式的桥接电容阵列、带失调校准阵列的 StrongARM 比较器和静态 CMOS 逻辑拼成 `S3_core7`。后仿比特流经数字权重校准后计算指标。时钟和逐位使能由测试台提供，暂未实现片内时序发生器和噪声整形。

[后仿 FFT](data/s3_fft.png) · [整体版图](data/s3_layout.png) · [后仿指标](data/s3_metrics.csv) · [比较器噪声、校准步长与失配](data/s3_comparator.png) · [原理图与仿真生成脚本](design/sar65.py) · [项目要求](prompt.md)

## 工具位置

工具由用户自行安装。Windows PowerShell 中可用 `Get-Command matlab, ssh, scp` 查找程序。Linux 上加载有使用许可的 Cadence 环境后，执行 `which virtuoso spectre ocean skill` 核对路径，并确认 `skill` 来自 Cadence 安装目录。

## 调用命令

在本机 SSH 配置中定义服务器别名，以下使用示例名 `eda-host`。登录后根据本机安装情况加载环境。下例中 `EDA_SETUP` 指向用户自己的 csh 初始化脚本。

```csh
setenv HOSTNAME `hostname`
setenv CDS_AUTO_64BIT ALL
setenv CDS_Netlisting_Mode Analog
source "$EDA_SETUP"
which virtuoso spectre ocean skill
```

| 用途 | 运行环境 | 命令 |
| --- | --- | --- |
| 编辑原理图与版图 | Linux 图形会话 | `virtuoso` |
| 网表仿真 | Linux csh | `spectre input.scs` |
| 批量导出仿真结果 | Linux csh | `ocean -nograph -restore export.ocn` |
| 加载 SKILL 脚本 | Virtuoso CIW | `load("/项目目录/script.il")` |
| 启动 MATLAB | Windows PowerShell | `matlab` |

## 从本地运行远程仿真并回传数据

在本地 PowerShell 中执行。请先在远端非交互式 csh 会话中配置 EDA_SETUP。先将 `$remoteDir` 改为有写入配额的远端工作目录。示例假设目录中已有 `input.scs` 和 `export.ocn`，后者将本次仿真结果导出为含 `time_s`、`vout_V` 两列的 `wave.csv`。请在本地空目录接收结果。

```powershell
$remoteDir = '/absolute/path/to/run01'
$setup = 'setenv HOSTNAME `hostname`; setenv CDS_AUTO_64BIT ALL; setenv CDS_Netlisting_Mode Analog; source "$EDA_SETUP"'

# 在同一 SSH 会话中加载环境、仿真并导出
ssh eda-host "$setup && cd '$remoteDir' && spectre input.scs && ocean -nograph -restore export.ocn && test -s wave.csv"
if ($LASTEXITCODE -ne 0) { throw '远端仿真或导出失败' }

# 下载 CSV 到当前目录
scp "eda-host:$remoteDir/wave.csv" .\wave.csv
if ($LASTEXITCODE -ne 0) { throw 'CSV 回传失败' }

# 用本地 MATLAB 输出电压最小值和最大值
matlab -batch "T=readtable('wave.csv'); disp([min(T.vout_V), max(T.vout_V)])"
```

## 第二阶段 SAR65 原理图

以下路径相对于用户在 cds.lib 中定义的 `SAR_DEMO` 库目录。核心和子模块均有同名 `symbol/symbol.oa`。

| 设计 | 原理图文件 |
| --- | --- |
| 完整 ADC | `SAR65_core/schematic/sch.oa` |
| 连续正弦测试台 | `SAR65_TB/schematic/sch.oa` |
| SAR 逻辑 | `SAR65_logic/schematic/sch.oa` |
| 双轨静态锁存位 | `SAR65_bit/schematic/sch.oa` |
| StrongARM 比较器 | `SAR65_cmp/schematic/sch.oa` |
| 带实际逻辑负载的比较器测试台 | `SAR65_cmp_TB/schematic/sch.oa` |
| 差分 CDAC 和采样开关 | `SAR65_dac/schematic/sch.oa` |
| 底板驱动 | `SAR65_drive/schematic/sch.oa` |

### 尺寸与版图准备

- 核心器件只有 `tsmcN65/nch_mac`、`pch_mac` 和 `crtmom`。两路判决经交叉耦合 NAND 保存，逻辑中没有显式电容。a0 为最高位，a9 为最低位。b9 引出用于监测。
- MOS 统一采用 60 nm 沟道长度，单指宽 0.4 至 1 µm。CDF 的 w 是单指宽，wf 是总宽，Spectre 的 w 是总宽。比较器输入差分对各 4×0.6 µm，尾管 2×1 µm。采样传输门采用 16×1 µm NMOS 和 32×1 µm PMOS，复位传输门为 8×1 µm 和 16×1 µm。
- 选用 M5–M7、线宽与间距各 100 nm 的 8×8 指形 `crtmom`。单元标称 3.67804 fF。每侧采样支路 512 单元，权重 256 至 1，加 1 个虚设单元。用 PDK 倍乘参数表示并联单元，后续版图需实际展开。8×8 和 10×10 单元的 PCell 外框分别为 3.84×2.58 µm 和 4.24×2.98 µm，前者外框面积小约 22%。尚未计入布线间距和周边虚设单元。
- 无界面生成并检查 21 组器件版图 PCell。6 个模块和 2 个测试台原理图均通过 schCheck。核心层次核对了 123 个实例连接和 549 个参数，未发现差异。Spectre 运行脚本生成的网表，未做 ADE 反向网表比对、整芯版图、DRC、LVS、PEX 或失配与噪声统计。尺寸选择是两个候选中的取舍，尚不能证明全局最优。

### 仿真与 MATLAB 结果

仿真工作目录示例为 `SAR65_work/`。对应文件为 `<名称>.scs`、`<名称>.log`、`<名称>.raw/tran.tran.tran`。原理图和 PCell 检查记录见 `final65.log`、`finalcheck.log` 和 `geometry8.log`。本地结果位于 `data/`。

| 测试和图像 | SNR (dB) | SNDR (dB) | SFDR (dB) | ENOB (bit) |
| --- | ---: | ---: | ---: | ---: |
| [mos_ideal · 理想 CDAC](data/mos_ideal.png) | 61.802 | 61.683 | 76.102 | 9.9540 |
| [mom10 · 10×10 单元，采样管总宽 24/48 µm](data/mom10.png) | 62.038 | 61.864 | 75.682 | 9.9840 |
| [mom8 · 8×8 单元，采样管总宽 16/32 µm](data/mom8.png) | 62.251 | 62.005 | 75.830 | 10.0074 |

[mos_logic](data/mos_logic.csv) 的 16 个测试点全部通过。[cmp 比较器波形](data/mos_comparator.png) 在 ±10 µV 下均正确判决，标称失调落在 ±10 µV 内，最大判决延迟 100 ps、复位 45 ps，时间步长 5 ps。未测随机失调分布。

FFT 采用 512 个相干样本、31 周期、差分输入峰值 1.0989 V 和完整奈奎斯特带宽。理想 CDAC 使用逐周期保持的输入，两种实际 CDAC 都使用连续正弦。有限样本的量化误差使 ENOB 估计可略超 10 位，物理输出仍为 10 位。两个候选同时改变了电容与开关尺寸，结果不能单独归因于某个参数。

Spectre 提示 mom8 的底板驱动节点存在梯形积分振铃。[gear64 复查](data/gear64.csv) 改用 Gear2 并将 reltol 从 3e-4 收紧到 1e-4，前 64 次转换逐码相同，其余 448 点未复查。mom10 对照仿真有局部误差容限临时放宽的警告。

### 复现

仓库包含设计生成脚本、导出码流、MATLAB 脚本和图像。论文 PDF、工艺模型、原始 OA 数据库和 PSF 文件未上传。无需 PDK 即可运行 `python3 -B design/check.py` 核对六份网表的 SHA-256、MOS 指宽和阵列比例。哈希检查将模型路径归一化为文件名。

在已配置 Cadence 的服务器上，进入空工作目录，将 TS65_MODEL 环境变量设为已获授权的 crn65gplus_2d5_lk_v1d0.scs 绝对路径。

```sh
python3 /path/to/design/sar65.py --unit 8
spectre mos_logic.scs -format psfascii -raw mos_logic.raw +aps +mt=2
```

对 cmp、mos_ideal、mom10、mom8、gear64 分别替换上面的 mos_logic 文件名并仿真。用 `python3 /path/to/design/sar65.py --extract` 导出三份 FFT 输入 CSV。另有 devices.il、benches.il、geometry.il 和 verify.il 供 Virtuoso 依次执行，例如 `virtuoso -nograph -nocdsinit -replay devices.il`。**原理图生成脚本会以写模式打开同名单元**，请使用独立空白的 SAR_DEMO 库，并在 cds.lib 引入 tsmcN65、basic 和 analogLib。

在项目根目录用 PowerShell 无界面重画MATLAB 图像。

```powershell
matlab -wait -noFigureWindows -batch "cd data; mos_checks; sar_metrics('mos_ideal'); sar_metrics('mom10'); sar_metrics('mom8')"
```

## 第三阶段 S3 版图与后仿

服务器工作目录为 `SAR_DEMO/SAR65_physical/`，版图单元与第二阶段在同一个库中。全部版图由脚本生成 SKILL 后无界面运行，没有手工编辑。

### 版图

| 版图单元 | 内容 | 外框 (µm) | DRC | LVS |
| --- | --- | --- | ---: | --- |
| `S3_core7/layout` | 完整 ADC | 137.04 × 44.06 | 0 | CORRECT |
| `S3_trim6/layout` | 比较器和两侧 6 位校准阵列，本轮未改动 | 47.32 × 13.3 | 0 | CORRECT |
| `S3_t1/layout`、`S3_t2/layout` | 电容阵列和逻辑行的小规模试验单元 | — | 0 | CORRECT |

![S3_core7 整体版图，左右为 P、N 两侧 13 × 18 的单位电容阵列，中间自下而上为 7 行 SAR 逻辑与底板驱动、采样与复位开关、比较器和校准阵列](data/s3_layout.png)

版图按 [prompt.md](prompt.md) 第三阶段的布局要求重新生成，下表逐条对照。

| 要求 | 实现 |
| --- | --- |
| 两侧电容阵列补成完整长方形，空位和最外圈用同尺寸 dummy，dummy 全部接地 | 每侧 13 × 18 = 234 个完全相同的 8×8 `crtmom`，其中 162 个有效，11 × 16 有效区内的 14 个空位和外圈 58 个为 dummy。dummy 的两个极板短接后接 `vss`，所有单元的屏蔽层也接 `vss` |
| logic 画成紧密的长方形电路块 | 7 个行对，每行宽 40.0 至 40.2 µm、高 3.75 µm，逻辑块约 40.2 × 26.25 µm，行内器件按最小间距排布，行间没有留空 |
| 比较器紧贴 logic 正上方 | 自下而上为逻辑块、一行采样与复位开关、`S3_trim6`，三者共用中轴线并相互贴紧 |
| 以比较器中轴线左右对称 | 外框为 x = ±68.52 µm。两侧阵列、供电条和主干走线互为镜像，逻辑行内的单条连线不要求镜像 |
| 最大密度铺设各层，压缩面积 | 面积 0.0060 mm²，为上一版 0.0209 mm² 的 29%。各层覆盖率见下表 |
| 整体近似长方形 | 137.04 × 44.06 µm 的长方形，两侧阵列与中间一列的顶边只差 0.01 µm，底边对齐到 0.21 µm 以内 |
| 单位电容与论文一致 | M3–M7、8×8 指的 `crtmom`，6.16 fF（论文 6 fF）。每侧 65 个采样单元共 400 fF（论文 0.4 pF） |

- 源网表 `k7.cdl` 含 553 个 MOS（共 1054 指）和 480 个 `crtmom`。核心器件只有 `nch_mac`、`pch_mac` 和 `crtmom`。版图图片由 `design/physical/layout_png.py` 直接读取最终 GDS 渲染，没有打开版图界面。图片不显示为满足密度规则加入的填充图形，dummy 电容是真实的 `crtmom` 器件，照常显示。
- CDAC 采用论文图 7 的桥接形式，11 次判决，10 组开关，底板采样。每侧 65 个采样单元、63 个高段单元（32 至 1）、2 个桥接单元、30 个低段单元（16 至 2），末端 2 个单元接共模，共 162 个有效单元，电路与上一版相同，只把单位电容由 3.6 fF 换成 6.16 fF。
- 阵列的列间距 3.39 µm，行间距 2.44 µm，相邻列共用一条接地的 M1 保护条。相邻两行上下翻转，使同类极板相对。电容置于 P 阱上，极板经 M2 在电容下方引出到阵列内侧的 M4 竖直主干，再用 M5 接到对应的底板驱动。
- 逻辑行由一行 NMOS 和一行翻转的 PMOS 组成，夹在 M1 的 `vss` 和 `vdd` 电源轨之间，衬底和阱接触沿电源轨连续排布。M2 竖线落在 0.2 µm 的列栅格上，M3 横向走线间距 0.2 µm 并按左端点排序装入走线道。每行用到 11 条走线道。行与行之间用 M4 连接。
- 密度填充使用 PDK 的 OD/PO 和金属填充规则生成后并入 GDS。最终文件为 `k7out.gds`，DRC 结果见 `k7out.drc.summary`，LVS 结果见 `k7out.lvs`。填充只存在于 GDS 中，没有回导到 OA。未填充的 `S3_core7` 只有 4 条金属密度类错误。PDK 的填充规则不在 `crtmom` 上方放图形，所以在阵列内加了屏蔽层下方的 OD 条，并在最外一列 dummy 上方加了一条 3 µm 宽的 M9 虚设条，使 OD 和 M9 的密度达标。
- 寄生提取使用 Calibre xRC 的电容模式并启用 xcell，避免重复计入 `crtmom` 的本体电容。整机提取结果为 `x7.pex`，比较器为 `x6t.pex`。未提取寄生电阻。顶板 `ip`、`im` 的寄生电容为 34.2 和 33.3 fF。
- 比较器单元 `S3_trim6` 沿用上一版，内部布局没有重新压缩，是中间一列里空白最多的部分。它的噪声和失调已按要求验证，重画需要整套重测，本轮没有做。
- 上一版 `S3_core6`（124.6 × 167.64 µm，单位电容 3.6 fF）保留在库中未改动。

最终 GDS 中各层的覆盖率如下，括号内为不含填充的数值。

| 区域 | OD | PO | M1 | M2 | M3 | M4 | M5 | M6 | M7 | M8 | M9 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 中间一列（逻辑、开关、比较器） | 18% (17%) | 20% (14%) | 36% (22%) | 32% (10%) | 41% (19%) | 41% (4%) | 46% (2%) | 49% (1%) | 49% (1%) | 43% (0%) | 19% (0%) |
| 电容阵列 | 30% | 94% | 6% | 3% | 47% | 46% | 54% | 46% | 46% | 0% | 7% (0%) |

### 比较器失调、噪声与校准

LSB 按 10 位、2.2 V 差分满量程计，1 LSB = 2.148 mV。下表全部来自 `S3_trim6` 的电容寄生网表，TT、1.1 V，输出接实际逻辑负载或等效栅负载。`S3_core7` 原样调用这个单元，下表沿用它单独提取时的结果，本轮没有重测。

| 项目 | 结果 | 优选目标 | 上限 |
| --- | ---: | ---: | ---: |
| 标称失调（校准码 0） | 60–64 µV，0.03 LSB | 0.25 LSB | 0.5 LSB |
| 输入等效噪声 RMS | 210 µV，0.098 LSB | 0.1 LSB | 0.2 LSB |
| 随机失配失调 σ（200 次蒙特卡洛，未校准） | 3.18 mV，1.48 LSB | — | — |
| 随机失配失调最大值（同上） | 8.9 mV，4.14 LSB | — | — |
| 校准后失调最大值（40 个失配样本逐个校准） | 160 µV，0.074 LSB | 0.1 LSB | 0.2 LSB |

![比较器噪声拟合、各校准位的阈值移动量和失配样本校准前后的失调](data/s3_comparator.png)

- 失调用阶梯输入扫描判决翻转点得到，标称扫描步长 4 µV。噪声按 Razavi 的方法测量。在 5 个输入电压下各做 256 次带瞬态噪声的判决，用高斯累积分布拟合翻转概率，噪声带宽上限 50 GHz。
- 不校准时随机失配远超 0.5 LSB 上限，所以校准阵列是必需的。每侧在输入对管漏端挂 6 个 `crtmom`，下极板经 PMOS 开关接电源。`tp0`–`tp5` 和 `tn0`–`tn5` 低有效，共 12 个手动控制端。电容取 2×2、3×2、5×2、8×2、5×6 和 8×7（约 0.27 至 3.2 fF），开关宽 0.2、0.2、0.2、0.2、0.4 和 0.8 µm。
- P 侧各位使判决阈值上移 0.34、0.52、0.85、1.49、3.13 和 5.99 mV，N 侧下移 0.28、0.47、0.85、1.44、3.08 和 5.99 mV。全开时为 +11.7 和 −11.6 mV，约为失配 σ 的 3.6 倍。权重按亚二进制设计，每一位都不超过低位之和加一个最小步长，单侧相邻可达阈值的最大间隔为 0.335 mV（0.156 LSB）。
- 校准验证对 40 个失配样本逐个进行。先在零输入下由高位到低位逐位试探，再在低 3 位内按步长表微调一次并重新扫描确认。40 个样本校准后全部落在 ±0.1 LSB 内。数据见 [s3_cmp_cal.csv](data/s3_cmp_cal.csv)、[s3_cmp_mc.csv](data/s3_cmp_mc.csv)、[s3_cmp_trim.csv](data/s3_cmp_trim.csv) 和 [s3_cmp_metrics.csv](data/s3_cmp_metrics.csv)。
- `crtmom` 的 nh 取 3 至 5 时，PCell 在指条下方画出的 OD 条面积小于 0.054 µm²，违反 OD.A.1。小电容因此只用 nh = 2 或 nh ≥ 6 的尺寸。

### 整机后仿与数字校准

对 `S3_core7` 的电容寄生网表做了两段互相独立的后仿，采样率 10 MS/s，比较器校准码为 0。这里没有训练任何模型，两段都是同一版图的真实后仿比特流。

| 序列 | 用途 | 点数 | 输入频率 | 差分幅度 | 文件 |
| --- | --- | ---: | ---: | ---: | --- |
| 校准序列 | 只用来求 11 个位权重和失调 | 128 | 234.375 kHz | 1.075 V | [s3_cal.csv](data/s3_cal.csv) |
| 评估序列 | 只用来计算指标和画 FFT | 256 | 507.8125 kHz | 1.07 V | [s3_eval.csv](data/s3_eval.csv) |

[s3_fft.m](data/s3_fft.m) 参考 Chen 和 Brodersen 2006 的做法，把输出写成各位判决的加权和，用校准序列对已知正弦做最小二乘，解出权重后原样用于评估序列。权重见 [s3_weights.csv](data/s3_weights.csv)。带内指 0 至 625 kHz，对应 OSR 8。

| 评估序列 | SNDR (dB) | ENOB (bit) | SNR (dB) | SFDR (dBc) |
| --- | ---: | ---: | ---: | ---: |
| 理想二进制权重，带内 | 54.397 | 8.744 | 54.397 | 62.79 |
| 数字校准后，带内 | 71.341 | 11.558 | 71.341 | 78.44 |
| 数字校准后，全奈奎斯特带宽 | 62.613 | 10.108 | 62.814 | 74.94 |
| 数字校准后，带内，含瞬态噪声 | 68.165 | 11.031 | 68.165 | 74.03 |
| 数字校准后，全奈奎斯特带宽，含瞬态噪声 | 60.130 | 9.696 | 60.638 | 74.03 |

- 前三行的后仿关闭了瞬态噪声。它包含版图寄生电容造成的权重失配和比较器的系统失调，不包含比较器热噪声、kT/C 噪声、器件随机失配和寄生电阻。失调只造成整体直流平移，不影响 SNDR。
- 后两行是同一评估序列打开 Spectre 瞬态噪声后的后仿，噪声带宽上限 30 GHz，比特流见 [s3_eval_noise.csv](data/s3_eval_noise.csv)。它在前三行的基础上加入了比较器热噪声和采样、开关的 kT/C 噪声，权重仍由无噪声的校准序列求得。项目顶部的 FFT 画的是这一段。**含噪声的带内 ENOB 为 11.031 bit，高于 11 bit 的最低要求，没有达到 11.3 bit 的优选目标。**超出最低要求的余量只有 0.03 bit，小于下面所说的统计起伏，不能当作有把握的达标。
- 由两种条件下全带宽 SNDR 的差推算，折算到输入端的附加噪声约 0.49 mV RMS，即 0.23 LSB，上一版为 0.68 mV。每侧采样电容为 65 个单元共 400 fF，约占顶板总电容的一半，比较器噪声折算到输入端时约放大 2.1 倍。按此估算，比较器约贡献 0.44 mV，采样的 kT/C 噪声约贡献 0.21 mV，两者合成 0.48 mV，与仿真相符。单位电容按要求保持与论文一致，没有为降低噪声而加大。
- 核心功耗为 40.8 µW。它是无噪声后仿中 30 次转换的电源平均电流乘以 1.1 V，包含由电源供给的参考驱动，不含测试台提供的时钟、使能和输入源。
- 256 点 FFT 在带内只有 15 个噪声频点，带内指标有统计起伏，不宜解读到小数点后两位以后。
- 桥接阵列低段的寄生使理想二进制权重下的带内 ENOB 只有 8.7 bit，数字校准是达到指标的必要步骤。

### 未覆盖的范围

- 只做了 TT 工艺角和电容寄生，没有做其他工艺角、温度、电源扫描和寄生电阻提取。
- 蒙特卡洛只对比较器开启器件失配，没有对 CDAC 电容失配和整机做统计仿真。
- 比较器校准码由测试台手动给定，没有片上校准逻辑。时钟、逐位使能、采样和复位信号仍由测试台提供。
- 桥接阵列的物理源网表是 CDL，没有回写第二阶段的 OA 原理图。

### 复现

第三阶段的版图生成、验证和仿真脚本保存在 `design/physical/`，其中含有服务器绝对路径，只在私有仓库中保留。在服务器工作目录中用 `csh -f c5env.csh python3 -IBu <脚本>` 运行。

| 脚本 | 作用 |
| --- | --- |
| `n1gen.py` | 版图生成库。逻辑行对、带 dummy 外圈的电容阵列、SKILL 输出、Calibre DRC 和 LVS |
| `n1cells.py`、`n1top.py` | 由第二阶段网表排出各行的器件顺序，拼接 `S3_core7` 并运行 DRC 和 LVS |
| `n1fill.py` | 运行 PDK 的 OD/PO 和金属填充规则，并入 GDS 后重新运行 DRC 和 LVS |
| `n1sim.py` | 整机电容提取，运行校准序列、评估序列、含噪声的评估序列和功耗仿真，导出比特流 |
| `n1t1.py`、`n1t2.py`、`n1probe.py` | 电容阵列和逻辑行的小规模试验单元，`crtmom` 容值表和 PCell 图形探查 |
| `c5lay.py`、`c5t6.py`、`c5x.py` | 生成 `S3_trim6`，运行 DRC、LVS 和电容提取 |
| `c5y.py`、`c5m.py`、`c5fin.py` | 比较器逐位校准步长扫描、噪声、蒙特卡洛失配和逐样本校准 |
| `layout_png.py` | 把 GDS 渲染成版图图片 |

其余 `c5*.py` 等脚本属于上一版 `S3_core6` 的流程，保留作记录。

```bash
csh -f c5env.csh python3 -IBu n1top.py k7          # 生成 S3_core7，DRC 和 LVS
csh -f c5env.csh python3 -IBu n1fill.py k7 k7out   # 填充并复查
csh -f c5env.csh python3 -IBu n1sim.py pex sim power
```

**脚本以写模式打开同名版图单元**，重跑会覆盖 `S3_core7`、`S3_t1` 和 `S3_t2`。把服务器上的 `s3_c7cal.csv`、`s3_c7eval.csv` 和 `s3_c7evaln.csv` 传回 `data/` 并改名为 `s3_cal.csv`、`s3_eval.csv` 和 `s3_eval_noise.csv` 后，在项目根目录无界面重画两张图。版图图片用 `py -3 design/physical/layout_png.py <k7out.gds> S3_core7 data/s3_layout.png` 生成。

```powershell
matlab -wait -noFigureWindows -batch "cd data; s3_fft; s3_comparator"
```
