int main(void)
{
	int a = 10;
	int b = 20;

	int result = a + b;

	asm volatile(
		"mv a0, %0\n\t"
		"ebreak"
		:
		: "r"(result)
		: "a0", "memory"
	);

	for (;;) {}
}