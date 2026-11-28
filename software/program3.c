int main(void)
{
	volatile unsigned int *memory =
		(volatile unsigned int *)0x100;

	*memory = 100;

	int result = *memory;

	asm volatile(
		"mv a0, %0\n\t"
		"ebreak"
		:
		: "r"(result)
		: "a0", "memory"
	);

	for (;;) {}
}
