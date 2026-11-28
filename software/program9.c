int main(void)
{
	volatile unsigned int *memory =
		(volatile unsigned int *)0x100;

	int a = 100;
	int b = 23;

	int sum = a + b;

	memory[1] = sum;

	int result = memory[1];

	asm volatile(
		"mv a0, %0\n\t"
		"ebreak"
		:
		: "r"(result)
		: "a0", "memory"
	);

	for (;;) {}
}
