# ============================================================================
#  alu_ops.s -- every base ALU operation in both register and immediate form.
#               Operands are chosen so each op gives a DIFFERENT answer from
#               its neighbours: a mis-wired local decode in the ALU top shows
#               up as one wrong word rather than passing by luck.
#
#  a = 0xf0f0f0f0   b = 0xff00ff00
#
#  addr    value      what
#  0x1000  00000008   add   5, 3
#  0x1004  00000002   sub   5, 3
#  0x1008  fffffffe   sub   3, 5              wraps, no trap
#  0x100c  f000f000   and   a, b
#  0x1010  fff0fff0   or    a, b
#  0x1014  0ff00ff0   xor   a, b
#  0x1018  00000000   sll   0x80000000, 4     bits shifted out
#  0x101c  08000000   srl   0x80000000, 4     zero fill
#  0x1020  f8000000   sra   0x80000000, 4     sign fill  <- differs from srl
#  0x1024  00000002   sll   1, 33             shift amount taken mod 32
#  0x1028  00000001   slt   -1, 1             signed:   -1 < 1
#  0x102c  00000000   sltu  -1, 1             unsigned: huge > 1
#  0x1030  00000000   slt    1, -1
#  0x1034  00000001   sltu   1, -1
#  0x1038  0000000f   addi  10, 5
#  0x103c  00000005   addi  10, -5            negative immediate
#  0x1040  000000f0   andi  a, 0x0f0
#  0x1044  f0f0f0ff   ori   a, 0x00f
#  0x1048  f0f0f00f   xori  a, 0x0ff
#  0x104c  f0f0f0f0   andi  a, -1             immediate sign-extends to all ones
#  0x1050  0000001e   slli  15, 1
#  0x1054  00000007   srli  15, 1
#  0x1058  ffffffff   srai  -1, 4             stays -1
#  0x105c  00000001   slti  -1, 1
#  0x1060  00000000   sltiu -1, 1
# ============================================================================

    li   r14, 0x1000

# ---- add / sub ----
    li   r1, 5
    li   r2, 3
    add  r3, r1, r2
    sw   r3, 0(r14)
    sub  r3, r1, r2
    sw   r3, 4(r14)
    sub  r3, r2, r1               # 3 - 5 wraps to -2
    sw   r3, 8(r14)

# ---- bitwise: same operands, three different answers ----
    li   r1, 0xf0f0f0f0
    li   r2, 0xff00ff00
    and  r3, r1, r2
    sw   r3, 12(r14)
    or   r3, r1, r2
    sw   r3, 16(r14)
    xor  r3, r1, r2
    sw   r3, 20(r14)

# ---- shifts: srl and sra differ only in the fill ----
    li   r1, 0x80000000
    li   r2, 4
    sll  r3, r1, r2
    sw   r3, 24(r14)
    srl  r3, r1, r2
    sw   r3, 28(r14)
    sra  r3, r1, r2
    sw   r3, 32(r14)

# shift amount is the operand modulo 32, so 33 behaves as 1
    li   r1, 1
    li   r2, 33
    sll  r3, r1, r2
    sw   r3, 36(r14)

# ---- signed vs unsigned compare on the same operands ----
    li   r1, -1
    li   r2, 1
    slt  r3, r1, r2
    sw   r3, 40(r14)
    sltu r3, r1, r2
    sw   r3, 44(r14)
    slt  r3, r2, r1
    sw   r3, 48(r14)
    sltu r3, r2, r1
    sw   r3, 52(r14)

# ---- immediate forms ----
    li   r1, 10
    addi r3, r1, 5
    sw   r3, 56(r14)
    addi r3, r1, -5
    sw   r3, 60(r14)

    li   r1, 0xf0f0f0f0
    andi r3, r1, 0x0f0
    sw   r3, 64(r14)
    ori  r3, r1, 0x00f
    sw   r3, 68(r14)
    xori r3, r1, 0x0ff
    sw   r3, 72(r14)
    andi r3, r1, -1               # immediate sign-extends: mask is all ones
    sw   r3, 76(r14)

    li   r1, 15
    slli r3, r1, 1
    sw   r3, 80(r14)
    srli r3, r1, 1
    sw   r3, 84(r14)

    li   r1, -1
    srai r3, r1, 4                # arithmetic shift of -1 is still -1
    sw   r3, 88(r14)
    slti  r3, r1, 1
    sw   r3, 92(r14)
    sltiu r3, r1, 1
    sw   r3, 96(r14)

# ---- halt ----
    li   r15, 0x1ffc
    sw   r0, 0(r15)