int main(void)
{
        asm volatile(
                "addi t0, zero, 0xaa\n\t"  // 0xaa (10101010)
                "andi t1, t0, 0x0f\n\t"    // 0x0a (clears upper nibble)
                "ori  t1, t1, 0x50\n\t"    // 0x5a (sets bits 6 and 4)
                "xori a0, t1, 0xff\n\t"    // 0xa5 (flips low byte -> 165)
                "ebreak\n\t"
                :
                :
                : "t0", "t1", "a0", "memory"
        );

        for (;;) {}
}