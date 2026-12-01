#!/bin/bash

# Always run from the project root directory
ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR" || exit 1

TB_DIR="${ROOT_DIR}/simulation"
MEM_DIR="${ROOT_DIR}/software"

if [ ! -d "$TB_DIR" ]; then
    echo "ERROR: Could not find simulation/ directory at ${TB_DIR}."
    exit 1
fi

TOTAL_SUITES=0
PASSED_SUITES=0
FAILED_SUITES=0
SUMMARY_LINES=()

run_tb() {
    local name="$1"
    local out_file="$2"
    local run_dir="$3"
    shift 3

    TOTAL_SUITES=$((TOTAL_SUITES + 1))

    echo ""
    echo "=================================="
    echo "Testing ${name}..."
    echo "=================================="

    if ! iverilog -g2012 -I "${ROOT_DIR}/src" -o "${TB_DIR}/${out_file}" "$@"; then
        echo "[COMPILE ERROR] ${name}"
        FAILED_SUITES=$((FAILED_SUITES + 1))
        SUMMARY_LINES+=("  [FAIL] ${name} (compilation error)")
        return
    fi

    local output
    output=$(cd "$run_dir" && vvp "${TB_DIR}/${out_file}" 2>&1)
    local vvp_status=$?
    echo "$output"

    # Strip benign zero-error/zero-fail summary lines before checking for failures
    local filtered_output
    filtered_output=$(echo "$output" | grep -Eiv '(failed|errors?)[[:space:]]*:[[:space:]]*0|\b0[[:space:]]+(failed|errors?)\b')

    if [ $vvp_status -ne 0 ] || echo "$filtered_output" | grep -Eqi '\b(FAIL|FAILED|ERROR|MISMATCH|TIMEOUT)\b|Unable to open'; then
        FAILED_SUITES=$((FAILED_SUITES + 1))
        SUMMARY_LINES+=("  [FAIL] ${name}")
    else
        PASSED_SUITES=$((PASSED_SUITES + 1))
        local prog_count
        prog_count=$(echo "$output" | grep -E 'Programs passed' | sed 's/^[[:space:]]*//')
        if [ -n "$prog_count" ]; then
            SUMMARY_LINES+=("  [PASS] ${name} (${prog_count})")
        else
            SUMMARY_LINES+=("  [PASS] ${name}")
        fi
    fi
}

echo "=================================="
echo "   TINY RISCV TESTBENCH SUITE"
echo "=================================="

run_tb "ALU"                                "alu_test.out"                 "$TB_DIR"  "${ROOT_DIR}/src/alu.v" "${TB_DIR}/alu_tb.v"
run_tb "Writeback"                          "writeback_test.out"           "$TB_DIR"  "${ROOT_DIR}/src/writeback.v" "${TB_DIR}/writeback_tb.v"
run_tb "Register File"                      "register_file_test.out"       "$TB_DIR"  "${ROOT_DIR}/src/register_file.v" "${TB_DIR}/register_file_tb.v"
run_tb "Program Counter"                    "program_counter_test.out"     "$TB_DIR"  "${ROOT_DIR}/src/program_counter.v" "${TB_DIR}/program_counter_tb.v"
run_tb "PC Logic"                           "pc_logic_test.out"            "$TB_DIR"  "${ROOT_DIR}/src/pc_logic.v" "${TB_DIR}/pc_logic_tb.v"
run_tb "Immediate Generator"                "immediate_generator_test.out" "$TB_DIR"  "${ROOT_DIR}/src/immediate_generator.v" "${TB_DIR}/immediate_generator_tb.v"
run_tb "Control Unit"                       "control_unit_test.out"        "$TB_DIR"  "${ROOT_DIR}/src/control_unit.v" "${TB_DIR}/control_unit_tb.v"
run_tb "Instruction Memory"                 "instruction_memory_test.out"  "$MEM_DIR" "${ROOT_DIR}/src/instruction_memory.v" "${TB_DIR}/instruction_memory_tb.v"
run_tb "Data Memory"                        "data_memory_test.out"         "$TB_DIR"  "${ROOT_DIR}/src/data_memory.v" "${TB_DIR}/data_memory_tb.v"
run_tb "Tiny RISC-V (26-ISA / 10 Programs)" "tiny_riscv_onfpga_test.out"   "$MEM_DIR" \
       -s tiny_riscv_onfpga_tb "${ROOT_DIR}"/src/*.v "${ROOT_DIR}/fpga/fpga.v" "${ROOT_DIR}/fpga/tiny_riscv_onfpga_tb.v"

echo ""
echo "=================================="
echo "     GRAND TOTAL TEST RESULTS"
echo "=================================="
for line in "${SUMMARY_LINES[@]}"; do
    echo "$line"
done
echo "----------------------------------"
echo "Suites Tested : ${TOTAL_SUITES}"
echo "Suites Passed : ${PASSED_SUITES}"
echo "Suites Failed : ${FAILED_SUITES}"
echo "=================================="

if [ "$FAILED_SUITES" -eq 0 ]; then
    echo "   ALL TESTBENCH SUITES PASSED!"
    echo "=================================="
    exit 0
else
    echo "   SOME TESTBENCH SUITES FAILED!"
    echo "=================================="
    exit 1
fi