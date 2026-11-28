int main(void)
{
	int a = 15;

	int shifted = a << 3;

	int result = shifted + 0;

	asm volatile(
		"mv a0, %0\n\t"
		"ebreak"
		:
		: "r"(result)
		: "a0", "memory"
	);

	for (;;) {}
}
