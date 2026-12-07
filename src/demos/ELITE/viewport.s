project:
        lw   r12, 8(r4)          # z
        li   r13, 0x00008000     # NEAR = 0.5
        slt  r14, r12, r13
        bne  r14, r0, pr_reject
        li   r13, 0x0FA00000     # FAR = 4000.0
        slt  r14, r13, r12
        bne  r14, r0, pr_reject

        lw   r15, 0(r4)          # x
        li   r13, 110            # FOCAL
        mul  r15, r15, r13
        div  r15, r15, r12       # (x * FOCAL) / z  -- Q16 cancels, gives px
        addi r15, r15, 64        # + CX
        sw   r15, 0(r5)

        lw   r15, 4(r4)          # y
        li   r13, 110
        mul  r15, r15, r13
        div  r15, r15, r12
        li   r13, 32             # CY - (y*FOCAL)/z : screen y grows DOWNWARD
        sub  r15, r13, r15
        sw   r15, 4(r5)
        ret
pr_reject:
        li   r15, -32768         # sentinel: this vertex is unusable
        sw   r15, 4(r5)
        ret

render_objects:
        addi r2, r2, -4
        sw   r1, 0(r2)

        li   r3, 0x0CC0

        li   r12, 0x3000
        sw   r12, 32(r3)         # command cursor
        sw   r0,  36(r3)         # primitive count
        li   r8, 0               # object index

ro_obj:
        li   r14, 16
        slt  r14, r8, r14
        beq  r14, r0, ro_end

        slli r14, r8, 5          # object stride = 8 words = 32 bytes
        li   r15, 0x0A00
        add  r9, r15, r14        # r9 = this object

        lw   r14, 16(r9)         # active flag
        beq  r14, r0, ro_next

        mv   r4, r9
        li   r5, 0x0C80          # VSCRATCH: object view position
        sw   r8, 0(r3)
        sw   r9, 4(r3)
        call to_view
        lw   r8, 0(r3)
        lw   r9, 4(r3)

        li   r14, 0x0C80
        lw   r15, 8(r14)         # view z
        li   r13, 0x00008000
        slt  r13, r15, r13
        bne  r13, r0, ro_next_restore
        li   r13, 0x0FA00000
        slt  r13, r13, r15
        bne  r13, r0, ro_next_restore

        lw   r14, 12(r9)         # model index
        slli r14, r14, 7         # 128 bytes per model slot
        li   r15, 0x0D00
        add  r10, r15, r14       # r10 = model base
        sw   r10, 8(r3)

        lw   r11, 0(r10)         # vertex count
        sw   r11, 12(r3)
        li   r14, 0
        sw   r14, 16(r3)     # vertex index
rv_loop:
        lw   r14, 16(r3)
        lw   r11, 12(r3)
        slt  r15, r14, r11
        beq  r15, r0, rv_done

        # vertex address = model + 8 + i*12
        slli r15, r14, 2
        slli r13, r14, 3
        add  r15, r15, r13       # i*12
        lw   r10, 8(r3)
        add  r15, r10, r15
        addi r4, r15, 8
        li   r5, 0x0C90          # VSCRATCH: rotated vertex
        call to_view

        li   r14, 0x0C90
        li   r15, 0x0C80
        lw   r4, 0(r14)
        lw   r5, 0(r15)
        add  r4, r4, r5
        sw   r4, 0(r14)
        lw   r4, 4(r14)
        lw   r5, 4(r15)
        add  r4, r4, r5
        sw   r4, 4(r14)
        lw   r4, 8(r14)
        lw   r5, 8(r15)
        add  r4, r4, r5
        sw   r4, 8(r14)

        lw   r14, 16(r3)
        slli r5, r14, 3          # PROJ entry = 2 words
        li   r15, 0x0C00
        add  r5, r15, r5
        li   r4, 0x0C90
        call project

        lw   r14, 16(r3)
        addi r14, r14, 1
        sw   r14, 16(r3)
        j    rv_loop
rv_done:

        lw   r10, 8(r3)
        lw   r11, 0(r10)         # vertex count
        lw   r14, 4(r10)         # edge count
        sw   r14, 20(r3)
        slli r15, r11, 2
        slli r13, r11, 3
        add  r15, r15, r13
        add  r15, r10, r15
        addi r15, r15, 8
        sw   r15, 24(r3)

        li   r14, 0
        sw   r14, 28(r3)     # edge index
re_loop:
        lw   r14, 28(r3)
        lw   r15, 20(r3)
        slt  r13, r14, r15
        beq  r13, r0, re_done

        slli r15, r14, 2
        lw   r13, 24(r3)
        add  r15, r13, r15
        lw   r15, 0(r15)         # packed edge (b<<8)|a
        andi r10, r15, 0xFF      # a
        srli r11, r15, 8
        andi r11, r11, 0xFF      # b

        slli r10, r10, 3
        li   r15, 0x0C00
        add  r10, r15, r10       # PROJ[a]
        slli r11, r11, 3
        add  r11, r15, r11       # PROJ[b]

        li   r15, -32768
        lw   r13, 4(r10)
        beq  r13, r15, re_next
        lw   r13, 4(r11)
        beq  r13, r15, re_next

        lw   r13, 32(r3)     # command cursor
        li   r15, 1              # CMD_LINE
        sw   r15, 0(r13)
        addi r13, r13, 4

        lw   r4, 0(r10)          # a.x
        lw   r5, 4(r10)          # a.y
        andi r4, r4, 0xFFF
        andi r5, r5, 0xFFF
        slli r5, r5, 12
        add  r4, r4, r5
        sw   r4, 0(r13)
        addi r13, r13, 4

        lw   r4, 0(r11)
        lw   r5, 4(r11)
        andi r4, r4, 0xFFF
        andi r5, r5, 0xFFF
        slli r5, r5, 12
        add  r4, r4, r5
        sw   r4, 0(r13)
        addi r13, r13, 4
        sw   r13, 32(r3)

        lw   r13, 36(r3)     # primitive count
        addi r13, r13, 1
        sw   r13, 36(r3)

re_next:
        lw   r14, 28(r3)
        addi r14, r14, 1
        sw   r14, 28(r3)
        j    re_loop
re_done:

ro_next_restore:
        lw   r8, 0(r3)
        lw   r9, 4(r3)
ro_next:
        addi r8, r8, 1
        j    ro_obj
ro_end:
        lw   r12, 32(r3)
        lw   r13, 36(r3)
        lw   r1, 0(r2)
        addi r2, r2, 4
        ret
