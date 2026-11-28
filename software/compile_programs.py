from pathlib import Path
import subprocess

# Always use the directory containing this script
BASE_DIR = Path(__file__).resolve().parent

# RISC-V compiler
CC = r"C:\Users\Kevin\OneDrive\Desktop\ECE287\tiny_riscv\riscv\xpack-riscv-none-elf-gcc-15.2.0-1-win32-x64\xpack-riscv-none-elf-gcc-15.2.0-1\bin\riscv-none-elf-gcc.exe"
OBJCOPY = r"C:\Users\Kevin\OneDrive\Desktop\ECE287\tiny_riscv\riscv\xpack-riscv-none-elf-gcc-15.2.0-1-win32-x64\xpack-riscv-none-elf-gcc-15.2.0-1\bin\riscv-none-elf-objcopy.exe"

# Compile all 10 programs
for i in range(10):

	source_file = BASE_DIR / f"program{i}.c"
	elf_file = BASE_DIR / f"program{i}.elf"
	binary_file = BASE_DIR / f"program{i}.bin"
	memory_file = BASE_DIR / f"program{i}.mem"
	program_address = i * 0x1000

	print(f"\nCompiling program{i}.c")

	# Compile C program
	subprocess.run([
		CC,
		"-march=rv32i",
		"-mabi=ilp32",
		"-O0",
		"-ffreestanding",
		"-fno-pic",
		"-msmall-data-limit=0",
		"-nostdlib",
		"-Wl,-e,main",
		"-o", str(elf_file),
		f"-Wl,-Ttext=0x{program_address:08x}",
		str(source_file)
	], check=True)

	# Convert ELF to binary
	subprocess.run([
		OBJCOPY,
		"-O", "binary",
		str(elf_file),
		str(binary_file)
	], check=True)

	# Read compiled binary
	data = binary_file.read_bytes()

	# Pad to a multiple of 4 bytes
	while len(data) % 4:
		data += b"\x00"

	# Convert little-endian bytes into 32-bit words
	with open(memory_file, "w") as f:

		for j in range(0, len(data), 4):

			word = int.from_bytes(data[j:j+4], "little")

			f.write(f"{word:08x}\n")

	print(f"Created: {memory_file}")
	print(f"Instructions: {len(data) // 4}")

print("\nAll programs compiled successfully!")
