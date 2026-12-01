__attribute__((naked)) int main(void)
{
        asm volatile(
                "lui   t3, 2\n\t"
                "auipc t1, 1\n\t"
                "jal   t0, 1f\n\t"
                "addi  t3, zero, 99\n\t"
                "1:\n\t"
                "sub   t2, t1, t0\n\t"
                "add   a0, t3, t2\n\t"
                "ebreak\n\t"
        );
}