int main(void)
{
	asm volatile(

		"addi t0, zero, 7\n\t"
		"addi t1, zero, 7\n\t"

		"beq t0, t1, 1f\n\t"

		"addi a0, zero, 2\n\t"
		"jal zero, 2f\n\t"

		"1:\n\t"
		"addi a0, zero, 1\n\t"

		"2:\n\t"
		"ebreak\n\t"

		:
		:
		: "t0", "t1", "a0", "memory"
	);

	for (;;) {}
}
