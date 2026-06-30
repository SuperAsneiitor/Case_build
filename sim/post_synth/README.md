# tinyriscv Post-Synthesis Simulation Flow

## 概述

后仿真流程：RTL → Yosys 综合生成门级网表 → iverilog 编译门级网表 + 测试平台 → vvp 门级仿真 → 与 pre-synth 结果对比。

## 准备工作

```bash
# 安装依赖工具
sudo apt install yosys iverilog
```

## 文件说明

```
sim/post_synth/
├── run_post_synth.py       # 主脚本（一键运行完整流程）
├── yosys_synth.ys          # Yosys 综合脚本
├── tb_post_synth.v         # 后仿真专用 testbench（使用顶层端口）
├── ys_cells.v              # Yosys 标准单元仿真模型（备用）
├── post_synth_netlist.v    # 【生成】门级网表
├── out_post.vvp            # 【生成】编译后的仿真文件
├── yosys_synth.log         # 【生成】综合日志
├── iverilog_post.log       # 【生成】编译日志
└── vvp_post.log            # 【生成】仿真输出
```

## 使用方式

### 首次运行（含综合）

```bash
cd sim/post_synth
python3 run_post_synth.py --synth
```

### 跳过综合（复用已有网表）

```bash
python3 run_post_synth.py
```

### 指定测试程序

```bash
python3 run_post_synth.py --synth --bin ../inst.data
```

### 清理生成文件

```bash
python3 run_post_synth.py --clean
```

## 仿真流程对比

| 项目 | Pre-Synth (前仿) | Post-Synth (后仿) |
|------|-----------------|-------------------|
| 仿真对象 | RTL 源代码 | 门级网表 |
| Testbench | `tb/tinyriscv_soc_tb.v` | `tb_post_synth.v` |
| 层次化引用 | `u_tinyriscv.u_regs.regs[26]` | ❌ 不可用（网表无保留层次） |
| 测试判定 | 监视 `regs[26/27]` | 监视顶层端口 `over/succ` |
| 单元延迟 | 零延迟 | 可根据 SDF 标注 |
| JTAG 测试 | ✅ 支持 | ❌ 不支持（大量层次化引用） |
| 运行脚本 | `sim_default_nowave.py` | `run_post_synth.py` |

## 与前仿的关键差异

1. **门级网表结构**：综合后设计变为标准单元互连，原有的 RTL 层次结构被展平或重命名，无法通过层次化路径访问内部寄存器。

2. **测试判定方式**：后仿 testbench 使用顶层端口 `over` 和 `succ`（前仿则通过 `u_tinyriscv.u_regs.regs[26/27]` 层次化引用）：
   - `over == 0` → 测试完成
   - `succ == 0` → 测试成功

3. **ROM 初始化**：`$readmemh` 加载 inst.data 到 `u_rom._rom`，仅在 yosys `memory -nomap` 保留存储器数组时可用。

4. **JTAG 测试**：后仿不支持 JTAG 路径，因为 testbench 中大量跨模块引用（`ir_reg`, `dtm_req_valid`, `dmstatus` 等）在门级网表中不存在。

## 故障排查

### iverilog 报 "Unknown module $_AND_"

Yosys 标准单元仿真模型未找到。检查：
```bash
ls /usr/share/yosys/simcells.v
```
如果不存在，脚本会自动使用 `ys_cells.v` 备用模型。

### vvp 超时

门级网表的仿真速度远慢于 RTL 仿真（可能 100x+）。调整超时时间：
```python
# run_post_synth.py step_simulate() 中
ret = run_cmd([VVP_EXE, VVP_OUT], ..., timeout=300)  # 增大超时
```

### pre-synth 和 post-synth 结果不一致

常见原因：
1. 综合优化改变了逻辑行为（检查 yosys 日志中的 warning）
2. 门级网表中存在未初始化寄存器（reset 逻辑是否正确？）
3. 存储器初始化方式不匹配
4. CDC 路径在门级仿真中产生 X 态传播
