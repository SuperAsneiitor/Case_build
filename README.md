# Case_build — tinyriscv ASIC Synthesis

基于 [tinyriscv](https://github.com/liangkangnan/tinyriscv) 的 ASIC 综合交付包。

## 目录结构

```
rtl/
├── core/          # CPU 核 (三级流水线, RV32IM)
├── perips/        # 外设 (SRAM, ROM, UART, SPI, GPIO, Timer)
├── debug/         # JTAG 调试模块
├── soc/           # SoC 顶层
├── utils/         # 通用模块 (DFF, 同步器, 复位同步)
└── asic/          # ASIC Pad 封装层
syn/
├── tinyriscv.sdc     # SDC 时序约束
└── rtl_filelist.f   # RTL 文件列表
```

## 快速开始

### 仿真验证 (iverilog)

```bash
iverilog -f syn/rtl_filelist.f -I rtl/core \
    -D 'OUTPUT="signature.output"' \
    -o sim/out.vvp tb/tinyriscv_soc_tb.v
vvp sim/out.vvp
```

### 综合 (Design Compiler)

```tcl
# 读入 RTL
analyze -format verilog -f syn/rtl_filelist.f
elaborate tinyriscv_soc_top

# 读入约束
read_sdc syn/tinyriscv.sdc

# 综合
compile_ultra
```

### 综合 (Genus)

```tcl
read_hdl -f syn/rtl_filelist.f
elaborate tinyriscv_soc_top
read_sdc syn/tinyriscv.sdc
syn_gen
syn_map
```

## ASIC 综合要点

1. **Memory 替换**: `rtl/perips/ram.v` 和 `rom.v` 中定义 `+define+ASIC` 后激活 Foundry SRAM/ROM macro 模板，需替换为实际 memory compiler 单元
2. **Pad 替换**: `rtl/asic/pad_wrappers.v` 中的 `FOUNDRY_PAD_*` 需替换为实际 foundry IO pad cell
3. **复位方案**: 外部异步复位经 `reset_sync` 同步释放，每个时钟域独立 sync
4. **时钟域**: `clk` (主域) 和 `jtag_TCK` (JTAG域) 异步，CDC 由 `full_handshake_rx/tx` 处理

## 验证状态

- ✅ RV32IM 指令集全部 47 项 ISA 测试通过
- ✅ iverilog v12.0 仿真验证通过
