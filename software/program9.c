int main(void)
{
        asm volatile(
                "addi  t0, zero, -1\n\t"   // 0xFFFFFFFF (signed -1, unsigned max)
                "addi  t1, zero, 1\n\t"    // 0x00000001

                "slt   a0, t0, t1\n\t"     // signed   -1 <  1 => 1 (true)
                "slt   t3, t1, t0\n\t"     // signed    1 < -1 => 0 (false)
                "sltu  t4, t0, t1\n\t"     // unsigned max < 1 => 0 (false)
                "sltu  t5, t1, t0\n\t"     // unsigned 1 < max => 1 (true)
                "slti  t6, t0, 1\n\t"      // signed   -1 <  1 => 1 (true)
                "slti  a1, t1, -1\n\t"     // signed    1 < -1 => 0 (false)
                "sltiu a2, t0, 1\n\t"      // unsigned max < 1 => 0 (false)
                "sltiu a3, t1, -1\n\t"     // unsigned 1 < max => 1 (true)

                "add   a0, a0, t5\n\t"     // sum of all 4 true checks (must = 4)
                "add   a0, a0, t6\n\t"
                "add   a0, a0, a3\n\t"

                "or    t3, t3, t4\n\t"     // OR of all 4 false checks (must = 0)
                "or    t3, t3, a1\n\t"
                "or    t3, t3, a2\n\t"
                "slli  t3, t3, 4\n\t"      // any non-zero false check sets bits [7:4]
                "or    a0, a0, t3\n\t"     // expected: 0x00000004
                "ebreak\n\t"
                :
                :
                : "t0", "t1", "t3", "t4", "t5", "t6",
                  "a0", "a1", "a2", "a3", "memory"
        );

        for (;;) {}
}