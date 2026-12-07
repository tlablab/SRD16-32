        lui   r14, 0x2          # r14 = 0x2000  (GPIO OUT)
        addi  r4,  r0, 0        # a = 0
        addi  r5,  r0, 1        # b = 1
 
loop:
        sw    r4,  0(r14)       # LEDs = a
 
        lui   r7,  0x300        # delay = 0x300000
delay:
        addi  r7,  r7, -1       # delay--
        bne   r7,  r0, delay    # until zero
 
        add   r6,  r4, r5       # next = a + b
        andi  r6,  r6, 0x3F     # next &= 63
        add   r4,  r5, r0       # a = b
        add   r5,  r6, r0       # b = next
        jal   r0,  loop         # forever