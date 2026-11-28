#!/bin/bash

set -e

# Always run from the simulation directory
cd "$(dirname "$0")"

echo "=================================="
echo "   TINY RISCV TESTBENCH SUITE"
echo "=================================="

echo ""
echo "Testing ALU..."
iverilog -g2012 -o alu_test.out ../src/alu.v alu_tb.v
vvp alu_test.out

echo ""
echo "Testing Writeback..."
iverilog -g2012 -o writeback_test.out ../src/writeback.v writeback_tb.v
vvp writeback_test.out

echo ""
echo "Testing Register File..."
iverilog -g2012 -o register_file_test.out ../src/register_file.v register_file_tb.v
vvp register_file_test.out

echo ""
echo "Testing Program Counter..."
iverilog -g2012 -o program_counter_test.out ../src/program_counter.v program_counter_tb.v
vvp program_counter_test.out

echo ""
echo "Testing Instruction Memory..."
iverilog -g2012 -o instruction_memory_test.out ../src/instruction_memory.v instruction_memory_tb.v
vvp instruction_memory_test.out

echo ""
echo "Testing Data Memory..."
iverilog -g2012 -o data_memory_test.out ../src/data_memory.v data_memory_tb.v
vvp data_memory_test.out

echo ""
echo "Testing Tiny RISC-V on FPGA..."
iverilog -g2012 -o tiny_riscv_onfpga_test.out ../src/*.v ../fpga/fpga.v ../fpga/tiny_riscv_onfpga_tb.v
vvp tiny_riscv_onfpga_test.out

echo ""
echo "=================================="
echo " ALL SIMULATIONS COMPLETED!"
echo "=================================="