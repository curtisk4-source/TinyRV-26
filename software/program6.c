int main(void)
{
        asm volatile(
                "addi t0, zero, 12\n\t"    // 0b1100
                "addi t1, zero, 10\n\t"    // 0b1010
                "and  t2, t0, t1\n\t"      // 0x8
                "or   t3, t0, t1\n\t"      // 0xe
                "xor  t4, t0, t1\n\t"      // 0x6
                "slli t2, t2, 8\n\t"       // 0x800
                "slli t3, t3, 4\n\t"       // 0x0e0
                "add  a0, t2, t3\n\t"      // 0x8e0
                "add  a0, a0, t4\n\t"      // 0x8e6 (2278)
                "ebreak\n\t"
                :
                :
                : "t0", "t1", "t2", "t3", "t4", "a0", "memory"
        );

        for (;;) {}
}