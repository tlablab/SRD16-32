#   0x0700  SYS_SEED       the raw hash, kept for market price derivation
#   0x0704  SYS_X          chart position 0..255
#   0x0708  SYS_Y          chart position 0..127
#   0x070C  SYS_ECONOMY    0..7, low = industrial, high = agricultural
#   0x0710  SYS_GOVT       0..7, low = anarchy, high = corporate
#   0x0714  SYS_TECH       1..15
#   0x0718  SYS_POP        population, tenths of a billion
#   0x071C  SYS_PRODUCT    productivity, drives market prices
#   0x0720  SYS_RADIUS     planet radius
#   0x0728  SYS_NAME       up to 8 chars + NUL
#   0x0740  SYLLABLES      32 x 2 chars = 64 bytes (from the data image)
#
#   r1 link, r2 stack
#   r4  index (input, preserved)      r5  h, the running hash
#   r6, r7, r8  scratch
#   r9  name write pointer            r10 name loop counter
#   r11 syllable table base           r12, r13, r14, r15 scratch

gen_system:
        addi r2, r2, -8
        sw   r1, 0(r2)
        sw   r4, 4(r2)

        li   r6, 0x9E3779B1
        mul  r5, r4, r6
        li   r6, 0x5A17C0DE      # GALAXY_SEED
        xor  r5, r5, r6

        srli r6, r5, 16
        xor  r5, r5, r6
        li   r6, 0x7FEB352D
        mul  r5, r5, r6
        srli r6, r5, 15
        xor  r5, r5, r6
        li   r6, 0x846CA68B
        mul  r5, r5, r6
        srli r6, r5, 16
        xor  r5, r5, r6

        li   r14, 0x0700
        sw   r5, 0(r14)          # SYS_SEED

        andi r6, r5, 0xFF
        sw   r6, 4(r14)          # SYS_X   0..255
        srli r6, r5, 8
        andi r6, r6, 0x7F
        sw   r6, 8(r14)          # SYS_Y   0..127

        srli r7, r5, 15
        andi r7, r7, 0x07        # r7 = economy
        sw   r7, 12(r14)
        srli r8, r5, 18
        andi r8, r8, 0x07        # r8 = government
        sw   r8, 16(r14)

        # tech = ((h>>21) & 3) + (7 - economy)/2 + government/2 + 1, max 15
        srli r6, r5, 21
        andi r6, r6, 0x03
        li   r12, 7
        sub  r12, r12, r7        # 7 - economy
        srli r12, r12, 1
        add  r6, r6, r12
        srli r12, r8, 1          # government / 2
        add  r6, r6, r12
        addi r6, r6, 1
        li   r12, 15             # clamp
        slt  r13, r12, r6
        beq  r13, r0, tech_ok
        mv   r6, r12
tech_ok:
        sw   r6, 20(r14)         # SYS_TECH  (r6 = tech, kept below)

        # population = tech*4 + economy + government + 1
        slli r12, r6, 2
        add  r12, r12, r7
        add  r12, r12, r8
        addi r12, r12, 1
        sw   r12, 24(r14)        # SYS_POP

        # productivity = ((economy ^ 7) + 3) * (government + 4) * pop
        # Drives market prices. Industrial worlds (low economy index) produce
        # more, so the XOR inverts the scale.
        xori r13, r7, 7
        addi r13, r13, 3
        addi r15, r8, 4
        mul  r13, r13, r15
        mul  r13, r13, r12
        sw   r13, 28(r14)        # SYS_PRODUCT

        # radius = 2560 + ((h>>24) & 15) * 256
        srli r12, r5, 24
        andi r12, r12, 0x0F
        slli r12, r12, 8
        li   r13, 2560
        add  r12, r12, r13
        sw   r12, 32(r14)        # SYS_RADIUS

# Name synthesis.
#
#   n = 2 + ((h>>28)&1) + ((h>>29)&1)          2..4 syllables
#   for i in 0..n-1:
#       syllable = SYLLABLES[(hh >> (i*5)) & 31]
#       hh = hh * 0x2545F491 + PHI

        srli r6, r5, 28
        andi r6, r6, 0x01
        srli r7, r5, 29
        andi r7, r7, 0x01
        add  r10, r6, r7
        addi r10, r10, 2         # r10 = syllable count 2..4

        li   r9,  0x0728         # name write pointer
        li   r11, 0x0740         # syllable table base
        mv   r15, r5             # hh, the running name seed
        li   r13, 0              # i

name_loop:
        slt  r6, r13, r10
        beq  r6, r0, name_done

        # index = (hh >> (i*5)) & 31
        slli r6, r13, 2
        add  r6, r6, r13         # i*5
        srl  r6, r15, r6
        andi r6, r6, 0x1F

        slli r6, r6, 1           # 2 bytes per syllable
        add  r6, r11, r6
        lbu  r7, 0(r6)
        sb   r7, 0(r9)
        lbu  r7, 1(r6)
        sb   r7, 1(r9)
        addi r9, r9, 2

        # hh = hh * 0x2545F491 + PHI
        li   r6, 0x2545F491
        mul  r15, r15, r6
        li   r6, 0x9E3779B1
        add  r15, r15, r6

        addi r13, r13, 1
        j    name_loop
name_done:
        sb   r0, 0(r9)           # NUL terminate

        # capitalise the first letter: ASCII lowercase - 32 = uppercase
        li   r9, 0x0728
        lbu  r7, 0(r9)
        addi r7, r7, -32
        sb   r7, 0(r9)

        lw   r4, 4(r2)
        lw   r1, 0(r2)
        addi r2, r2, 8
        ret
