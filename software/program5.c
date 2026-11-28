int main(void)
{
	asm volatile(

		"addi t0, zero, 10\n\t"
		"addi t1, zero, 0\n\t"

		"1:\n\t"

		"add t1, t1, t0\n\t"
		"addi t0, t0, -1\n\t"

		"beq t0, zero, 2f\n\t"

		"jal zero, 1b\n\t"

		"2:\n\t"

		"addi a0, t1, 0\n\t"
		"ebreak\n\t"

		:
		:
		: "t0", "t1", "a0", "memory"
	);

	for (;;) {}
}
