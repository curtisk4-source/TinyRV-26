int main(void)
{
	volatile int a = 10;
	volatile int b = 5;

	int and_result = a & b;
	int or_result = a | b;
	int xor_result = a ^ b;

	int result = xor_result;

	asm volatile(
		"mv a0, %0\n\t"
		"ebreak"
		:
		: "r"(result)
		: "a0", "memory"
	);

	for (;;) {}
}
