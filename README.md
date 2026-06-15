# Case_build — tinyriscv ASIC Synthesis

基于 [tinyriscv](https://github.com/liangkangnan/tinyriscv) 的 ASIC 综合交付包。

## 目录结构

```
rtl/
├── core/              # CPU 核 (三级流水线, RV32IM)
├── perips/            # 外设 (SRAM, ROM, UART, SPI, GPIO, Timer)
├── debug/             # JTAG 调试模块
├── soc/               # SoC 顶层
├── utils/             # 通用模块 (DFF, 同步器, 复位同步)
└── asic/              # ASIC Pad 封装层
syn/
├── tinyriscv.sdc      # SDC 时序约束
└── rtl_filelist.f     # RTL 文件列表
sim/
├── compile_rtl.py     # RTL 编译脚本
├── sim_new_nowave.py  # 单测试仿真
├── test_all_isa.py    # ISA 全量回归
├── sim_default_nowave.py
└── regression.log     # 仿真回归结果
tb/
└── tinyriscv_soc_tb.v # 仿真 testbench
tools/
└── BinToMem_CLI.py    # bin → mem 格式转换
```

## 仿真验证

### 环境依赖

- iverilog >= 11.0 + vvp
- python3
- gtkwave (可选，查看波形)

### 单指令测试

```bash
cd sim
python3 sim_new_nowave.py ../tests/isa/generated/rv32ui-p-add.bin inst.data
```

### 全量 ISA 回归

```bash
cd sim
python3 test_all_isa.py
```

### 手动编译运行

```bash
# 从项目根目录编译
iverilog -f syn/rtl_filelist.f -I rtl/core \
    -D 'OUTPUT="signature.output"' \
    -o sim/out.vvp tb/tinyriscv_soc_tb.v

# 运行仿真
cd sim
python3 ../tools/BinToMem_CLI.py ../tests/isa/generated/rv32ui-p-add.bin inst.data
vvp out.vvp

# 查看波形
gtkwave tinyriscv_soc_tb.vcd
```

## ASIC 综合

### Design Compiler

```tcl
analyze -format verilog -f syn/rtl_filelist.f
elaborate tinyriscv_soc_top
read_sdc syn/tinyriscv.sdc
compile_ultra
```

### Genus

```tcl
read_hdl -f syn/rtl_filelist.f
elaborate tinyriscv_soc_top
read_sdc syn/tinyriscv.sdc
syn_gen
syn_map
```

## ASIC 综合要点

1. **Memory 替换**: `rtl/perips/ram.v` 和 `rom.v` 中 `+define+ASIC` 后激活 Foundry SRAM/ROM macro 模板，需替换为实际 memory compiler 单元
2. **Pad 替换**: `rtl/asic/pad_wrappers.v` 中的 `FOUNDRY_PAD_*` 需替换为实际 foundry IO pad cell
3. **复位方案**: 外部异步复位经 `reset_sync` 同步释放，每个时钟域独立 sync
4. **时钟域**: `clk` (主域) 和 `jtag_TCK` (JTAG域) 异步，CDC 由 `full_handshake_rx/tx` 处理

## 验证状态

- ✅ RV32IM 指令集全部 47 项 ISA 测试通过
- ✅ iverilog v12.0 仿真验证通过
- ✅ `syn/rtl_filelist.f` 一键编译验证通过

详见 `sim/regression.log`。
