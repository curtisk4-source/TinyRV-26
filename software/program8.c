int main(void)
{
	asm volatile(

		"jal t0, 1f\n\t"

		"addi a0, zero, 99\n\t"

		"1:\n\t"

		"addi a0, t0, 21\n\t"

		"ebreak\n\t"

		:
		:
		: "t0", "a0", "memory"
	);

	for (;;) {}
}
