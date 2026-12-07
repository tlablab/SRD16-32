# =============================================================================
# divdiag.s -- divider diagnostic for logic-analyzer capture (16-channel)
#
# Decides ON HARDWARE whether the divider is wrong, or whether the old
# "rem-then-div bug" actually lives in the display path. In RTL simulation the
# exact draw_number rem/div sequence gives CORRECT results for 2560 and 4096,
# so the functional logic is fine and the fault only shows on the board. This
# program drives the RAW div/rem results out over GPIO ports A+B (16 pins),
# bypassing draw_number and the GPU, so the analyzer reads the divider's real
# outputs directly.
#
# ---- 16-channel parallel bus, true polarity, all outputs --------------------
#   gpio_b[7:0] = value[7:0]      (low  byte)
#   gpio_a[6:0] = value[14:8]     (high 7 bits)  -> 15-bit value = {a[6:0],b}
#   gpio_a[7]   = STROBE          -> latch the bus on its RISING edge
#
# The gpio_a pads are separate from the on-board LEDs and carry the true value
# (a driven '1' = a high pin). On each STROBE rising edge, sample gpio_b[7:0]
# and gpio_a[6:0] and assemble value = (gpio_a[6:0] << 8) | gpio_b[7:0].
# The stream repeats forever; trigger the analyzer on STROBE (gpio_a[7]).
#
# GPIO map: port A 0x2000, B 0x2010;  DDR +0, OUT +4, IN +8.
# =============================================================================

        li   r2,  0x0FF0          # stack (dmem RAM, below the 0x2000 MMIO line)
        li   r8,  0x2000          # GPIO base

        li   r15, 0xFF
        sw   r15, 0x00(r8)        # DDRA = outputs (a[6:0] value hi, a[7] strobe)
        sw   r15, 0x10(r8)        # DDRB = outputs (value low byte)

        li   r10, 10              # divisor

restart:
        li   r6,  0               # value counter (LED heartbeat)

        # ---- preamble: exercise every data line + strobe before real data ---
        #      0x0000 / 0x7FFF / 0x5555 / 0x2AAA toggles all 15 data lines and
        #      is an unmistakable frame marker for the start of a pass.
        li   r3, 0x0000
        call emit
        li   r3, 0x7FFF
        call emit
        li   r3, 0x5555
        call emit
        li   r3, 0x2AAA
        call emit

        # ---- the values consttest.hex feeds to draw_number ------------------
        #      10 and 2047 read correct on HW; 2560 and 4096 read wrong.
        li   r7, 10
        call conv
        li   r7, 2560
        call conv
        li   r7, 4096
        call conv
        li   r7, 2047
        call conv

        j    restart

# -----------------------------------------------------------------------------
# conv(value in r7): for each decimal digit (LSB first) emit the remainder then
# the quotient. rem and div are issued back-to-back on identical operands --
# exactly the sequence HANDOFF.md flags as failing.
# -----------------------------------------------------------------------------
conv:
        addi r2, r2, -4
        sw   r1, 0(r2)            # save return address (no callee-saved regs)
cv_loop:
        rem  r11, r7, r10         # V % 10   (divider op #1)
        div  r7,  r7, r10         # V / 10   (divider op #2, same operands)
        mv   r3, r11
        call emit                 # emit the remainder (the digit)
        mv   r3, r7
        call emit                 # emit the quotient  (running value)
        bne  r7, r0, cv_loop
        lw   r1, 0(r2)
        addi r2, r2, 4
        ret

# -----------------------------------------------------------------------------
# emit(value in r3): drive {value[7:0] on B, value[14:8] on A[6:0]} and pulse
# the strobe on A[7]. Clobbers r4,r5,r13; bumps r6; preserves r1,r3,r6,r7,r8,r10,r11.
# -----------------------------------------------------------------------------
emit:
        andi r5, r3, 0xFF
        sw   r5, 0x14(r8)        # port B out = value[7:0]
        srli r5, r3, 8
        andi r5, r5, 0x7F        # value[14:8] -> A[6:0], strobe (A[7]) low
        sw   r5, 0x04(r8)        # port A out, strobe LOW
        li   r13, 200            # settle: let the bus stabilise
d1:     addi r13, r13, -1
        bne  r13, r0, d1
        ori  r4, r5, 0x80        # strobe HIGH  <-- analyzer latches the bus here
        sw   r4, 0x04(r8)
        li   r13, 200            # hold strobe high
d2:     addi r13, r13, -1
        bne  r13, r0, d2
        sw   r5, 0x04(r8)        # strobe LOW
        addi r6, r6, 1
        ret
