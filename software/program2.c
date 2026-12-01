int main(void)
{
        asm volatile(
                "addi t0, zero, -16\n\t"   // t0 = 0xFFFFFFF0
                "srai t0, t0, 2\n\t"       // t0 = 0xFFFFFFFC (-4, sign-extended)
                "srli t1, t0, 29\n\t"      // t1 = 7 (zero-extended)
                "slli t1, t1, 1\n\t"       // t1 = 14
                "addi t2, zero, 1\n\t"     // shift amount = 1
                "sra  t0, t0, t2\n\t"      // t0 = 0xFFFFFFFE (-2, sign-extended)
                "sll  t1, t1, t2\n\t"      // t1 = 28
                "srl  t2, t0, t1\n\t"      // t2 = 0xFFFFFFFE >>> 28 = 15 (zero-extended)
                "add  a0, t1, t2\n\t"      // a0 = 28 + 15 = 43 (0x2b)
                "ebreak\n\t"
                :
                :
                : "t0", "t1", "t2", "a0", "memory"
        );

        for (;;) {}
}
