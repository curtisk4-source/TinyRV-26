int main(void)
{
	asm volatile(

		"addi t0, zero, 42\n\t"

		"andi t1, t0, 63\n\t"

		"ori t1, t1, 256\n\t"

		"xori a0, t1, 256\n\t"

		"ebreak\n\t"

		:
		:
		: "t0", "t1", "a0", "memory"
	);

	for (;;) {}
}
