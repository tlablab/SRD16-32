# t8_gpio_in.s -- reading real external pin state through PINx
        li   r15, 0x1ffc
        li   r14, 0x2010         # port B

        # leave DDRB = 0 (all inputs, the reset default)
        # the testbench drives B[3:0] low and lets B[7:4] pull high
        lw   r6, 8(r14)          # PINB
        li   r7, 0xF0
        li   r3, 1
        bne  r6, r7, fail

        # PORTB is independent of the pin state
        lw   r6, 4(r14)
        li   r3, 2
        bne  r6, r0, fail

        sw   r0, 0(r15)
        j    done
fail:
        sw   r3, 0(r15)
done:
        j    done