# JSSC2021 · 65 nm 10 位 SAR ADC

![最终版 SAR65 ADC 输出码流与 FFT 频谱，采样率 10 MS/s，SNDR 62.005 dB](data/mom8.png)

## 项目简介

本项目以 JSSC 2021 的噪声整形 SAR ADC 论文为参考，分阶段复现原理图并为后续版图做准备。当前完成的是基础 10 位差分 SAR 核心。`SAR65_core` 由静态 CMOS SAR 逻辑、StrongARM 比较器、三端 `crtmom` 电容阵列及其 MOS 开关组成。在 TT、1.1 V、10 MS/s 条件下，605.46875 kHz 连续正弦仿真的 SNDR 为 **62.005 dB**。时钟和逐位使能由测试台提供，暂未实现片内时序发生器、论文中的分裂阵列、冗余判决与噪声整形。

[最终版 FFT 与码流波形](data/mom8.png) · [MATLAB 指标](data/mom8_metrics.csv) · [原理图与仿真生成脚本](design/sar65.py) · [项目要求](prompt.md)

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

## 当前版本 SAR65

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
