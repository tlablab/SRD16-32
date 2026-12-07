# t7_gpio.s -- four-port GPIO: DDR, PORT, PIN, and port independence
        li   r15, 0x1ffc
        li   r14, 0x2000         # port A base

        # DDRA = 0xFF (all outputs), PORTA = 0xA5, PINA should read back 0xA5
        li   r5, 0xFF
        sw   r5, 0(r14)          # DDRA
        li   r5, 0xA5
        sw   r5, 4(r14)          # PORTA
        lw   r6, 4(r14)          # read PORTA
        li   r3, 1
        bne  r6, r5, fail

        lw   r6, 0(r14)          # read DDRA
        li   r7, 0xFF
        li   r3, 2
        bne  r6, r7, fail

        # PINA reflects the driven value on an output pin
        lw   r6, 8(r14)
        li   r3, 3
        bne  r6, r5, fail

        # ---- port independence: B must be untouched by A's writes ---------
        li   r14, 0x2010         # port B
        lw   r6, 0(r14)          # DDRB should still be 0 (reset default)
        li   r3, 4
        bne  r6, r0, fail

        li   r5, 0x0F
        sw   r5, 0(r14)          # DDRB = 0x0F
        li   r5, 0x33
        sw   r5, 4(r14)          # PORTB = 0x33
        lw   r6, 4(r14)
        li   r7, 0x33
        li   r3, 5
        bne  r6, r7, fail

        # port A must be unchanged by port B's writes
        li   r14, 0x2000
        lw   r6, 4(r14)
        li   r7, 0xA5
        li   r3, 6
        bne  r6, r7, fail

        lw   r6, 0(r14)
        li   r7, 0xFF
        li   r3, 7
        bne  r6, r7, fail

        # ---- ports C and D exist and reset to 0 ---------------------------
        li   r14, 0x2020
        lw   r6, 0(r14)
        li   r3, 8
        bne  r6, r0, fail

        li   r14, 0x2030
        lw   r6, 0(r14)
        li   r3, 9
        bne  r6, r0, fail

        # ---- byte access to GPIO is NOT supported (word only) -------------
        # deliberately not tested: the ABI says MMIO is word-access only

        sw   r0, 0(r15)
        j    done
fail:
        sw   r3, 0(r15)
done:
        j    done