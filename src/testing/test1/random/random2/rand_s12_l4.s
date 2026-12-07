# Random SRD-16 test  --  seed=12 level=4 instrs~1500
# Regenerate exactly with: python tests/gen_random.py --seed 12 --level 4 --instrs 1500
# golden model: halt=mmio, 2387 steps
#@ halt=mmio
#@ r0=0x00000000 r1=0x00000000 r2=0x00000000 r3=0x00000000
#@ r4=0x00000000 r5=0x00008000 r6=0xfffffcbb r7=0x00000000
#@ r8=0x00000491 r9=0x00000000 r10=0x00000000 r11=0xfffff899
#@ r12=0x000003fc r13=0x00000001 r14=0xfffffdc9 r15=0x00001ffc
#@ m[0x0]=0x00000000 m[0x4]=0x000003fc m[0x8]=0x00000070 m[0xc]=0x00000000
#@ m[0x24]=0x00000230 m[0x38]=0x00000000 m[0x50]=0x00000000 m[0x70]=0x00000070
#@ m[0x8c]=0x00000258 m[0x94]=0x0000008c m[0x98]=0x000003af m[0xb0]=0x00000000
#@ m[0x14c]=0x00000000 m[0x168]=0x00000000 m[0x1d0]=0x00000000 m[0x1d4]=0x00000000
#@ m[0x208]=0x00000000 m[0x228]=0x25101000 m[0x248]=0xffffffff m[0x24c]=0x00000000
#@ m[0x25c]=0x00000000 m[0x2a0]=0x0000008c m[0x2c4]=0xfffffa42 m[0x348]=0x00000000
#@ m[0x364]=0x7dbf2000 m[0x380]=0x00000000 m[0x388]=0x00000000 m[0x398]=0x00000000
#@ m[0x3a4]=0xffffffa6 m[0x3c0]=0x4bad6e7b m[0x3e0]=0x00000000 m[0x3fc]=0x00000070
#@ m[0x404]=0x00000000 m[0x1ffc]=0x00000000

    # ---- prologue: seed working registers ----
    li     r2, 0x797d76de
    li     r3, 0x44dcda6a
    li     r4, 0xa8501e2c
    li     r5, 0x87751d4c
    li     r6, 0xaa99e079
    li     r7, 0x598b88db
    li     r8, 0x248174e5
    li     r9, 0x61b339ff
    li     r10, 0x02c7bff2
    li     r11, 0xff22a27b
    li     r12, 0x5fefe911
    li     r13, 0x7b87a9e2
    li     r14, 0x462804db

    # ---- random body ----
    addi   r10, r14, -858
    add    r5, r6, r2
    srli   r12, r2, 1
    srai   r12, r7, 5
    sub    r9, r13, r4
    slli   r10, r1, 10
    sra    r11, r15, r12
    andi   r3, r11, 94
    srai   r8, r9, 7
    mulhsu r14, r0, r12
    add    r10, r7, r13
    beq    r3, r7, .Lf1
    add    r6, r13, r8
    mul    r11, r14, r11
.Lf1:
    li     r1, 4
.Lb2:
    lui    r9, 0x7ad5c
    sll    r10, r5, r6
    add    r11, r8, r10
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r1, 0(r14)
    lw     r3, 0(r14)
    addi   r1, r1, -1
    bne    r1, r0, .Lb2
    xor    r7, r3, r7
    divu   r9, r8, r14
    sltu   r6, r1, r8
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r6, 12(r10)
    add    r2, r4, r8
    sra    r8, r1, r8
    or     r8, r11, r11
    add    r4, r4, r0
    srai   r8, r6, 24
    ori    r5, r15, 169
    sltu   r10, r12, r7
    bne    r10, r2, .Lf3
    xor    r3, r9, r5
    sltiu  r12, r11, 1523
    sra    r5, r14, r15
.Lf3:
    li     r1, 6
.Lb4:
    slli   r3, r0, 23
    srli   r13, r9, 14
    sll    r13, r5, r14
    mulhu  r13, r14, r14
    addi   r1, r1, -1
    bne    r1, r0, .Lb4
    srl    r10, r14, r1
    div    r12, r11, r0
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r9, 8(r9)
    lw     r9, 8(r9)
    li     r1, 6
.Lb5:
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r11, 12(r2)
    lw     r12, 12(r2)
    addi   r1, r1, -1
    bne    r1, r0, .Lb5
    ori    r11, r4, -834
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r13, 12(r2)
    lw     r12, 12(r2)
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r15, 12(r8)
    lw     r8, 12(r8)
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r3, 8(r5)
    sll    r12, r9, r4
    add    r5, r9, r1
    li     r1, 3
.Lb6:
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r6, 8(r13)
    mulh   r2, r11, r15
    addi   r1, r1, -1
    bne    r1, r0, .Lb6
    beq    r4, r12, .Lf7
    ori    r9, r13, 1134
    srai   r2, r8, 1
    lui    r9, 0xbb9db
    xori   r12, r11, 1276
.Lf7:
    srli   r4, r1, 14
    li     r1, 2
.Lb8:
    lui    r2, 0x39f1f
    mul    r13, r7, r15
    addi   r1, r1, -1
    bne    r1, r0, .Lb8
    sll    r10, r7, r12
    bne    r1, r11, .Lf9
    sltu   r9, r4, r8
    sub    r5, r15, r13
.Lf9:
    srli   r14, r10, 24
    srli   r14, r10, 12
    sll    r5, r12, r8
    sra    r10, r8, r8
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r15, 0(r3)
    lw     r10, 0(r3)
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r12, 8(r11)
    lw     r7, 8(r11)
    mulhsu r3, r12, r6
    ori    r11, r9, -886
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r1, 12(r12)
    lw     r12, 12(r12)
    srli   r4, r2, 19
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r9, 4(r9)
    lw     r13, 4(r9)
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r3, 8(r5)
    lw     r11, 8(r5)
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r14, 8(r13)
    lw     r9, 8(r13)
    or     r14, r7, r15
    sltiu  r11, r11, 734
    xor    r3, r12, r9
    srl    r10, r10, r5
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r4, 0(r8)
    lw     r3, 0(r8)
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r15, 12(r3)
    lw     r3, 12(r3)
    srl    r5, r8, r11
    addi   r10, r8, -90
    bne    r3, r15, .Lf10
    lui    r11, 0x1d9cf
    sra    r2, r12, r11
.Lf10:
    bne    r12, r0, .Lf11
    add    r4, r10, r2
    div    r11, r9, r7
    slt    r6, r12, r2
.Lf11:
    bne    r11, r9, .Lf12
    add    r3, r3, r4
    and    r4, r5, r5
    mulhu  r7, r12, r0
.Lf12:
    sra    r11, r10, r5
    xori   r6, r6, 1504
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r11, 8(r2)
    lw     r11, 8(r2)
    slt    r6, r0, r9
    mul    r4, r10, r7
    andi   r13, r2, -1052
    srl    r4, r10, r8
    sll    r7, r10, r1
    lui    r7, 0xf5c4f
    srli   r12, r15, 10
    slti   r9, r10, 1146
    slli   r12, r5, 30
    lui    r3, 0x67412
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r10, 0(r11)
    lw     r12, 0(r11)
    srl    r12, r6, r5
    addi   r4, r10, -681
    andi   r2, r15, 1817
    sra    r3, r7, r4
    lui    r14, 0x4ae3c
    mulhu  r11, r8, r8
    beq    r8, r0, .Lf13
    slti   r9, r6, -1017
    slti   r14, r1, -550
    addi   r2, r4, -1047
    or     r10, r2, r14
.Lf13:
    mulhsu r3, r9, r2
    srli   r2, r0, 9
    beq    r8, r11, .Lf14
    sub    r7, r5, r14
    mulh   r13, r13, r13
    sll    r6, r3, r3
.Lf14:
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r8, 8(r5)
    beq    r12, r0, .Lf15
    slt    r9, r12, r12
    andi   r3, r5, 1600
.Lf15:
    ori    r9, r7, 393
    beq    r10, r15, .Lf16
    mulhsu r14, r4, r2
    sltu   r3, r10, r12
    xor    r9, r11, r2
    add    r7, r3, r10
.Lf16:
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r6, 4(r8)
    lui    r2, 0x741b0
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r0, 4(r2)
    sltu   r8, r3, r2
    lui    r10, 0xb4529
    and    r12, r15, r10
    sub    r14, r1, r0
    or     r13, r10, r0
    srl    r8, r2, r10
    sub    r12, r1, r15
    remu   r12, r15, r13
    mulhsu r8, r6, r0
    andi   r7, r15, -134
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r6, 0(r11)
    lw     r4, 0(r11)
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r7, 12(r10)
    andi   r4, r15, 778
    lui    r2, 0x34f62
    xor    r11, r13, r9
    xori   r9, r0, -1506
    beq    r1, r4, .Lf17
    mul    r2, r3, r13
    add    r11, r14, r12
.Lf17:
    li     r1, 4
.Lb18:
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r8, 0(r8)
    lw     r12, 0(r8)
    addi   r1, r1, -1
    bne    r1, r0, .Lb18
    ori    r5, r3, -44
    sltu   r9, r14, r6
    addi   r10, r4, -1298
    ori    r8, r12, -1048
    rem    r11, r1, r7
    bne    r14, r3, .Lf19
    or     r5, r13, r4
    add    r8, r8, r9
    add    r2, r14, r15
.Lf19:
    li     r1, 4
.Lb20:
    sltu   r6, r15, r5
    bne    r11, r1, .Lf21
    srli   r7, r12, 14
.Lf21:
    addi   r1, r1, -1
    bne    r1, r0, .Lb20
    ori    r12, r7, -1089
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r9, 12(r4)
    lw     r4, 12(r4)
    beq    r2, r6, .Lf22
    xori   r11, r9, -1044
    srai   r3, r3, 17
.Lf22:
    xori   r7, r13, -389
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r7, 4(r12)
    lw     r6, 4(r12)
    mulhsu r9, r8, r4
    slli   r10, r7, 12
    sltu   r2, r3, r14
    sltiu  r11, r9, -1071
    srl    r10, r12, r13
    sra    r7, r9, r11
    mulhsu r9, r8, r14
    li     r1, 6
.Lb23:
    sll    r10, r5, r4
    addi   r7, r7, 1489
    bne    r8, r13, .Lf24
    slt    r5, r13, r15
.Lf24:
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r12, 4(r3)
    lw     r9, 4(r3)
    addi   r1, r1, -1
    bne    r1, r0, .Lb23
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r2, 8(r3)
    lw     r3, 8(r3)
    mulhsu r10, r15, r15
    mulhu  r8, r7, r7
    rem    r13, r8, r3
    xori   r13, r10, 1142
    slli   r13, r2, 0
    sltiu  r10, r1, -1216
    slli   r14, r8, 1
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r13, 0(r14)
    lw     r5, 0(r14)
    srai   r2, r0, 22
    add    r9, r14, r13
    andi   r8, r14, -1797
    slti   r8, r4, 1301
    sltu   r7, r4, r0
    bne    r7, r3, .Lf25
    add    r7, r2, r4
    add    r8, r2, r13
    sltu   r12, r8, r3
.Lf25:
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r2, 12(r11)
    lw     r8, 12(r11)
    rem    r7, r1, r15
    div    r8, r3, r0
    xor    r7, r8, r1
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r10, 4(r12)
    lw     r8, 4(r12)
    bne    r11, r3, .Lf26
    sra    r10, r3, r2
    add    r9, r2, r14
    slti   r2, r6, 557
.Lf26:
    andi   r9, r10, 1651
    srli   r13, r5, 27
    beq    r3, r7, .Lf27
    add    r13, r2, r9
.Lf27:
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r8, 0(r14)
    lw     r6, 0(r14)
    slli   r2, r9, 6
    xor    r11, r9, r4
    andi   r7, r11, -58
    li     r1, 6
.Lb28:
    beq    r4, r15, .Lf29
    sra    r7, r8, r7
    mulhu  r6, r3, r2
    lui    r5, 0x5faf5
    srli   r7, r10, 27
.Lf29:
    addi   r1, r1, -1
    bne    r1, r0, .Lb28
    li     r1, 3
.Lb30:
    remu   r5, r8, r12
    bne    r14, r5, .Lf31
    ori    r7, r3, -1176
    lui    r10, 0x96774
.Lf31:
    mulh   r7, r0, r5
    xor    r7, r9, r6
    addi   r1, r1, -1
    bne    r1, r0, .Lb30
    li     r1, 3
.Lb32:
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r5, 12(r4)
    srli   r10, r14, 25
    divu   r2, r0, r4
    bne    r6, r9, .Lf33
    andi   r9, r9, 80
    div    r12, r3, r0
    xor    r3, r3, r15
    slli   r6, r8, 4
.Lf33:
    addi   r1, r1, -1
    bne    r1, r0, .Lb32
    sll    r2, r3, r7
    sra    r14, r4, r11
    beq    r15, r8, .Lf34
    lui    r5, 0xc4ed0
.Lf34:
    add    r3, r5, r7
    bne    r6, r14, .Lf35
    and    r3, r4, r11
    sub    r2, r5, r11
.Lf35:
    xor    r14, r5, r4
    andi   r5, r4, 1582
    sltu   r7, r1, r0
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r2, 12(r14)
    lw     r8, 12(r14)
    sub    r9, r9, r5
    bne    r9, r14, .Lf36
    and    r3, r2, r13
    mulhsu r8, r1, r0
.Lf36:
    xor    r8, r12, r8
    mul    r4, r1, r9
    lui    r9, 0x2b0f4
    beq    r2, r10, .Lf37
    sltu   r14, r8, r12
    or     r6, r13, r9
    or     r12, r11, r15
.Lf37:
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r2, 4(r2)
    lw     r4, 4(r2)
    slti   r3, r1, -1973
    srli   r8, r2, 22
    bne    r9, r4, .Lf38
    lui    r3, 0x9b0cc
.Lf38:
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r1, 4(r5)
    lw     r13, 4(r5)
    sltu   r9, r9, r0
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r7, 0(r4)
    lw     r2, 0(r4)
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r10, 8(r10)
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r8, 12(r5)
    lw     r13, 12(r5)
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r13, 8(r10)
    lw     r6, 8(r10)
    sra    r14, r10, r6
    slt    r12, r6, r8
    bne    r13, r8, .Lf39
    srl    r5, r10, r15
    srl    r5, r3, r2
.Lf39:
    mulhu  r4, r0, r9
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r0, 0(r10)
    lw     r5, 0(r10)
    sll    r10, r8, r14
    srl    r5, r2, r2
    divu   r9, r11, r7
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r7, 0(r8)
    lw     r5, 0(r8)
    slti   r13, r3, 1037
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r12, 4(r4)
    lw     r11, 4(r4)
    andi   r4, r7, 1002
    sra    r4, r8, r15
    li     r1, 4
.Lb40:
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r1, 8(r10)
    lw     r13, 8(r10)
    addi   r1, r1, -1
    bne    r1, r0, .Lb40
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r5, 0(r2)
    slti   r13, r15, -1534
    ori    r13, r8, 1916
    bne    r5, r13, .Lf41
    slt    r8, r13, r14
    xor    r2, r7, r8
    sltu   r14, r5, r0
.Lf41:
    slt    r4, r7, r12
    slli   r3, r8, 25
    beq    r11, r7, .Lf42
    addi   r8, r2, -726
    srli   r4, r6, 9
    mulhsu r4, r13, r2
    lui    r2, 0x6f800
.Lf42:
    li     r1, 3
.Lb43:
    bne    r12, r6, .Lf44
    lui    r9, 0xc2704
    rem    r4, r5, r7
.Lf44:
    beq    r10, r2, .Lf45
    sltu   r3, r3, r14
    slli   r10, r3, 21
    andi   r10, r10, 1233
.Lf45:
    addi   r1, r1, -1
    bne    r1, r0, .Lb43
    mulh   r3, r9, r11
    sra    r12, r3, r10
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r7, 12(r13)
    mulhsu r2, r9, r6
    srl    r13, r3, r5
    xor    r5, r10, r9
    mulhsu r8, r7, r7
    add    r12, r11, r13
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r3, 4(r14)
    lw     r13, 4(r14)
    srai   r6, r8, 14
    sra    r6, r2, r14
    slti   r5, r9, -1696
    beq    r3, r12, .Lf46
    remu   r2, r9, r9
    srai   r12, r13, 27
.Lf46:
    add    r13, r0, r4
    and    r11, r12, r7
    li     r1, 2
.Lb47:
    lui    r3, 0xf3d98
    beq    r4, r6, .Lf48
    srai   r10, r11, 23
    sra    r5, r15, r4
    srl    r4, r8, r2
    sub    r10, r0, r15
.Lf48:
    addi   r1, r1, -1
    bne    r1, r0, .Lb47
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r9, 0(r9)
    lw     r7, 0(r9)
    bne    r0, r4, .Lf49
    slti   r3, r0, -258
    ori    r12, r2, -1302
    sll    r13, r3, r0
.Lf49:
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r6, 0(r4)
    and    r12, r10, r11
    bne    r9, r7, .Lf50
    sltu   r6, r15, r12
    slt    r5, r14, r11
.Lf50:
    beq    r3, r3, .Lf51
    sltu   r6, r5, r1
.Lf51:
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r13, 0(r11)
    lw     r4, 0(r11)
    or     r14, r4, r8
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r2, 4(r12)
    or     r14, r1, r3
    xori   r4, r2, 1168
    bne    r10, r13, .Lf52
    srl    r6, r3, r12
.Lf52:
    xor    r5, r12, r4
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r10, 4(r8)
    lw     r10, 4(r8)
    sub    r14, r10, r12
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r3, 4(r6)
    lw     r10, 4(r6)
    sll    r13, r6, r0
    bne    r8, r14, .Lf53
    and    r7, r2, r6
.Lf53:
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r13, 4(r6)
    srai   r11, r6, 11
    bne    r12, r2, .Lf54
    ori    r9, r15, -1626
    xori   r11, r5, 521
    sub    r14, r11, r9
.Lf54:
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r11, 0(r13)
    lw     r2, 0(r13)
    div    r10, r9, r9
    xori   r13, r9, -1527
    sub    r10, r1, r9
    mulhu  r8, r4, r9
    sltu   r5, r10, r5
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r6, 4(r10)
    lw     r9, 4(r10)
    lui    r11, 0x742af
    li     r1, 3
.Lb55:
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r10, 8(r12)
    lw     r3, 8(r12)
    addi   r1, r1, -1
    bne    r1, r0, .Lb55
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r6, 4(r6)
    lw     r7, 4(r6)
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r3, 0(r8)
    lw     r11, 0(r8)
    li     r1, 3
.Lb56:
    divu   r12, r10, r9
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r8, 8(r2)
    lw     r2, 8(r2)
    addi   r1, r1, -1
    bne    r1, r0, .Lb56
    bne    r9, r6, .Lf57
    sub    r11, r3, r10
    xor    r8, r3, r14
.Lf57:
    bne    r3, r14, .Lf58
    or     r5, r3, r0
.Lf58:
    sra    r4, r1, r4
    lui    r7, 0xf6c9b
    li     r1, 4
.Lb59:
    ori    r6, r1, 1630
    xor    r12, r4, r1
    addi   r1, r1, -1
    bne    r1, r0, .Lb59
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r6, 4(r5)
    lw     r8, 4(r5)
    srai   r9, r6, 5
    add    r4, r3, r12
    srai   r4, r0, 20
    beq    r15, r10, .Lf60
    or     r14, r6, r7
.Lf60:
    xori   r9, r14, 587
    mulhsu r11, r11, r13
    sltiu  r5, r9, 1631
    andi   r3, r7, -1297
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r2, 8(r5)
    lw     r7, 8(r5)
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r15, 8(r2)
    lui    r10, 0x7dbf2
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r13, 12(r7)
    lw     r8, 12(r7)
    slli   r8, r9, 22
    bne    r10, r7, .Lf61
    xori   r6, r7, -1092
.Lf61:
    beq    r14, r1, .Lf62
    srli   r6, r11, 21
    sll    r5, r0, r7
.Lf62:
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r7, 8(r2)
    lw     r11, 8(r2)
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r2, 12(r3)
    lw     r7, 12(r3)
    li     r1, 5
.Lb63:
    or     r14, r9, r6
    beq    r5, r14, .Lf64
    add    r9, r10, r4
    add    r8, r13, r13
.Lf64:
    addi   r1, r1, -1
    bne    r1, r0, .Lb63
    lui    r10, 0xe682d
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r4, 0(r5)
    lw     r7, 0(r5)
    rem    r4, r15, r8
    sll    r5, r13, r12
    lui    r6, 0xdbdca
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r14, 8(r8)
    lw     r5, 8(r8)
    srl    r10, r2, r13
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r12, 12(r5)
    lw     r14, 12(r5)
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r8, 8(r12)
    lui    r8, 0x7eb3d
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r6, 0(r10)
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r3, 12(r9)
    sub    r3, r15, r10
    sltiu  r6, r9, 1786
    sub    r8, r1, r11
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r9, 8(r12)
    lw     r10, 8(r12)
    addi   r3, r0, -954
    xor    r7, r10, r13
    srai   r10, r7, 14
    srli   r5, r12, 9
    bne    r5, r10, .Lf65
    slti   r13, r10, 285
    srl    r14, r9, r2
    srl    r10, r1, r0
    andi   r7, r5, 1945
.Lf65:
    sub    r4, r4, r3
    and    r5, r15, r5
    beq    r10, r8, .Lf66
    add    r13, r3, r9
    sltiu  r2, r15, -1698
    sra    r3, r13, r9
    div    r6, r15, r3
.Lf66:
    beq    r9, r12, .Lf67
    slt    r2, r3, r6
    divu   r14, r9, r15
    or     r11, r0, r1
    srli   r3, r5, 30
.Lf67:
    xori   r11, r3, 1926
    li     r1, 5
.Lb68:
    mulh   r9, r12, r11
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r2, 0(r2)
    lw     r11, 0(r2)
    addi   r1, r1, -1
    bne    r1, r0, .Lb68
    remu   r13, r9, r9
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r2, 4(r7)
    lw     r5, 4(r7)
    xori   r14, r13, 46
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r10, 4(r7)
    slt    r9, r1, r8
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r1, 12(r3)
    addi   r2, r4, 1334
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r7, 12(r14)
    lw     r3, 12(r14)
    beq    r5, r5, .Lf69
    mulhsu r2, r10, r14
    xori   r9, r9, -1974
    ori    r14, r0, 1516
.Lf69:
    lui    r8, 0xb8da7
    beq    r15, r0, .Lf70
    slti   r13, r15, -320
.Lf70:
    bne    r9, r3, .Lf71
    sltu   r14, r4, r8
.Lf71:
    sltu   r13, r15, r13
    add    r12, r2, r2
    slli   r8, r13, 6
    mulhsu r2, r9, r3
    and    r2, r13, r7
    lui    r11, 0xc1e75
    slt    r5, r14, r15
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r14, 0(r2)
    slti   r14, r0, -1672
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r12, 12(r8)
    slt    r11, r0, r1
    beq    r7, r7, .Lf72
    ori    r14, r15, 1508
    and    r2, r0, r8
    addi   r3, r14, -1972
.Lf72:
    sltu   r14, r11, r1
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r8, 0(r10)
    lw     r5, 0(r10)
    slt    r5, r13, r13
    li     r1, 5
.Lb73:
    addi   r5, r7, -1536
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r14, 8(r6)
    lw     r6, 8(r6)
    beq    r0, r0, .Lf74
    sub    r6, r2, r11
.Lf74:
    addi   r1, r1, -1
    bne    r1, r0, .Lb73
    sra    r6, r1, r2
    divu   r8, r12, r14
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r12, 8(r7)
    lw     r2, 8(r7)
    sltu   r6, r6, r11
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r9, 8(r5)
    sra    r8, r15, r2
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r13, 4(r11)
    or     r10, r8, r15
    srli   r8, r11, 12
    remu   r8, r2, r9
    bne    r7, r1, .Lf75
    srai   r9, r5, 7
    xor    r12, r11, r2
.Lf75:
    li     r1, 3
.Lb76:
    rem    r4, r0, r7
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r4, 12(r10)
    lw     r6, 12(r10)
    or     r12, r7, r6
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r8, 12(r4)
    addi   r1, r1, -1
    bne    r1, r0, .Lb76
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r10, 0(r10)
    beq    r9, r14, .Lf77
    ori    r12, r10, -1213
    srl    r11, r11, r2
.Lf77:
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r10, 8(r13)
    lw     r3, 8(r13)
    ori    r9, r1, -666
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r13, 12(r11)
    lw     r5, 12(r11)
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r5, 0(r3)
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r4, 4(r9)
    lw     r9, 4(r9)
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r9, 8(r13)
    lw     r8, 8(r13)
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r12, 4(r8)
    mulhu  r7, r14, r6
    beq    r8, r4, .Lf78
    slli   r11, r11, 18
    slti   r10, r14, -577
.Lf78:
    xori   r10, r11, -916
    slli   r10, r9, 18
    bne    r12, r5, .Lf79
    sra    r9, r12, r4
    lui    r13, 0x84b6b
    lui    r5, 0x2a7f8
    add    r6, r1, r15
.Lf79:
    li     r1, 4
.Lb80:
    add    r11, r6, r11
    sra    r9, r15, r0
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r2, 4(r5)
    lw     r12, 4(r5)
    addi   r1, r1, -1
    bne    r1, r0, .Lb80
    xor    r5, r2, r14
    sltiu  r2, r5, -1723
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r13, 8(r4)
    lw     r7, 8(r4)
    bne    r0, r15, .Lf81
    sub    r2, r8, r7
.Lf81:
    and    r10, r10, r0
    mulhsu r7, r9, r13
    and    r12, r9, r7
    li     r1, 4
.Lb82:
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r15, 8(r11)
    lw     r4, 8(r11)
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r15, 4(r13)
    lw     r3, 4(r13)
    addi   r1, r1, -1
    bne    r1, r0, .Lb82
    or     r10, r4, r10
    slli   r5, r13, 10
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r12, 4(r10)
    lw     r13, 4(r10)
    sub    r6, r5, r0
    ori    r6, r4, 1090
    addi   r6, r0, 1490
    sub    r4, r0, r11
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r10, 4(r9)
    lw     r14, 4(r9)
    slti   r10, r10, 896
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r9, 0(r6)
    sub    r2, r5, r5
    xor    r7, r10, r0
    bne    r11, r11, .Lf83
    xori   r9, r15, 153
.Lf83:
    beq    r6, r9, .Lf84
    mulhu  r12, r8, r1
.Lf84:
    or     r5, r4, r4
    beq    r6, r5, .Lf85
    add    r5, r8, r2
    sltu   r12, r5, r15
.Lf85:
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r1, 12(r8)
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r4, 8(r5)
    lw     r14, 8(r5)
    li     r1, 2
.Lb86:
    bne    r5, r8, .Lf87
    srli   r9, r6, 6
.Lf87:
    slt    r5, r7, r1
    lui    r5, 0x3eae4
    addi   r1, r1, -1
    bne    r1, r0, .Lb86
    srai   r12, r5, 24
    beq    r7, r13, .Lf88
    remu   r13, r8, r3
    sll    r11, r5, r7
.Lf88:
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r8, 4(r6)
    lw     r8, 4(r6)
    mulhu  r6, r12, r7
    lui    r14, 0xda2d7
    srli   r9, r1, 4
    sltu   r12, r4, r6
    andi   r5, r13, 1961
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r7, 4(r14)
    lw     r12, 4(r14)
    li     r1, 4
.Lb89:
    xori   r10, r2, 227
    bne    r12, r15, .Lf90
    remu   r13, r5, r13
    sltu   r6, r14, r2
    srl    r5, r2, r6
    sll    r6, r5, r8
.Lf90:
    addi   r1, r1, -1
    bne    r1, r0, .Lb89
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r3, 12(r13)
    lw     r13, 12(r13)
    add    r7, r4, r4
    div    r6, r5, r1
    sltiu  r5, r7, -596
    slt    r2, r15, r0
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r3, 12(r7)
    lw     r4, 12(r7)
    sltiu  r9, r2, -1449
    srai   r5, r4, 30
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r12, 12(r9)
    lw     r4, 12(r9)
    or     r13, r15, r0
    mulhsu r14, r12, r9
    sltiu  r6, r7, 1200
    xori   r2, r5, 1857
    andi   r6, r1, 1964
    bne    r1, r5, .Lf91
    andi   r9, r15, -1417
    slti   r8, r13, -1540
    srl    r8, r5, r6
.Lf91:
    div    r2, r13, r3
    div    r7, r2, r12
    slt    r10, r3, r14
    srai   r9, r10, 26
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r11, 0(r8)
    lw     r8, 0(r8)
    andi   r8, r9, -822
    bne    r9, r10, .Lf92
    mul    r10, r6, r8
    mul    r4, r2, r15
.Lf92:
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r12, 0(r10)
    lw     r3, 0(r10)
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r8, 8(r7)
    lw     r14, 8(r7)
    srai   r4, r6, 30
    andi   r2, r9, -1490
    mul    r2, r10, r8
    lui    r11, 0x836d0
    addi   r14, r9, -1645
    sll    r9, r3, r4
    add    r7, r15, r15
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r12, 12(r13)
    lw     r6, 12(r13)
    li     r1, 2
.Lb93:
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r12, 12(r6)
    lw     r4, 12(r6)
    addi   r1, r1, -1
    bne    r1, r0, .Lb93
    lui    r12, 0x18c21
    srai   r4, r7, 30
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r14, 4(r5)
    bne    r4, r3, .Lf94
    sll    r9, r15, r2
    add    r10, r2, r6
.Lf94:
    sll    r9, r1, r2
    mulhsu r3, r3, r8
    beq    r15, r7, .Lf95
    rem    r13, r2, r3
    add    r8, r14, r10
    add    r13, r1, r15
    mulhu  r3, r1, r2
.Lf95:
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r14, 12(r8)
    lw     r8, 12(r8)
    beq    r10, r15, .Lf96
    slti   r9, r15, -1082
.Lf96:
    li     r1, 5
.Lb97:
    xori   r14, r4, 1068
    divu   r6, r9, r6
    sra    r6, r11, r10
    and    r2, r3, r14
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r11, 4(r4)
    lw     r4, 4(r4)
    addi   r1, r1, -1
    bne    r1, r0, .Lb97
    li     r1, 3
.Lb98:
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r3, 4(r13)
    lw     r9, 4(r13)
    sra    r8, r5, r12
    beq    r10, r10, .Lf99
    addi   r14, r9, 200
.Lf99:
    addi   r1, r1, -1
    bne    r1, r0, .Lb98
    sra    r13, r7, r14
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r0, 0(r2)
    lw     r4, 0(r2)
    sub    r2, r10, r2
    srli   r6, r0, 19
    mulhu  r13, r4, r0
    or     r5, r5, r11
    srai   r8, r14, 10
    and    r4, r5, r5
    slt    r6, r2, r12
    mul    r5, r4, r7
    beq    r10, r10, .Lf100
    sltu   r8, r6, r14
    xori   r14, r4, -1545
    slli   r4, r4, 26
    slti   r10, r3, -1962
.Lf100:
    li     r1, 3
.Lb101:
    or     r5, r2, r1
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r8, 8(r3)
    lw     r10, 8(r3)
    addi   r1, r1, -1
    bne    r1, r0, .Lb101
    sra    r6, r14, r14
    rem    r11, r2, r8
    mul    r13, r11, r10
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r5, 4(r7)
    li     r1, 6
.Lb102:
    slt    r9, r3, r12
    sll    r13, r9, r11
    beq    r3, r15, .Lf103
    add    r11, r2, r10
.Lf103:
    srl    r6, r5, r15
    addi   r1, r1, -1
    bne    r1, r0, .Lb102
    add    r11, r6, r0
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r5, 4(r9)
    srli   r8, r9, 1
    mulh   r6, r4, r2
    mulhsu r8, r15, r10
    sltu   r10, r15, r4
    slt    r13, r9, r9
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r7, 12(r9)
    lw     r13, 12(r9)
    srai   r11, r0, 12
    sltiu  r12, r15, -634
    mulhsu r3, r2, r0
    mulhu  r7, r12, r5
    or     r2, r9, r14
    li     r1, 3
.Lb104:
    sll    r11, r12, r4
    sra    r2, r10, r14
    and    r5, r5, r14
    mulhu  r7, r15, r1
    bne    r12, r9, .Lf105
    or     r2, r11, r10
    sra    r4, r14, r8
    div    r2, r7, r14
.Lf105:
    addi   r1, r1, -1
    bne    r1, r0, .Lb104
    li     r1, 3
.Lb106:
    divu   r8, r12, r10
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r13, 4(r3)
    lw     r4, 4(r3)
    srl    r8, r9, r7
    beq    r8, r14, .Lf107
    andi   r4, r3, 1502
.Lf107:
    addi   r1, r1, -1
    bne    r1, r0, .Lb106
    beq    r8, r11, .Lf108
    lui    r4, 0x2a78d
    slti   r3, r14, -2013
.Lf108:
    li     r1, 2
.Lb109:
    divu   r10, r9, r2
    sra    r7, r11, r4
    addi   r9, r8, 359
    andi   r13, r8, 88
    and    r10, r13, r7
    addi   r1, r1, -1
    bne    r1, r0, .Lb109
    sll    r5, r13, r10
    rem    r11, r1, r8
    or     r14, r3, r0
    bne    r14, r13, .Lf110
    rem    r14, r0, r13
.Lf110:
    slli   r4, r13, 1
    li     r1, 4
.Lb111:
    or     r14, r8, r9
    beq    r9, r2, .Lf112
    mulh   r12, r12, r7
    slt    r2, r0, r11
    lui    r13, 0xb73b8
.Lf112:
    addi   r1, r1, -1
    bne    r1, r0, .Lb111
    li     r1, 5
.Lb113:
    srli   r3, r13, 10
    xor    r8, r2, r6
    bne    r11, r5, .Lf114
    srl    r11, r2, r3
    srli   r12, r10, 0
    div    r5, r14, r11
    xor    r10, r7, r8
.Lf114:
    addi   r1, r1, -1
    bne    r1, r0, .Lb113
    li     r1, 4
.Lb115:
    xor    r7, r7, r13
    addi   r12, r6, -1218
    srl    r4, r6, r13
    beq    r15, r3, .Lf116
    remu   r14, r6, r12
    andi   r8, r5, -1011
    lui    r10, 0x1cf28
    slli   r12, r8, 17
.Lf116:
    addi   r1, r1, -1
    bne    r1, r0, .Lb115
    mulh   r10, r5, r0
    add    r12, r10, r5
    andi   r6, r15, -1128
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r7, 8(r10)
    lw     r3, 8(r10)
    sll    r8, r14, r14
    addi   r5, r5, 899
    or     r7, r7, r7
    sra    r9, r10, r4
    lui    r9, 0xd5b8c
    xori   r12, r0, 518
    or     r13, r15, r0
    ori    r2, r4, -576
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r4, 4(r13)
    lw     r11, 4(r13)
    or     r10, r5, r6
    sll    r9, r9, r4
    srai   r8, r15, 25
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r13, 0(r3)
    bne    r3, r13, .Lf117
    and    r2, r0, r1
.Lf117:
    bne    r12, r13, .Lf118
    lui    r6, 0xe508b
    slli   r2, r8, 6
    lui    r12, 0x37994
.Lf118:
    li     r1, 4
.Lb119:
    beq    r1, r9, .Lf120
    slti   r8, r1, -1891
.Lf120:
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r15, 12(r13)
    addi   r1, r1, -1
    bne    r1, r0, .Lb119
    li     r1, 6
.Lb121:
    lui    r12, 0x67cc2
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r14, 0(r12)
    xor    r6, r7, r11
    and    r5, r14, r7
    addi   r1, r1, -1
    bne    r1, r0, .Lb121
    sll    r12, r1, r12
    mulhsu r4, r8, r4
    lui    r5, 0x06975
    bne    r10, r6, .Lf122
    or     r12, r6, r5
.Lf122:
    sub    r11, r13, r1
    sltiu  r12, r8, 1195
    slli   r14, r15, 8
    sltu   r3, r2, r1
    beq    r2, r10, .Lf123
    sra    r11, r12, r3
    mulhsu r3, r4, r10
.Lf123:
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r9, 12(r4)
    lw     r4, 12(r4)
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r15, 0(r13)
    lw     r5, 0(r13)
    srli   r5, r7, 31
    lui    r8, 0x25101
    sll    r11, r0, r15
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r7, 0(r9)
    lw     r9, 0(r9)
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r1, 12(r4)
    ori    r7, r12, -82
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r11, 12(r14)
    lw     r14, 12(r14)
    li     r1, 5
.Lb124:
    ori    r5, r9, -1848
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r15, 0(r10)
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r4, 0(r14)
    lui    r3, 0xbb776
    addi   r1, r1, -1
    bne    r1, r0, .Lb124
    sltu   r10, r3, r3
    srli   r5, r10, 22
    sll    r3, r12, r10
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r7, 8(r4)
    li     r1, 2
.Lb125:
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r8, 4(r12)
    lw     r2, 4(r12)
    addi   r1, r1, -1
    bne    r1, r0, .Lb125
    and    r4, r5, r11
    mulhsu r3, r1, r14
    add    r9, r4, r5
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r12, 4(r12)
    lw     r7, 4(r12)
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r9, 8(r6)
    lw     r12, 8(r6)
    and    r11, r3, r9
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r7, 8(r12)
    lw     r10, 8(r12)
    lui    r6, 0xf44c1
    remu   r14, r4, r12
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r11, 8(r11)
    sltu   r11, r4, r2
    slt    r12, r6, r3
    div    r5, r11, r9
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r14, 4(r13)
    mulh   r4, r9, r11
    li     r1, 5
.Lb126:
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r8, 0(r9)
    lw     r7, 0(r9)
    bne    r12, r4, .Lf127
    srai   r3, r12, 18
    sll    r9, r7, r6
    divu   r8, r1, r13
    sltu   r7, r10, r8
.Lf127:
    addi   r1, r1, -1
    bne    r1, r0, .Lb126
    slt    r12, r15, r12
    ori    r9, r6, 1988
    addi   r4, r1, -482
    slt    r7, r12, r10
    sltiu  r13, r5, 1713
    sltiu  r6, r9, -1980
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r1, 4(r11)
    lui    r6, 0xe8848
    and    r11, r15, r13
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r8, 12(r4)
    lw     r11, 12(r4)
    sra    r2, r1, r9
    beq    r8, r13, .Lf128
    slli   r12, r3, 17
    sltu   r12, r1, r1
.Lf128:
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r13, 8(r11)
    lw     r13, 8(r11)
    li     r1, 4
.Lb129:
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r13, 8(r10)
    srai   r6, r6, 24
    mul    r3, r3, r2
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r10, 12(r14)
    lw     r5, 12(r14)
    addi   r1, r1, -1
    bne    r1, r0, .Lb129
    slti   r3, r11, 1784
    ori    r11, r2, -1445
    sltiu  r8, r15, -1601
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r5, 0(r2)
    lw     r11, 0(r2)
    add    r11, r10, r12
    beq    r14, r6, .Lf130
    srl    r7, r7, r0
.Lf130:
    slti   r8, r12, 808
    srl    r11, r13, r5
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r2, 0(r11)
    bne    r10, r13, .Lf131
    div    r11, r10, r8
    andi   r14, r7, 1000
.Lf131:
    lui    r7, 0x9f566
    beq    r4, r7, .Lf132
    slti   r12, r15, -1291
    slt    r12, r12, r7
.Lf132:
    ori    r13, r13, -111
    beq    r13, r5, .Lf133
    or     r13, r10, r3
    div    r12, r8, r15
.Lf133:
    slli   r14, r13, 12
    sra    r10, r8, r7
    srai   r4, r3, 3
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r0, 4(r3)
    lw     r4, 4(r3)
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r10, 12(r3)
    lui    r9, 0x22d56
    slti   r9, r14, -1111
    rem    r7, r1, r2
    mul    r2, r11, r7
    bne    r14, r6, .Lf134
    add    r9, r13, r4
    andi   r7, r6, -1668
    sra    r2, r8, r12
.Lf134:
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r4, 12(r9)
    srai   r8, r14, 1
    beq    r5, r15, .Lf135
    mulhu  r9, r9, r9
    andi   r9, r4, 1398
.Lf135:
    beq    r4, r15, .Lf136
    slli   r14, r4, 15
.Lf136:
    li     r1, 4
.Lb137:
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r8, 8(r7)
    addi   r1, r1, -1
    bne    r1, r0, .Lb137
    li     r1, 2
.Lb138:
    mulh   r12, r6, r10
    bne    r0, r11, .Lf139
    ori    r6, r12, 335
    div    r7, r7, r14
    ori    r8, r4, 560
.Lf139:
    addi   r1, r1, -1
    bne    r1, r0, .Lb138
    li     r1, 4
.Lb140:
    mulhsu r11, r12, r3
    addi   r7, r12, 31
    lui    r13, 0x58053
    addi   r1, r1, -1
    bne    r1, r0, .Lb140
    sltiu  r6, r6, 1222
    sltu   r12, r8, r8
    sltiu  r11, r0, -378
    bne    r11, r11, .Lf141
    lui    r11, 0x8544f
    sltiu  r5, r8, 1093
    slt    r9, r1, r5
    sub    r10, r5, r1
.Lf141:
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r8, 8(r7)
    lw     r5, 8(r7)
    bne    r13, r13, .Lf142
    srli   r9, r15, 3
    sub    r5, r7, r3
.Lf142:
    slli   r10, r9, 10
    li     r1, 6
.Lb143:
    srl    r14, r11, r12
    bne    r14, r14, .Lf144
    sub    r14, r13, r0
    sll    r12, r12, r12
    lui    r8, 0x0ff59
.Lf144:
    addi   r1, r1, -1
    bne    r1, r0, .Lb143
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r0, 0(r10)
    bne    r6, r6, .Lf145
    and    r12, r2, r4
    and    r3, r5, r12
    or     r6, r12, r12
.Lf145:
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r8, 8(r6)
    lw     r10, 8(r6)
    srl    r14, r11, r2
    xori   r3, r14, -1458
    andi   r8, r13, -1510
    and    r14, r2, r8
    sll    r6, r10, r5
    beq    r10, r6, .Lf146
    mulhu  r14, r6, r15
    slli   r11, r11, 29
.Lf146:
    addi   r5, r5, -696
    li     r1, 3
.Lb147:
    beq    r11, r8, .Lf148
    addi   r4, r9, -909
    srl    r9, r7, r3
.Lf148:
    addi   r1, r1, -1
    bne    r1, r0, .Lb147
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r15, 0(r3)
    lw     r13, 0(r3)
    sltu   r6, r8, r8
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r9, 4(r2)
    lw     r5, 4(r2)
    addi   r9, r7, -1595
    sra    r9, r1, r13
    slti   r13, r0, -632
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r1, 0(r4)
    lw     r12, 0(r4)
    mulhsu r11, r0, r1
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r2, 8(r10)
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r4, 8(r10)
    lw     r2, 8(r10)
    xor    r10, r6, r2
    lui    r8, 0x2b72f
    li     r1, 3
.Lb149:
    srl    r3, r4, r8
    divu   r13, r4, r12
    sltiu  r7, r3, 93
    sra    r6, r5, r10
    addi   r1, r1, -1
    bne    r1, r0, .Lb149
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r4, 0(r13)
    srli   r11, r12, 6
    sra    r7, r1, r5
    div    r12, r12, r6
    and    r2, r11, r0
    lui    r12, 0x7818d
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r12, 12(r6)
    lw     r3, 12(r6)
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r12, 0(r8)
    bne    r0, r1, .Lf150
    and    r13, r4, r2
    srli   r13, r9, 12
    lui    r12, 0x5fe65
.Lf150:
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r10, 4(r9)
    lw     r2, 4(r9)
    srai   r13, r1, 23
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r15, 4(r5)
    lw     r6, 4(r5)
    sltu   r9, r0, r11
    lui    r13, 0x54800
    and    r11, r12, r1
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r10, 4(r8)
    lw     r14, 4(r8)
    lui    r11, 0x8cb47
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r8, 4(r3)
    li     r1, 4
.Lb151:
    or     r6, r2, r1
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r7, 12(r5)
    lw     r6, 12(r5)
    addi   r1, r1, -1
    bne    r1, r0, .Lb151
    sub    r6, r0, r2
    slt    r7, r0, r6
    add    r5, r12, r7
    bne    r5, r5, .Lf152
    srli   r12, r5, 24
    add    r5, r2, r13
    sub    r14, r13, r10
    slli   r5, r11, 20
.Lf152:
    mulhu  r9, r11, r10
    divu   r5, r2, r8
    slt    r7, r8, r4
    xor    r4, r4, r2
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r2, 0(r10)
    lw     r3, 0(r10)
    mulh   r4, r6, r14
    beq    r6, r0, .Lf153
    remu   r3, r4, r14
    srl    r12, r15, r5
.Lf153:
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r12, 4(r11)
    lw     r7, 4(r11)
    slt    r13, r15, r3
    sra    r6, r14, r0
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r15, 0(r13)
    lw     r7, 0(r13)
    sra    r9, r5, r6
    srl    r12, r7, r0
    or     r11, r2, r9
    beq    r11, r14, .Lf154
    xor    r9, r4, r5
    div    r12, r4, r15
    mulhu  r7, r13, r3
    mul    r3, r6, r1
.Lf154:
    mulhsu r2, r10, r4
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r1, 8(r6)
    lw     r6, 8(r6)
    or     r7, r4, r14
    mul    r4, r0, r5
    bne    r14, r2, .Lf155
    andi   r7, r9, -593
    or     r9, r12, r10
.Lf155:
    beq    r8, r9, .Lf156
    sltiu  r10, r15, 1236
    xor    r11, r13, r14
    sltu   r9, r13, r11
.Lf156:
    slti   r11, r14, -1926
    bne    r7, r0, .Lf157
    rem    r8, r15, r9
    and    r4, r6, r11
    div    r12, r5, r15
.Lf157:
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r8, 0(r11)
    sra    r6, r6, r8
    slli   r6, r10, 23
    addi   r13, r9, 1434
    mulhu  r13, r5, r0
    xor    r8, r14, r7
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r7, 8(r12)
    lw     r8, 8(r12)
    sll    r5, r10, r2
    mulhsu r9, r11, r4
    srai   r14, r6, 1
    xori   r14, r9, -567
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r0, 8(r8)
    lw     r7, 8(r8)
    mulhu  r13, r8, r12
    or     r10, r11, r4
    li     r1, 5
.Lb158:
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r2, 8(r12)
    lw     r9, 8(r12)
    ori    r8, r0, 1169
    and    r2, r15, r14
    srli   r7, r15, 20
    addi   r1, r1, -1
    bne    r1, r0, .Lb158
    li     r1, 5
.Lb159:
    add    r3, r2, r6
    rem    r3, r10, r11
    addi   r1, r1, -1
    bne    r1, r0, .Lb159
    li     r1, 4
.Lb160:
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r15, 0(r13)
    lw     r10, 0(r13)
    addi   r1, r1, -1
    bne    r1, r0, .Lb160
    srl    r4, r8, r2
    andi   r7, r7, 0x3fc   # clamp to safe data window
    sw     r12, 4(r7)
    lw     r12, 4(r7)
    xor    r4, r0, r10
    beq    r13, r5, .Lf161
    sltiu  r13, r6, -92
    addi   r11, r13, -1896
    mulhsu r4, r5, r3
    ori    r6, r11, -974
.Lf161:

    # ---- epilogue: halt (MMIO store for the model, self-branch for the RTL) ----
    li     r15, 0x1FFC
    sw     r0, 0(r15)
_spin:
    beq    r0, r0, _spin
