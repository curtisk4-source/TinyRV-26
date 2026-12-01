TinyRV-26 Instruction Set Architecture & Hardware Implementation
==========================================================================

- Author : Kevin (ECE 287)
- Date   : December 1, 2026
- Target : Terasic DE1-SoC FPGA (Intel Cyclone V `5CSEMA5F31C6`)

TinyRV-26 is a custom 26-instruction subset of the 32-bit RISC-V base integer ISA (`RV32I`), designed and implemented in synthesizable Verilog HDL for bare-metal C execution and FPGA hardware demonstration. Rather than implementing hardware multiplication (`MUL`), sub-word byte/half-word loads/stores, Control/Status Registers (CSRs), or multiple conditional branch comparators, TinyRV-26 focuses on a clean, single-cycle-core Harvard microarchitecture with a 1-cycle synchronous M10K data-memory load stall, an `EBREAK`-based hardware halt controller, and an on-board DE1-SoC switch/7-segment user interface.

This document should be read alongside the official RISC-V Unprivileged and Privileged ISA Specifications:

- https://riscv.org/technical/specifications/

---

## Table of Contents

1. Architectural State
2. TinyRV-26 Instruction Overview
3. TinyRV-26 Instruction Encoding
   - 3.1. Instruction Formats
   - 3.2. Immediate Formats
4. TinyRV-26 Instruction Details
   - 4.1. Register-Register Arithmetic & Logic Instructions
   - 4.2. Register-Immediate Arithmetic & Logic Instructions
   - 4.3. Upper-Immediate Instructions
   - 4.4. Memory Access Instructions
   - 4.5. Control Flow Instructions (`BEQ`, `JAL`)
   - 4.6. System / Halt Instructions (`EBREAK`)
5. Execution Environment & Memory Map
6. Synthesized Pseudo-Instructions & Omitted RV32I Features
7. Repository Layout, Build Toolchain, and Verification

---

## 1. Architectural State
--------------------------------------------------------------------------

#### Data Formats

- TinyRV-26 operates exclusively on 32-bit (4-byte) two's-complement signed and unsigned integer values. Sub-word (`LB`, `LH`, `LBU`, `LHU`, `SB`, `SH`) and floating-point data types are not supported.

#### General Purpose Registers

- TinyRV-26 implements 31 general-purpose 32-bit registers (`x1`–`x31`) plus `x0`, which is hardwired to `32'h00000000` (writes to `x0` are ignored).
- In the DE1-SoC FPGA wrapper (`fpga.v`), register `x10` (`a0`) serves as the architectural return-value register captured upon `EBREAK` and displayed in hexadecimal across `HEX5`–`HEX0`.
- TinyRV-26 follows the standard RISC-V ABI register convention:

    + `x0`  : `zero`   the constant value 0 (hardwired)
    + `x1`  : `ra`     return address (caller saved)
    + `x2`  : `sp`     stack pointer (callee saved)
    + `x3`  : `gp`     global pointer
    + `x4`  : `tp`     thread pointer
    + `x5`  : `t0`     temporary register (caller saved)
    + `x6`  : `t1`     temporary register (caller saved)
    + `x7`  : `t2`     temporary register (caller saved)
    + `x8`  : `s0/fp`  saved register / frame pointer (callee saved)
    + `x9`  : `s1`     saved register (callee saved)
    + `x10` : `a0`     function argument / return value & FPGA result output
    + `x11` : `a1`     function argument / return value (caller saved)
    + `x12`–`x17` : `a2`–`a7`   function arguments (caller saved)
    + `x18`–`x27` : `s2`–`s11`  saved registers (callee saved)
    + `x28`–`x31` : `t3`–`t6`   temporary registers (caller saved)

#### Memory Architecture & Endianness

- TinyRV-26 implements a **Harvard memory architecture** separating read-only instruction storage from read/write data storage:
  - **Instruction Memory (`instruction_memory.v`):** Asynchronous 256-word (`256 x 32`-bit) ROM initialized via `$readmemh` from `program0.mem`–`program9.mem`. Each program slot is addressed on 4 KB (`0x1000`) boundaries (`0x0000`–`0x9000`).
  - **Data Memory (`data_memory.v`):** Synchronous `2560 x 32`-bit (10 KB) Cyclone V M10K block RAM covering byte addresses `0x00000000` to `0x000027FF`.
- **Endianness:** TinyRV-26 uses a **little-endian** byte ordering convention matching standard `RV32I` and `riscv-none-elf-gcc` output. Assuming byte `A` is at `0x0`, `B` at `0x1`, `C` at `0x2`, and `D` at `0x3`, loading the 32-bit word at `0x0` places `0xDCBA` into the destination register.
- **Alignment:** All `LW` and `SW` effective addresses must be 4-byte aligned (`addr[1:0] == 2'b00`).

---

## 2. TinyRV-26 Instruction Overview
--------------------------------------------------------------------------

TinyRV-26 implements **26 real RV32I instructions** across six functional groups:

- **R-Type ALU (10):** `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLL`, `SRL`, `SRA`, `SLT`, `SLTU`
- **I-Type ALU (9):** `ADDI`, `ANDI`, `ORI`, `XORI`, `SLLI`, `SRLI`, `SRAI`, `SLTI`, `SLTIU`
- **Upper Immediates (2):** `LUI`, `AUIPC`
- **Memory Access (2):** `LW`, `SW`
- **Control Flow (2):** `BEQ`, `JAL`
- **System / Halt (1):** `EBREAK`

#### Architectural Design Decisions

- **Single Branch Comparator (`BEQ`):** Only equality branching (`BEQ`) is decoded in hardware. Inequality (`BNE`) and signed/unsigned magnitude branches (`BLT`, `BGE`, `BLTU`, `BGEU`) are synthesized in software by pairing `SLT`/`SLTU`/`SLTI`/`SLTIU` with `BEQ` against `x0` (`zero`).
- **Direct Link Jumps (`JAL`):** `JAL` supports full 21-bit PC-relative jumps with `PC + 4` return-address writeback to `rd`. Indirect register jumps (`JALR`) are omitted to simplify the next-PC datapath.
- **Hardware Halt (`EBREAK`):** Executing `EBREAK` (`32'h00100073`) asserts the CPU `done` flag and freezes `PC` and register state until the next reset or `load_pc` pulse, allowing the FPGA wrapper to latch `a0` cleanly onto the 7-segment displays.

---

## 3. TinyRV-26 Instruction Encoding
--------------------------------------------------------------------------

TinyRV-26 uses standard 32-bit little-endian `RV32I` instruction encodings with six instruction formats (`R`, `I`, `S`, `B`, `U`, `J`) and five immediate encodings (`IMM_I`, `IMM_S`, `IMM_B`, `IMM_U`, `IMM_J`).

### 3.1. TinyRV-26 Instruction Formats

#### R-type (`0110011`)

```
  31        25 24     20 19     15 14  12 11      7 6           0
 +------------+---------+---------+------+---------+-------------+
 | funct7     | rs2     | rs1     |funct3| rd      | opcode      |
 +------------+---------+---------+------+---------+-------------+
```

#### I-type (`0010011`, `0000011`, `1110011`)

```
  31                  20 19     15 14  12 11      7 6           0
 +----------------------+---------+------+---------+-------------+
 | imm[11:0]            | rs1     |funct3| rd      | opcode      |
 +----------------------+---------+------+---------+-------------+
```

#### S-type (`0100011`)

```
  31        25 24     20 19     15 14  12 11      7 6           0
 +------------+---------+---------+------+---------+-------------+
 | imm[11:5]  | rs2     | rs1     |funct3|imm[4:0] | opcode      |
 +------------+---------+---------+------+---------+-------------+
```

#### B-type (`1100011`)

```
  31   30   25 24     20 19     15 14  12 11    8 7 6           0
 +----+-------+---------+---------+------+-------+-+-------------+
 |i[12|i[10:5]| rs2     | rs1     |funct3|i[4:1] |i| opcode      |
 +----+-------+---------+---------+------+-------+-+-------------+
                                                 ^-- imm[11]
```

#### U-type (`0110111`, `0010111`)

```
  31                                   12 11      7 6           0
 +---------------------------------------+---------+-------------+
 | imm[31:12]                            | rd      | opcode      |
 +---------------------------------------+---------+-------------+
```

#### J-type (`1101111`)

```
  31   30        21 20 19              12 11      7 6           0
 +----+------------+--+------------------+---------+-------------+
 |i[20| imm[10:1]  |i | imm[19:12]       | rd      | opcode      |
 +----+------------+--+------------------+---------+-------------+
                    ^-- imm[11]
```

### 3.2. TinyRV-26 Immediate Formats

All immediates produced by `immediate_generator.v` are 32 bits wide and sign-extended from bit `31` of the instruction word (`<-- 31` denotes sign-bit replication; `z` denotes a hardcoded `0` bit):

#### I-immediate (`imm_sel = 3'b000`)

```
  31                                        10        5 4     1  0
 +-----------------------------------------+-----------+-------+--+
 |                                  <-- 31 | 30:25     | 24:21 |20|
 +-----------------------------------------+-----------+-------+--+
```

#### S-immediate (`imm_sel = 3'b001`)

```
  31                                        10        5 4     1  0
 +-----------------------------------------+-----------+-------+--+
 |                                  <-- 31 | 30:25     | 11:8  |7 |
 +-----------------------------------------+-----------+-------+--+
```

#### B-immediate (`imm_sel = 3'b010`)

```
  31                                  12 11 10        5 4     1  0
 +--------------------------------------+--+-----------+-------+--+
 |                               <-- 31 |7 | 30:25     | 11:8  |z |
 +--------------------------------------+--+-----------+-------+--+
```

#### U-immediate (`imm_sel = 3'b011`)

```
  31 30               20 19           12 11                      0
 +--+-------------------+---------------+-------------------------+
 |31| 30:20             | 19:12         |                   <-- z |
 +--+-------------------+---------------+-------------------------+
```

#### J-immediate (`imm_sel = 3'b100`)

```
  31                  20 19           12 11 10        5 4     1  0
 +----------------------+---------------+--+-----------+-------+--+
 |               <-- 31 | 19:12         |20| 30:25     | 24:21 |z |
 +----------------------+---------------+--+-----------+-------+--+
```

---

## 4. TinyRV-26 Instruction Details
--------------------------------------------------------------------------

Conventions used in instruction semantics:

- `R[rx]`      : value of general-purpose register `rx` (`R[x0] == 0`)
- `sext(imm)`  : sign-extended 32-bit immediate value
- `M_4B[addr]` : 32-bit aligned word in `data_memory` at byte address `addr`
- `PC`         : current program counter (updates to `PC + 4` unless noted)
- `<s`, `<u`   : 32-bit signed and unsigned less-than comparisons

### 4.1. Register-Register Arithmetic & Logic Instructions

#### `ADD`
- **Summary:** Signed/unsigned addition of two registers (`ALUControl = 4'b0000`)
- **Assembly:** `add rd, rs1, rs2`
- **Semantics:** `R[rd] = R[rs1] + R[rs2]`
- **Encoding:** `opcode = 0110011`, `funct3 = 000`, `funct7 = 0000000`

#### `SUB`
- **Summary:** Two's-complement subtraction (`ALUControl = 4'b0001`)
- **Assembly:** `sub rd, rs1, rs2`
- **Semantics:** `R[rd] = R[rs1] - R[rs2]`
- **Encoding:** `opcode = 0110011`, `funct3 = 000`, `funct7 = 0100000`

#### `AND`
- **Summary:** Bitwise logical AND (`ALUControl = 4'b0010`)
- **Assembly:** `and rd, rs1, rs2`
- **Semantics:** `R[rd] = R[rs1] & R[rs2]`
- **Encoding:** `opcode = 0110011`, `funct3 = 111`, `funct7 = 0000000`

#### `OR`
- **Summary:** Bitwise logical OR (`ALUControl = 4'b0011`)
- **Assembly:** `or rd, rs1, rs2`
- **Semantics:** `R[rd] = R[rs1] | R[rs2]`
- **Encoding:** `opcode = 0110011`, `funct3 = 110`, `funct7 = 0000000`

#### `XOR`
- **Summary:** Bitwise logical XOR (`ALUControl = 4'b0100`)
- **Assembly:** `xor rd, rs1, rs2`
- **Semantics:** `R[rd] = R[rs1] ^ R[rs2]`
- **Encoding:** `opcode = 0110011`, `funct3 = 100`, `funct7 = 0000000`

#### `SLL`
- **Summary:** Shift left logical by lower 5 bits of `rs2` (`ALUControl = 4'b0101`)
- **Assembly:** `sll rd, rs1, rs2`
- **Semantics:** `R[rd] = R[rs1] << R[rs2][4:0]`
- **Encoding:** `opcode = 0110011`, `funct3 = 001`, `funct7 = 0000000`

#### `SRL`
- **Summary:** Shift right logical (zero-fill) by lower 5 bits of `rs2` (`ALUControl = 4'b0110`)
- **Assembly:** `srl rd, rs1, rs2`
- **Semantics:** `R[rd] = R[rs1] >> R[rs2][4:0]`
- **Encoding:** `opcode = 0110011`, `funct3 = 101`, `funct7 = 0000000`

#### `SRA`
- **Summary:** Shift right arithmetic (sign-extend) by lower 5 bits of `rs2` (`ALUControl = 4'b0111`)
- **Assembly:** `sra rd, rs1, rs2`
- **Semantics:** `R[rd] = $signed(R[rs1]) >>> R[rs2][4:0]`
- **Encoding:** `opcode = 0110011`, `funct3 = 101`, `funct7 = 0100000`

#### `SLT`
- **Summary:** Set `rd` to `1` if `rs1 < rs2` (signed), else `0` (`ALUControl = 4'b1000`)
- **Assembly:** `slt rd, rs1, rs2`
- **Semantics:** `R[rd] = (R[rs1] <s R[rs2]) ? 32'd1 : 32'd0`
- **Encoding:** `opcode = 0110011`, `funct3 = 010`, `funct7 = 0000000`

#### `SLTU`
- **Summary:** Set `rd` to `1` if `rs1 < rs2` (unsigned), else `0` (`ALUControl = 4'b1001`)
- **Assembly:** `sltu rd, rs1, rs2`
- **Semantics:** `R[rd] = (R[rs1] <u R[rs2]) ? 32'd1 : 32'd0`
- **Encoding:** `opcode = 0110011`, `funct3 = 011`, `funct7 = 0000000`

### 4.2. Register-Immediate Arithmetic & Logic Instructions

#### `ADDI`
- **Summary:** Add sign-extended 12-bit immediate (`ALUControl = 4'b0000`)
- **Assembly:** `addi rd, rs1, imm`
- **Semantics:** `R[rd] = R[rs1] + sext(imm[11:0])`
- **Encoding:** `opcode = 0010011`, `funct3 = 000`, `IMM_I`

#### `ANDI`
- **Summary:** Bitwise AND with sign-extended 12-bit immediate (`ALUControl = 4'b0010`)
- **Assembly:** `andi rd, rs1, imm`
- **Semantics:** `R[rd] = R[rs1] & sext(imm[11:0])`
- **Encoding:** `opcode = 0010011`, `funct3 = 111`, `IMM_I`

#### `ORI`
- **Summary:** Bitwise OR with sign-extended 12-bit immediate (`ALUControl = 4'b0011`)
- **Assembly:** `ori rd, rs1, imm`
- **Semantics:** `R[rd] = R[rs1] | sext(imm[11:0])`
- **Encoding:** `opcode = 0010011`, `funct3 = 110`, `IMM_I`

#### `XORI`
- **Summary:** Bitwise XOR with sign-extended 12-bit immediate (`ALUControl = 4'b0100`)
- **Assembly:** `xori rd, rs1, imm`
- **Semantics:** `R[rd] = R[rs1] ^ sext(imm[11:0])`
- **Encoding:** `opcode = 0010011`, `funct3 = 100`, `IMM_I`

#### `SLLI`
- **Summary:** Shift left logical by 5-bit shift amount `shamt = inst[24:20]` (`ALUControl = 4'b0101`)
- **Assembly:** `slli rd, rs1, shamt`
- **Semantics:** `R[rd] = R[rs1] << imm[4:0]`
- **Encoding:** `opcode = 0010011`, `funct3 = 001`, `funct7 = 0000000`

#### `SRLI`
- **Summary:** Shift right logical (zero-fill) by `shamt = inst[24:20]` (`ALUControl = 4'b0110`)
- **Assembly:** `srli rd, rs1, shamt`
- **Semantics:** `R[rd] = R[rs1] >> imm[4:0]`
- **Encoding:** `opcode = 0010011`, `funct3 = 101`, `funct7 = 0000000`

#### `SRAI`
- **Summary:** Shift right arithmetic (sign-extend) by `shamt = inst[24:20]` (`ALUControl = 4'b0111`)
- **Assembly:** `srai rd, rs1, shamt`
- **Semantics:** `R[rd] = $signed(R[rs1]) >>> imm[4:0]`
- **Encoding:** `opcode = 0010011`, `funct3 = 101`, `funct7 = 0100000`

#### `SLTI`
- **Summary:** Set `rd` to `1` if `rs1 < sext(imm)` (signed) (`ALUControl = 4'b1000`)
- **Assembly:** `slti rd, rs1, imm`
- **Semantics:** `R[rd] = (R[rs1] <s sext(imm[11:0])) ? 32'd1 : 32'd0`
- **Encoding:** `opcode = 0010011`, `funct3 = 010`, `IMM_I`

#### `SLTIU`
- **Summary:** Set `rd` to `1` if `rs1 < sext(imm)` (unsigned) (`ALUControl = 4'b1001`)
- **Assembly:** `sltiu rd, rs1, imm`
- **Semantics:** `R[rd] = (R[rs1] <u sext(imm[11:0])) ? 32'd1 : 32'd0`
- **Encoding:** `opcode = 0010011`, `funct3 = 011`, `IMM_I`

### 4.3. Upper-Immediate Instructions

#### `LUI`
- **Summary:** Load 20-bit upper immediate into `rd[31:12]` and zero `rd[11:0]`
- **Assembly:** `lui rd, imm`
- **Semantics:** `R[rd] = {imm[31:12], 12'b0}`
- **Encoding:** `opcode = 0110111`, `IMM_U`

#### `AUIPC`
- **Summary:** Add 20-bit upper immediate to current `PC` and write to `rd`
- **Assembly:** `auipc rd, imm`
- **Semantics:** `R[rd] = PC + {imm[31:12], 12'b0}`
- **Encoding:** `opcode = 0010111`, `IMM_U`

### 4.4. Memory Access Instructions

#### `LW`
- **Summary:** Load 32-bit word from synchronous M10K data memory (incurs 1-cycle `load_wait` stall)
- **Assembly:** `lw rd, imm(rs1)`
- **Semantics:** `R[rd] = M_4B[R[rs1] + sext(imm[11:0])]`
- **Encoding:** `opcode = 0000011`, `funct3 = 010`, `IMM_I`

#### `SW`
- **Summary:** Store 32-bit word into synchronous M10K data memory
- **Assembly:** `sw rs2, imm(rs1)`
- **Semantics:** `M_4B[R[rs1] + sext(imm[11:0])] = R[rs2]`
- **Encoding:** `opcode = 0100011`, `funct3 = 010`, `IMM_S`

### 4.5. Control Flow Instructions

#### `BEQ`
- **Summary:** Conditional branch if two registers are equal
- **Assembly:** `beq rs1, rs2, imm`
- **Semantics:** `PC = (R[rs1] == R[rs2]) ? (PC + sext(imm[12:0])) : (PC + 4)`
- **Encoding:** `opcode = 1100011`, `funct3 = 000`, `IMM_B`

#### `JAL`
- **Summary:** Unconditional PC-relative jump and link (`PC + 4` saved in `rd`)
- **Assembly:** `jal rd, imm`
- **Semantics:** `R[rd] = PC + 4; PC = PC + sext(imm[20:0])`
- **Encoding:** `opcode = 1101111`, `IMM_J`

### 4.6. System / Halt Instructions

#### `EBREAK`
- **Summary:** Halt processor execution, assert `done = 1`, and freeze `PC` and architectural state
- **Assembly:** `ebreak`
- **Semantics:** `done = 1'b1; PC = PC`
- **Encoding:** `32'h00100073` (`opcode = 1110011`, `funct3 = 000`, `imm = 12'h001`)

---

## 5. Execution Environment & Memory Map
--------------------------------------------------------------------------

- **Privilege Mode:** TinyRV-26 executes exclusively in bare-metal Machine Mode (`M-mode`) with direct physical addressing (no MMU, page tables, or traps).
- **Program Entry (`load_pc` / `start_pc`):** Rather than a fixed reset vector, the DE1-SoC wrapper (`fpga.v`) selects one of 10 resident programs via slide switches `SW[3:0]` (`0`–`9`), loads `start_pc = SW[3:0] * 32'h00001000` via `load_pc`, and starts execution when `KEY[1]` is pressed.

| Address Range | Region | Backing Hardware | Notes |
| :--- | :--- | :--- | :--- |
| `0x00000000`–`0x00000FFF` | Program Slot 0 (`program0.mem`) | `instruction_memory` ROM | `ADD`, `ADDI`, stack `SW`/`LW`, `EBREAK` |
| `0x00001000`–`0x00001FFF` | Program Slot 1 (`program1.mem`) | `instruction_memory` ROM | `SUB` |
| `0x00002000`–`0x00002FFF` | Program Slot 2 (`program2.mem`) | `instruction_memory` ROM | `SLL`, `SRL`, `SRA`, `SLLI`, `SRLI`, `SRAI` |
| `0x00003000`–`0x00003FFF` | Program Slot 3 (`program3.mem`) | `instruction_memory` ROM | M10K RAM `SW`/`LW` at `0x00000100` |
| `0x00004000`–`0x00004FFF` | Program Slot 4 (`program4.mem`) | `instruction_memory` ROM | `BEQ` (taken) |
| `0x00005000`–`0x00005FFF` | Program Slot 5 (`program5.mem`) | `instruction_memory` ROM | Loop (`1..10`), `BEQ` not-taken/taken, `JAL` |
| `0x00006000`–`0x00006FFF` | Program Slot 6 (`program6.mem`) | `instruction_memory` ROM | `AND`, `OR`, `XOR` |
| `0x00007000`–`0x00007FFF` | Program Slot 7 (`program7.mem`) | `instruction_memory` ROM | `ANDI`, `ORI`, `XORI` |
| `0x00008000`–`0x00008FFF` | Program Slot 8 (`program8.mem`) | `instruction_memory` ROM | `LUI`, `AUIPC`, forward link `JAL` |
| `0x00009000`–`0x00009FFF` | Program Slot 9 (`program9.mem`) | `instruction_memory` ROM | `SLT`, `SLTU`, `SLTI`, `SLTIU` |
| `0x00000000`–`0x000027FF` | Data Memory (`2560 x 32` words) | Cyclone V M10K RAM | Separate Harvard data space (`0x100` user, top stack) |

---

## 6. Synthesized Pseudo-Instructions & Omitted RV32I Features
--------------------------------------------------------------------------

Standard RISC-V assembly pseudo-instructions expand cleanly onto TinyRV-26 hardware primitives:

| Pseudo-Instruction | TinyRV-26 Expansion | Notes |
| :--- | :--- | :--- |
| `nop` | `addi x0, x0, 0` | Encoded as `32'h00000013` |
| `mv rd, rs1` | `addi rd, rs1, 0` | Register-to-register copy |
| `li rd, imm` | `lui rd, hi20` + `addi rd, rd, lo12` | 32-bit constant materialization |
| `j offset` | `jal x0, offset` | Unconditional jump discarding return address |
| `beqz rs1, offset` | `beq rs1, x0, offset` | Branch if equal to zero |
| `bnez rs1, offset` | `sltu t0, x0, rs1` + `beq t0, x0, offset` | Branch if not equal to zero |
| `blt rs1, rs2, offset` | `slt t0, rs1, rs2` + `beq t0, x0, ...` | Signed less-than branch via `SLT` + `BEQ` |
| `bge rs1, rs2, offset` | `slt t0, rs1, rs2` + `beq t0, x0, offset` | Signed greater-or-equal branch via `SLT` + `BEQ` |

**Omitted RV32I/M Features:** Hardware multiplication/division (`RV32M`), `JALR`, `BNE`/`BLT`/`BGE`/`BLTU`/`BGEU`, byte/half-word loads and stores (`LB`, `LH`, `LBU`, `LHU`, `SB`, `SH`), `FENCE`, `ECALL`, and CSR instructions (`CSRRW`/`CSRRS`/`CSRRC`).

---

## 7. Repository Layout, Build Toolchain, and Verification
--------------------------------------------------------------------------

```
tiny_riscv/
├── src/                        # Synthesizable TinyRV-26 CPU RTL
│   ├── tiny_riscv.v            # Top-level single-cycle + load-stall CPU datapath
│   ├── program_counter.v       # 32-bit PC register with reset, load_pc, enable, stall
│   ├── pc_logic.v              # Next-PC mux (PC+4, BEQ target, JAL target)
│   ├── instruction_memory.v    # 256x32 asynchronous ROM initialized from .mem files
│   ├── control_unit.v          # 26-instruction combinational decoder
│   ├── immediate_generator.v   # Sign-extending I/S/B/U/J immediate extractor
│   ├── register_file.v         # 32x32 dual-read, single-write register file (x0=0, a0 out)
│   ├── alu.v                   # 10-operation 32-bit ALU + zero flag
│   ├── data_memory.v           # 2560x32 synchronous M10K RAM + 1-cycle load_wait FSM
│   └── writeback.v             # Writeback mux (ALU/PC+4 vs. M10K load data)
├── fpga/                       # Terasic DE1-SoC wrapper & full-system testbench
│   ├── fpga.v                  # Debouncer, 4-state execution FSM, result cache, HEX0-5
│   └── tiny_riscv_onfpga_tb.v  # Automated 10-program end-to-end verification bench
├── simulation/                 # Unit testbenches for all 9 RTL submodules
├── software/                   # Bare-metal C test programs & build toolchain
│   ├── compile_programs.py     # Cross-compiles program0.c..program9.c via riscv-none-elf-gcc
│   ├── program0.c .. program9.c
│   └── program0.mem .. program9.mem
└── run_tests.sh                # Automated 10-suite Icarus Verilog regression runner
```

#### Building Software & Running All 10 Verification Suites

1. **Compile bare-metal C test programs** (requires xPack `riscv-none-elf-gcc` v15.2.0-1):
   ```bash
   python software/compile_programs.py
   ```
2. **Run all 10 unit and integration testbench suites** (requires Icarus Verilog `iverilog` / `vvp`):
   ```bash
   ./run_tests.sh
   ```
   All 10 test suites (9 module-level testbenches plus the 10-program end-to-end CPU testbench) pass (`Suites Passed : 10`, `Suites Failed : 0`), confirming 100% instruction coverage across all 26 implemented instructions prior to Quartus Prime synthesis for the DE1-SoC.