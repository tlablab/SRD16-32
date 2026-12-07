# ============================================================================
#  constants.s -- the lui + addi idiom for building 32-bit values.
#
#  The subtle case is the carry: addi sign-extends its 12-bit immediate, so
#  when bit 11 of the low half is set the low part goes NEGATIVE and the
#  assembler must pre-increment the upper 20 bits to compensate. Half these
#  values exercise that path and half do not, so a broken carry shows up as
#  exactly the values with bit 11 set being 0x1000 too low.
#
#  addr    value      low 12   bit 11   carry needed?
#  0x1000  deadbeef   0xeef    1        yes
#  0x1004  12345678   0x678    0        no
#  0x1008  80000000   0x000    0        no
#  0x100c  ffffffff   0xfff    1        yes  (fits in 12 bits: one addi only)
#  0x1010  00000800   0x800    1        yes  (smallest carry case)
#  0x1014  000007ff   0x7ff    0        no   (largest value with no lui)
#  0x1018  fffff800   0x800    1        yes  (most negative 12-bit value)
#  0x101c  00001000   0x000    0        no   (lui only, low half zero)
#  0x1020  7fffffff   0xfff    1        yes  (largest positive word)
#  0x1024  00000000   -        -        zero
#  0x1028  deadbeef   built by hand with an explicit lui + addi
#  0x102c  00000001   the hand-built value equals the li-built one
# ============================================================================

    li   r14, 0x1000

    li   r1, 0xdeadbeef
    sw   r1, 0(r14)

    li   r1, 0x12345678
    sw   r1, 4(r14)

    li   r1, 0x80000000
    sw   r1, 8(r14)

    li   r1, 0xffffffff           # -1: fits in a signed 12-bit field
    sw   r1, 12(r14)

    li   r1, 0x00000800           # smallest value whose low half sets bit 11
    sw   r1, 16(r14)

    li   r1, 0x000007ff           # largest immediate needing no lui at all
    sw   r1, 20(r14)

    li   r1, 0xfffff800           # most negative 12-bit value
    sw   r1, 24(r14)

    li   r1, 0x00001000           # low half is zero, so lui does all the work
    sw   r1, 28(r14)

    li   r1, 0x7fffffff
    sw   r1, 32(r14)

    li   r1, 0
    sw   r1, 36(r14)

# ---- the same constant built by hand, to check the pseudo-op's maths ----
#  0xdeadbeef: low 12 bits are 0xeef, whose bit 11 is set, so the upper
#  field is 0xdeadb + 1 = 0xdeadc and the addi supplies -0x111.
    lui  r2, 0xdeadc
    addi r2, r2, -0x111
    sw   r2, 40(r14)

    li   r3, 0xdeadbeef
    sub  r4, r2, r3               # zero if they agree
    slti r5, r4, 1                # 1 when the difference is <= 0
    sltiu r6, r4, 1               # 1 when the difference is 0 (unsigned)
    sw   r6, 44(r14)              # 1 means hand-built == li-built

# ---- halt ----
    li   r15, 0x1ffc
    sw   r0, 0(r15)