# ============================================================================
#  muldiv.s -- every multiply and divide instruction, plus the ISA's no-trap
#              edge cases. This path has never executed in the assembled core.
#
#  Results go to a table at 0x1000 so the RTL dump and the model dump can be
#  diffed word for word.
#
#  addr    value      what
#  0x1000  0000002a   mul     6 * 7
#  0x1004  00000001   mul     -1 * -1              low word
#  0x1008  00000000   mulh    -1 * -1              signed   x signed,   high
#  0x100c  fffffffe   mulhu   -1 * -1              unsigned x unsigned, high
#  0x1010  ffffffff   mulhsu  -1 * -1              signed   x unsigned, high
#  0x1014  00000000   mul     2^16 * 2^16          low word (all of it carried)
#  0x1018  00000001   mulhu   2^16 * 2^16          high word
#  0x101c  00000003   div      7 /  2
#  0x1020  fffffffd   div     -7 /  2              truncates toward zero
#  0x1024  fffffffd   div      7 / -2
#  0x1028  00000003   div     -7 / -2
#  0x102c  00000001   rem      7 %  2
#  0x1030  ffffffff   rem     -7 %  2              sign of the DIVIDEND
#  0x1034  00000001   rem      7 % -2              sign of the DIVIDEND
#  0x1038  ffffffff   rem     -7 % -2
#  0x103c  00000003   divu     7 /  2
#  0x1040  00000001   remu     7 %  2
#  0x1044  7ffffffc   divu    0xfffffff9 / 2       -7 read as unsigned
#  0x1048  ffffffff   div      5 /  0              divide by zero
#  0x104c  ffffffff   divu     5 /  0
#  0x1050  00000005   rem      5 %  0              remainder = dividend
#  0x1054  00000005   remu     5 %  0
#  0x1058  80000000   div     -2^31 / -1           signed overflow, no trap
#  0x105c  00000000   rem     -2^31 % -1
# ============================================================================

    li   r14, 0x1000              # result table pointer

# ---- multiply: low word ----
    li   r1, 6
    li   r2, 7
    mul  r3, r1, r2
    sw   r3, 0(r14)

# ---- the three MULH signedness modes on the same operands ----
#  -1 as signed is -1; as unsigned it is 4294967295. The three high words
#  are all different, so this discriminates sign_a / sign_b properly.
    li   r1, -1
    li   r2, -1
    mul    r3, r1, r2
    sw     r3, 4(r14)
    mulh   r3, r1, r2
    sw     r3, 8(r14)
    mulhu  r3, r1, r2
    sw     r3, 12(r14)
    mulhsu r3, r1, r2
    sw     r3, 16(r14)

# ---- a product that lands entirely in the high word ----
    li   r1, 0x10000
    li   r2, 0x10000
    mul   r3, r1, r2
    sw    r3, 20(r14)
    mulhu r3, r1, r2
    sw    r3, 24(r14)

# ---- signed divide: all four sign combinations ----
    li   r1, 7
    li   r2, 2
    div  r3, r1, r2
    sw   r3, 28(r14)

    li   r1, -7
    li   r2, 2
    div  r3, r1, r2
    sw   r3, 32(r14)

    li   r1, 7
    li   r2, -2
    div  r3, r1, r2
    sw   r3, 36(r14)

    li   r1, -7
    li   r2, -2
    div  r3, r1, r2
    sw   r3, 40(r14)

# ---- signed remainder: takes the sign of the dividend ----
    li   r1, 7
    li   r2, 2
    rem  r3, r1, r2
    sw   r3, 44(r14)

    li   r1, -7
    li   r2, 2
    rem  r3, r1, r2
    sw   r3, 48(r14)

    li   r1, 7
    li   r2, -2
    rem  r3, r1, r2
    sw   r3, 52(r14)

    li   r1, -7
    li   r2, -2
    rem  r3, r1, r2
    sw   r3, 56(r14)

# ---- unsigned divide and remainder ----
    li   r1, 7
    li   r2, 2
    divu r3, r1, r2
    sw   r3, 60(r14)
    remu r3, r1, r2
    sw   r3, 64(r14)

# the same bits read as unsigned give a completely different quotient
    li   r1, -7                   # 0xfffffff9
    li   r2, 2
    divu r3, r1, r2
    sw   r3, 68(r14)

# ---- divide by zero: defined, never traps ----
    li   r1, 5
    li   r2, 0
    div  r3, r1, r2
    sw   r3, 72(r14)
    divu r3, r1, r2
    sw   r3, 76(r14)
    rem  r3, r1, r2
    sw   r3, 80(r14)
    remu r3, r1, r2
    sw   r3, 84(r14)

# ---- signed overflow: -2^31 / -1 does not fit, and does not trap ----
    li   r1, 0x80000000
    li   r2, -1
    div  r3, r1, r2
    sw   r3, 88(r14)
    rem  r3, r1, r2
    sw   r3, 92(r14)

# ---- halt ----
    li   r15, 0x1ffc
    sw   r0, 0(r15)