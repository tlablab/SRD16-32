    
    li r4,  2
    li r5,  2
    li r8,  0x2140
    li r9,  0x2000
    li r10, 0x2010
    
    li   r13, 0x3F
    sw   r13, 0(r9)
    sw   r0, 0(r10)
    
    li r1, 64       # x = 64
    li r2, 32       # x = 32
    li r3, 1        # dX = 1
    li r9, 1        # dY = 1
    
    frame:
        lw r11, 8(r10)
        andi r11, r11, 0xFF
        
        li r14, 1
        
        andi r13, r11, 0x10      # left_up
        beq  r13, r0, no_left_up
        li   r15, 0
        beq  r4, r15, no_left_up
        sub  r4, r4, r14
    no_left_up:
        andi r13, r11, 0x20      # left_down
        beq  r13, r0, no_left_down
        li   r15, 50 
        beq  r4, r15, no_left_down
        add  r4, r4, r14
    no_left_down:

        andi r13, r11, 0x40      # right_up
        beq  r13, r0, no_right_up
        li   r15, 0
        beq  r5, r15, no_right_up 
        sub  r5, r5, r14
    no_right_up:
        andi r13, r11, 0x80      # right_down
        beq  r13, r0, ball_update
        li   r15, 50
        beq  r5, r15, ball_update
        add  r5, r5, r14
    ball_update:
        add r1, r1, r3   # x += dX
        add r2, r2, r9   # y += dY

        li  r13, 1
        slt r14, r2, r13
        beq r14, r0, no_top_bounce
        li  r9, 1 # if y <= 1, down
    no_top_bounce:
        li  r13, 62
        slt r14, r2, r13
        bne r14, r0, no_bot_bounce  # if r2 < r13, skip
        li  r9, -1                  # if y >= 62, up
        
    no_bot_bounce:
        li  r13, 3
        bne r1, r13, check_right_pad
        
        # blt r2, r4
        slt r14, r2, r4
        bne r14, r0, check_right_pad
        
        # blt r13, r2 (r13 = r4 + 12)
        addi r13, r4, 12
        slt r14, r13, r2
        bne r14, r0, check_right_pad
        
        li  r3, 1
        
    check_right_pad:
        li  r13, 124
        bne r1, r13, check_bounds
        
        # blt r2, r5
        slt r14, r2, r5
        bne r14, r0, check_bounds
        
        # blt r13, r2 (r13 = r5 + 12)
        addi r13, r5, 12
        slt r14, r13, r2
        bne r14, r0, check_bounds
        
        li  r3, -1

    check_bounds:
        slt r14, r1, r0
        bne r14, r0, reset_ball
        
        li  r13, 127
        slt r14, r13, r1
        beq r14, r0, build
        
    reset_ball:
        li  r1, 64
        li  r2, 32

    build:
        li   r12, 0x3000
        
        li   r13, 1 # CMD_LINE
        sw   r13, 0(r12)
        addi r12, r12, 4
        sw   r0,  0(r12) # (0,0)
        addi r12, r12, 4
        li   r14, 127 # (127,0)
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r14, 0x3F000 # (0,63)
        sw   r14, 0(r12)
        addi r12, r12, 4
        li   r14, 0x3F07F # (127,63)
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r13, 0(r12)
        addi r12, r12, 4
        sw   r0,  0(r12) # (0,0)
        addi r12, r12, 4
        li   r14, 0x3F000 # (0,63)
        sw   r14, 0(r12)
        addi r12, r12, 4

        sw   r13, 0(r12)
        addi r12, r12, 4
        li   r14, 127     # (127,0)
        sw   r14, 0(r12)
        addi r12, r12, 4
        li   r14, 0x3F07F # (127,63)
        sw   r14, 0(r12)
        addi r12, r12, 4
        
        li   r6,  0x00040 # (64,0)
        li   r7,  0x3E040 # (64,62)
        li   r13, 1       # CMD_LINE
        li   r14, 0x2000  # y += 2

    line_loop:
        sw   r13, 0(r12)  # CMD_LINE
        addi r12, r12, 4

        sw   r6, 0(r12)   # (64,y)
        addi r12, r12, 4

        add  r6, r6, r14  # y += 1

        sw   r6, 0(r12)   # (64,Y+1)
        addi r12, r12, 4

        beq  r6, r7, line_done

        add  r6, r6, r14 # y += 1
        add  r6, r6, r14 # y += 1 -> y += 2
        j    line_loop

    line_done:
        li   r13, 1 # CMD_LINE
        sw   r13, 0(r12)
        addi r12, r12, 4

        slli r14, r4, 12
        addi r14, r14, 2
        sw   r14, 0(r12)
        addi r12, r12, 4

        addi r15, r4, 12
        slli r15, r15, 12
        addi r15, r15, 2
        sw   r15, 0(r12)
        addi r12, r12, 4
        
        sw   r13, 0(r12)
        addi r12, r12, 4

        slli r14, r5, 12
        addi r14, r14, 125
        sw   r14, 0(r12)
        addi r12, r12, 4

        addi r15, r5, 12
        slli r15, r15, 12
        addi r15, r15, 125
        sw   r15, 0(r12)
        addi r12, r12, 4
        
        li   r13, 1 # CMD_LINE
        sw   r13, 0(r12)
        addi r12, r12, 4

        slli r14, r2, 12
        add  r14, r14, r1
        sw   r14, 0(r12)    
        addi r12, r12, 4

        addi r15, r2, 1
        slli r15, r15, 12   
        add  r15, r15, r1   
        sw   r15, 0(r12)    
        addi r12, r12, 4
        
        andi r13, r11, 0x08
        bne  r13, r0, emit_end
        
    emit_end:
        sw   r0, 0(r12)

        lw   r15, 8(r8)

        li   r13, 2
        sw   r13, 0(r8)    
        
    wait_clr:
        lw   r13, 4(r8)
        andi r13, r13, 2
        bne  r13, r0, wait_clr

        li   r13, 1
        sw   r13, 0(r8) 
        
        
    wait_vs:
        lw   r13, 8(r8)
        beq  r13, r15, wait_vs

        j    frame