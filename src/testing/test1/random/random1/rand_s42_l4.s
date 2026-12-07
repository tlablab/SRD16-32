# Random SRD-16 test  --  seed=42 level=4 instrs~600
# Regenerate exactly with: python tests/gen_random.py --seed 42 --level 4 --instrs 600
# golden model: halt=mmio, 977 steps
#@ halt=mmio
#@ r0=0x00000000 r1=0x00000000 r2=0x00000000 r3=0x00000000
#@ r4=0x00000000 r5=0x00000000 r6=0x0000037c r7=0x00000000
#@ r8=0x103f84d5 r9=0x00000000 r10=0x00000000 r11=0x00000000
#@ r12=0x00000000 r13=0x103f837f r14=0x00000000 r15=0x00001ffc
#@ m[0x0]=0x00000000 m[0x4]=0x00000000 m[0x8]=0x00000000 m[0xc]=0x00000000
#@ m[0x90]=0x00000000 m[0x174]=0x72747d6d m[0x25c]=0xd9089220 m[0x280]=0xfffffbf4
#@ m[0x344]=0x00000000 m[0x360]=0x00000e40 m[0x384]=0x103f84d5 m[0x388]=0x00000000
#@ m[0x390]=0x0dce8000 m[0x394]=0x00000358 m[0x3a4]=0x00000e40 m[0x3a8]=0x3eb13b94
#@ m[0x3fc]=0x00000001 m[0x400]=0xa3b1799d m[0x408]=0x00000000 m[0x1ffc]=0x00000000

    # ---- prologue: seed working registers ----
    li     r2, 0xa3b1799d
    li     r3, 0x1c80317f
    li     r4, 0x06671ad1
    li     r5, 0xbdd640fb
    li     r6, 0x46685257
    li     r7, 0x3eb13b90
    li     r8, 0x392456de
    li     r9, 0x23b8c1e9
    li     r10, 0xbc8960a9
    li     r11, 0x1a3d1fa7
    li     r12, 0xad3c2d6d
    li     r13, 0xbd9c66b3
    li     r14, 0xe465e150

    # ---- random body ----
    or     r5, r0, r6
    andi   r8, r8, 1631
    and    r14, r13, r10
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r3, 8(r5)
    lw     r3, 8(r5)
    add    r6, r14, r3
    bne    r11, r6, .Lf1
    xor    r5, r2, r7
.Lf1:
    sll    r9, r5, r11
    sltiu  r13, r5, -1464
    srl    r9, r8, r7
    slli   r14, r7, 2
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r6, 8(r5)
    lw     r8, 8(r5)
    ori    r4, r7, -905
    rem    r13, r12, r11
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r2, 12(r4)
    slti   r8, r12, -1528
    lui    r10, 0x80b95
    srai   r2, r3, 17
    srl    r6, r5, r14
    li     r1, 4
.Lb2:
    div    r3, r6, r4
    slt    r14, r0, r10
    xor    r7, r7, r1
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r2, 0(r11)
    lui    r10, 0x4063a
    addi   r1, r1, -1
    bne    r1, r0, .Lb2
    li     r1, 5
.Lb3:
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r6, 12(r10)
    ori    r13, r11, 1220
    mulhu  r3, r7, r2
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r7, 4(r11)
    lw     r13, 4(r11)
    addi   r1, r1, -1
    bne    r1, r0, .Lb3
    beq    r10, r2, .Lf4
    or     r9, r4, r15
    srl    r9, r6, r3
.Lf4:
    bne    r11, r13, .Lf5
    mul    r13, r3, r1
    sub    r7, r7, r6
    and    r9, r13, r5
    sub    r5, r14, r3
.Lf5:
    li     r1, 6
.Lb6:
    lui    r5, 0x5526b
    mul    r8, r5, r12
    addi   r1, r1, -1
    bne    r1, r0, .Lb6
    li     r1, 5
.Lb7:
    xori   r6, r4, 1938
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r1, 0(r5)
    bne    r5, r1, .Lf8
    srai   r3, r2, 15
.Lf8:
    addi   r1, r1, -1
    bne    r1, r0, .Lb7
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r2, 0(r11)
    lw     r11, 0(r11)
    or     r6, r10, r7
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r14, 8(r4)
    lw     r14, 8(r4)
    lui    r3, 0x25826
    divu   r4, r2, r7
    xor    r10, r0, r9
    sub    r3, r4, r8
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r6, 8(r5)
    lw     r6, 8(r5)
    srai   r3, r13, 17
    bne    r4, r8, .Lf9
    sltiu  r10, r0, 1455
    and    r13, r1, r11
.Lf9:
    add    r4, r9, r11
    sub    r5, r11, r13
    andi   r5, r13, -598
    bne    r13, r7, .Lf10
    sub    r13, r12, r1
    slli   r5, r14, 22
    or     r14, r7, r0
.Lf10:
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r11, 8(r3)
    lw     r8, 8(r3)
    slli   r7, r3, 16
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r3, 0(r6)
    lw     r7, 0(r6)
    lui    r3, 0xc5385
    srl    r2, r0, r6
    sll    r12, r10, r3
    srl    r6, r10, r12
    rem    r5, r12, r5
    srli   r6, r6, 27
    xori   r7, r14, 1571
    mulhsu r14, r2, r9
    addi   r7, r9, -124
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r0, 4(r5)
    lw     r9, 4(r5)
    slli   r11, r12, 31
    add    r13, r3, r13
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r1, 12(r14)
    lw     r3, 12(r14)
    lui    r11, 0xa274e
    srai   r11, r13, 28
    xori   r9, r7, 75
    slt    r14, r15, r7
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r7, 8(r3)
    lw     r7, 8(r3)
    beq    r12, r4, .Lf11
    sll    r8, r14, r13
    srl    r8, r0, r12
.Lf11:
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r7, 12(r8)
    lw     r6, 12(r8)
    srl    r7, r5, r14
    lui    r10, 0x0dce8
    srl    r12, r4, r14
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r10, 12(r6)
    lw     r7, 12(r6)
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r13, 8(r8)
    lw     r3, 8(r8)
    lui    r7, 0x72cd3
    addi   r12, r7, -1794
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r7, 4(r2)
    lw     r12, 4(r2)
    beq    r14, r8, .Lf12
    sub    r11, r5, r9
    xor    r2, r12, r12
    lui    r5, 0x26e90
.Lf12:
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r3, 8(r13)
    srl    r10, r11, r2
    sra    r8, r3, r13
    sltiu  r9, r13, -795
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r15, 8(r10)
    lw     r13, 8(r10)
    srli   r3, r14, 15
    rem    r12, r10, r0
    or     r9, r11, r8
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r0, 8(r11)
    lw     r5, 8(r11)
    li     r1, 5
.Lb13:
    sra    r9, r14, r0
    beq    r12, r7, .Lf14
    xori   r7, r13, 768
    lui    r10, 0xa95d7
    xor    r9, r9, r8
.Lf14:
    addi   r1, r1, -1
    bne    r1, r0, .Lb13
    li     r1, 3
.Lb15:
    beq    r6, r6, .Lf16
    slt    r11, r9, r3
    slli   r6, r11, 11
    slt    r13, r4, r8
    slt    r2, r9, r4
.Lf16:
    addi   r1, r1, -1
    bne    r1, r0, .Lb15
    beq    r9, r15, .Lf17
    add    r4, r8, r15
    srl    r3, r15, r2
    mul    r12, r4, r4
    slli   r6, r7, 7
.Lf17:
    sltu   r11, r7, r12
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r9, 12(r11)
    lw     r2, 12(r11)
    andi   r14, r8, -320
    slt    r4, r2, r5
    bne    r15, r9, .Lf18
    xor    r13, r14, r2
.Lf18:
    andi   r12, r3, 1434
    andi   r6, r1, -1464
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r14, 8(r6)
    lw     r13, 8(r6)
    remu   r9, r2, r1
    ori    r11, r2, -1837
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r8, 0(r12)
    lw     r14, 0(r12)
    remu   r12, r8, r5
    remu   r3, r11, r13
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r5, 0(r12)
    lw     r13, 0(r12)
    slti   r8, r14, -1748
    bne    r10, r3, .Lf19
    srai   r2, r14, 26
    sll    r10, r15, r14
    ori    r5, r9, -975
    sra    r13, r3, r0
.Lf19:
    slti   r6, r13, -1936
    beq    r14, r3, .Lf20
    div    r13, r8, r13
    slli   r9, r14, 9
.Lf20:
    lui    r10, 0x45e46
    srl    r14, r10, r8
    sltu   r6, r15, r4
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r14, 12(r10)
    lui    r5, 0xc414c
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r1, 12(r14)
    lw     r9, 12(r14)
    andi   r12, r1, 2009
    bne    r3, r14, .Lf21
    mul    r9, r4, r13
.Lf21:
    lui    r3, 0xf0611
    srl    r11, r2, r10
    srli   r8, r15, 2
    lui    r5, 0x2e463
    sub    r12, r14, r5
    srli   r2, r1, 18
    slt    r5, r13, r5
    li     r1, 2
.Lb22:
    xori   r5, r7, -876
    add    r6, r14, r9
    sll    r9, r9, r13
    mulhu  r6, r12, r15
    bne    r11, r9, .Lf23
    srl    r12, r8, r0
    mul    r12, r15, r9
    slti   r5, r7, 838
.Lf23:
    addi   r1, r1, -1
    bne    r1, r0, .Lb22
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r3, 4(r14)
    add    r9, r11, r4
    bne    r10, r13, .Lf24
    slt    r14, r11, r8
    srli   r6, r9, 21
.Lf24:
    mulhsu r3, r7, r12
    ori    r2, r14, -1036
    slti   r6, r11, 1073
    beq    r15, r0, .Lf25
    srai   r5, r2, 29
    srai   r6, r13, 7
    xor    r2, r15, r3
.Lf25:
    beq    r12, r14, .Lf26
    sltiu  r13, r4, 1385
    slli   r12, r15, 26
    lui    r6, 0x10c03
.Lf26:
    lui    r7, 0x32de9
    sll    r12, r1, r12
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r2, 12(r3)
    lw     r12, 12(r3)
    bne    r7, r4, .Lf27
    slt    r14, r6, r6
    srli   r5, r4, 0
.Lf27:
    mulhsu r14, r3, r0
    bne    r7, r10, .Lf28
    and    r2, r13, r3
.Lf28:
    divu   r14, r3, r14
    bne    r14, r0, .Lf29
    lui    r8, 0xda408
.Lf29:
    mulh   r9, r2, r10
    sltu   r6, r10, r12
    rem    r9, r3, r3
    slti   r14, r13, -287
    sra    r7, r12, r13
    andi   r7, r2, 1837
    beq    r2, r13, .Lf30
    andi   r7, r10, -1557
.Lf30:
    srl    r12, r1, r9
    slt    r11, r6, r4
    sll    r10, r3, r8
    srai   r10, r0, 17
    bne    r9, r10, .Lf31
    sltu   r4, r12, r2
    add    r12, r2, r6
    sll    r9, r5, r11
.Lf31:
    mul    r3, r4, r5
    xor    r3, r14, r13
    or     r6, r3, r11
    sltu   r12, r15, r9
    bne    r1, r0, .Lf32
    and    r5, r8, r9
    sra    r2, r13, r5
.Lf32:
    li     r1, 6
.Lb33:
    srli   r14, r2, 25
    sra    r2, r2, r10
    rem    r13, r9, r3
    addi   r1, r1, -1
    bne    r1, r0, .Lb33
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r11, 12(r11)
    lw     r3, 12(r11)
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r2, 12(r11)
    lw     r6, 12(r11)
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r3, 0(r4)
    lw     r5, 0(r4)
    and    r13, r7, r3
    li     r1, 3
.Lb34:
    addi   r12, r15, -597
    remu   r11, r10, r10
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r14, 12(r3)
    lw     r14, 12(r3)
    addi   r1, r1, -1
    bne    r1, r0, .Lb34
    sra    r9, r1, r1
    sub    r12, r12, r14
    lui    r13, 0x1500e
    slt    r9, r4, r1
    srai   r7, r2, 11
    bne    r14, r5, .Lf35
    srl    r6, r13, r10
    sltiu  r2, r2, 693
    srl    r10, r9, r8
.Lf35:
    andi   r11, r2, 682
    srl    r12, r4, r2
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r4, 8(r8)
    lw     r13, 8(r8)
    bne    r11, r0, .Lf36
    sll    r5, r15, r6
    and    r4, r2, r9
    srai   r3, r1, 21
.Lf36:
    xori   r11, r5, -785
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r14, 4(r13)
    lw     r7, 4(r13)
    sltiu  r14, r7, 1629
    sra    r14, r6, r11
    remu   r9, r9, r12
    or     r4, r4, r8
    li     r1, 5
.Lb37:
    sub    r10, r9, r2
    and    r10, r13, r2
    sll    r9, r0, r13
    bne    r7, r12, .Lf38
    sll    r2, r3, r10
.Lf38:
    addi   r1, r1, -1
    bne    r1, r0, .Lb37
    bne    r4, r15, .Lf39
    addi   r3, r6, 48
    srai   r10, r13, 7
    ori    r5, r1, -1050
    sltu   r12, r14, r2
.Lf39:
    li     r1, 5
.Lb40:
    andi   r11, r9, -872
    slti   r5, r5, 1364
    sub    r7, r0, r12
    sll    r8, r8, r0
    sub    r5, r10, r4
    bne    r5, r14, .Lf41
    andi   r14, r14, -1532
    add    r5, r6, r1
    slt    r6, r12, r15
    or     r14, r9, r11
.Lf41:
    addi   r1, r1, -1
    bne    r1, r0, .Lb40
    sll    r3, r13, r12
    srli   r8, r5, 31
    slt    r14, r8, r2
    lui    r4, 0x96688
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r9, 8(r3)
    lw     r11, 8(r3)
    sll    r2, r13, r8
    addi   r2, r11, 1279
    addi   r4, r14, -879
    beq    r7, r11, .Lf42
    add    r11, r4, r14
    lui    r7, 0xe34c0
    andi   r11, r12, 958
.Lf42:
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r5, 0(r3)
    lw     r8, 0(r3)
    xor    r14, r14, r6
    or     r9, r3, r4
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r2, 12(r13)
    lui    r12, 0xb1e1b
    div    r6, r5, r5
    mulhu  r3, r4, r7
    sltu   r10, r11, r14
    beq    r2, r9, .Lf43
    lui    r13, 0xf5139
    rem    r14, r2, r4
    lui    r12, 0x25f8f
    slt    r12, r11, r4
.Lf43:
    slti   r12, r4, -558
    slli   r2, r4, 19
    li     r1, 4
.Lb44:
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r2, 8(r10)
    lw     r12, 8(r10)
    addi   r1, r1, -1
    bne    r1, r0, .Lb44
    bne    r2, r5, .Lf45
    sltu   r11, r10, r1
    slli   r2, r1, 16
.Lf45:
    slti   r8, r15, -1800
    div    r12, r15, r7
    mul    r13, r5, r14
    mulhsu r7, r10, r10
    slli   r8, r11, 6
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r8, 0(r9)
    lw     r4, 0(r9)
    bne    r12, r13, .Lf46
    lui    r4, 0xa7a5a
    lui    r13, 0xa01c2
.Lf46:
    li     r1, 3
.Lb47:
    remu   r6, r0, r2
    mulhu  r5, r11, r1
    bne    r15, r9, .Lf48
    slli   r8, r8, 23
.Lf48:
    add    r8, r6, r11
    addi   r1, r1, -1
    bne    r1, r0, .Lb47
    div    r10, r3, r4
    sll    r14, r11, r4
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r1, 12(r10)
    lw     r4, 12(r10)
    and    r10, r10, r10
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r10, 8(r11)
    lw     r10, 8(r11)
    xori   r6, r11, -1912
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r9, 12(r3)
    mulhu  r6, r1, r15
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r4, 12(r12)
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r6, 0(r11)
    lw     r7, 0(r11)
    srl    r5, r15, r1
    divu   r10, r15, r12
    divu   r10, r8, r15
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r9, 8(r5)
    lw     r6, 8(r5)
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r10, 12(r13)
    lw     r10, 12(r13)
    ori    r6, r12, -1050
    and    r7, r9, r1
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r11, 0(r13)
    andi   r5, r8, 173
    li     r1, 6
.Lb49:
    andi   r2, r2, 0x3fc   # clamp to safe data window
    sw     r7, 4(r2)
    lw     r8, 4(r2)
    andi   r9, r9, 0x3fc   # clamp to safe data window
    sw     r4, 0(r9)
    lw     r10, 0(r9)
    addi   r1, r1, -1
    bne    r1, r0, .Lb49
    lui    r9, 0xf4742
    ori    r6, r1, 290
    or     r11, r1, r5
    srli   r2, r15, 11
    sltu   r11, r3, r10
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r4, 12(r12)
    sll    r3, r5, r14
    sltiu  r2, r9, 713
    andi   r12, r12, 0x3fc   # clamp to safe data window
    sw     r13, 12(r12)
    lw     r3, 12(r12)
    sra    r4, r10, r7
    li     r1, 5
.Lb50:
    xor    r7, r0, r8
    sltiu  r2, r14, -1080
    andi   r8, r8, 0x3fc   # clamp to safe data window
    sw     r3, 8(r8)
    lw     r6, 8(r8)
    addi   r1, r1, -1
    bne    r1, r0, .Lb50
    andi   r4, r4, 0x3fc   # clamp to safe data window
    sw     r4, 12(r4)
    lw     r11, 12(r4)
    slti   r9, r7, -259
    slt    r9, r11, r2
    slt    r10, r6, r4
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r3, 12(r10)
    lw     r13, 12(r10)
    sra    r10, r1, r14
    bne    r14, r1, .Lf51
    sltiu  r6, r12, -1870
    or     r2, r2, r1
    sub    r13, r1, r2
    lui    r9, 0x103f8
.Lf51:
    sltiu  r13, r11, 1395
    srl    r8, r2, r4
    slt    r4, r12, r4
    add    r2, r9, r14
    or     r5, r14, r11
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r1, 0(r5)
    andi   r2, r2, -360
    beq    r14, r1, .Lf52
    xori   r8, r6, -129
    addi   r14, r9, -901
.Lf52:
    li     r1, 6
.Lb53:
    andi   r7, r4, 424
    div    r8, r8, r1
    mulhsu r13, r13, r15
    bne    r12, r10, .Lf54
    srl    r6, r5, r15
    xor    r5, r4, r14
    srli   r10, r13, 8
    or     r6, r10, r2
.Lf54:
    addi   r1, r1, -1
    bne    r1, r0, .Lb53
    beq    r1, r8, .Lf55
    addi   r11, r6, -1452
    srai   r11, r6, 30
    xor    r7, r0, r6
    lui    r13, 0x3c10d
.Lf55:
    andi   r13, r7, 1201
    xori   r8, r9, 895
    andi   r10, r10, 0x3fc   # clamp to safe data window
    sw     r14, 12(r10)
    lw     r13, 12(r10)
    srli   r5, r10, 26
    li     r1, 3
.Lb56:
    bne    r9, r4, .Lf57
    sltu   r8, r7, r15
    divu   r12, r8, r15
.Lf57:
    addi   r1, r1, -1
    bne    r1, r0, .Lb56
    divu   r13, r5, r4
    mul    r10, r1, r2
    addi   r14, r4, 1330
    and    r13, r0, r6
    sltu   r11, r15, r15
    bne    r0, r0, .Lf58
    mul    r6, r13, r5
    slt    r3, r4, r7
    xor    r10, r11, r8
.Lf58:
    or     r11, r7, r9
    srai   r12, r1, 5
    add    r9, r0, r5
    li     r1, 5
.Lb59:
    srai   r3, r1, 14
    andi   r13, r13, 0x3fc   # clamp to safe data window
    sw     r8, 12(r13)
    lw     r3, 12(r13)
    addi   r1, r1, -1
    bne    r1, r0, .Lb59
    mulhsu r2, r10, r0
    rem    r14, r2, r9
    andi   r5, r5, 0x3fc   # clamp to safe data window
    sw     r10, 12(r5)
    lw     r13, 12(r5)
    li     r1, 2
.Lb60:
    srl    r3, r7, r2
    andi   r14, r14, 0x3fc   # clamp to safe data window
    sw     r10, 12(r14)
    lw     r6, 12(r14)
    divu   r5, r12, r13
    andi   r11, r11, 0x3fc   # clamp to safe data window
    sw     r2, 12(r11)
    addi   r1, r1, -1
    bne    r1, r0, .Lb60
    srl    r4, r4, r12
    andi   r3, r3, 0x3fc   # clamp to safe data window
    sw     r0, 0(r3)
    andi   r3, r5, -1333
    sub    r2, r11, r2
    addi   r8, r13, 342
    or     r10, r5, r12
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r8, 8(r6)
    lw     r3, 8(r6)
    andi   r6, r6, 0x3fc   # clamp to safe data window
    sw     r9, 12(r6)
    lw     r3, 12(r6)
    mulhu  r11, r14, r3
    beq    r12, r10, .Lf61
    srli   r7, r10, 27
    srai   r12, r4, 19
    or     r13, r15, r10
    sll    r8, r9, r15
.Lf61:

    # ---- epilogue: halt (MMIO store for the model, self-branch for the RTL) ----
    li     r15, 0x1FFC
    sw     r0, 0(r15)
_spin:
    beq    r0, r0, _spin
