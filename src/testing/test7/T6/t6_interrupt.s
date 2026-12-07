# t6_interrupt.s -- full interrupt sequence, driven by TIMER0
#
# REQUIRES the assembler patch (assembler_system_patch.md).
# REQUIRES the .org directive to place the vector table (your assembler has it).
# Halt code 0 = pass, else the failing check ID.
#
# This is the real end-to-end test: a timer fires, hardware vectors to the
# handler, the handler runs and clears the source, RETI resumes the
# interrupted code exactly where it left off.
#
# The vector table occupies the first 16 words of INSTRUCTION memory, so the
# program proper starts at 0x40. Slot 0 is the reset vector.
#
# MMIO (per the ABI):
#   0x2040 IMASK   bit n enables vector n
#   0x2048 ICLEAR  write 1 to bit n to clear pending
#   0x2080 TCNT    timer0 count
#   0x2084 TRELD   timer0 reload
#   0x2088 TCTRL   bit0 enable, bit1 auto-reload, bits[5:2] prescale
#   0x208C TFLAG   bit0 expiry, write 1 to clear
#
# TIMER0 is vector 4.

        .org 0x00
        j    _start              # vector 0: reset
v1:     j    v1                  # vector 1: INT0   (not wired yet)
v2:     j    v2                  # vector 2: INT1   (not wired yet)
v3:     j    v3                  # vector 3: PCINT  (not wired yet)
        j    timer0_isr          # vector 4: TIMER0
v5:     j    v5                  # vector 5: TIMER1
v6:     j    v6                  # vector 6: GPUDONE
v7:     j    v7                  # vector 7: VSYNC
v8:     j    v8                  # vector 8: UARTRX
v9:     j    v9                  # vector 9: UARTTX
v10:    j    v10                 # vector 10
v11:    j    v11                 # vector 11
v12:    j    v12                 # vector 12
v13:    j    v13                 # vector 13
v14:    j    v14                 # vector 14
v15:    j    v15                 # vector 15

# The table is EXACTLY 16 words (0x00-0x3F), so the next free address is
# 0x40 and _start begins there with no gap. Each unused vector jumps to
# ITSELF rather than to a shared spin label -- that keeps the table exactly
# 16 words (a separate label would push past 0x3F and collide with _start),
# and it is better diagnostically: the PC parks at the VECTOR that fired, so
# a stuck CPU tells you WHICH unexpected interrupt occurred.

        .org 0x40
_start:
        li   r15, 0x1ffc         # halt address
        li   r2,  0x1000         # stack pointer (unused, but conventional)

        li   r10, 0              # r10 = handler-ran flag
        li   r11, 0              # r11 = handler call count

        # ---- configure TIMER0: short period, auto-reload ------------------
        li   r14, 0x2080
        li   r5, 20
        sw   r5, 4(r14)          # TRELD = 20
        sw   r5, 0(r14)          # TCNT  = 20
        li   r5, 0x3             # enable | auto-reload, prescale 0
        sw   r5, 8(r14)          # TCTRL

        # ---- unmask TIMER0 (vector 4) in the interrupt controller ---------
        li   r14, 0x2040
        li   r5, 0x10            # bit 4
        sw   r5, 0(r14)          # IMASK

        # ---- enable interrupts globally -----------------------------------
        li   r6, 1
        mtsr 2, r6               # STATUS[0] = 1  (sei)

        # ---- wait for the handler to run ----------------------------------
        # r10 is set by the ISR. Bounded so a failure terminates rather than
        # hanging: if the interrupt never arrives, we fall through and fail.
        li   r12, 20000          # timeout counter
wait_loop:
        bne  r10, r0, got_irq
        addi r12, r12, -1
        bne  r12, r0, wait_loop

        li   r3, 1               # timed out: interrupt never fired
        j    fail

got_irq:
        # ---- the handler ran. Check what it recorded ----------------------
        # CAUSE must be 4 (TIMER0's vector number), captured by the ISR
        li   r7, 4
        li   r3, 2
        bne  r13, r7, fail       # r13 = CAUSE as read by the ISR

        # ---- interrupts must have been re-enabled by RETI -----------------
        mfsr r5, 2
        li   r7, 1
        li   r3, 3
        bne  r5, r7, fail

        # ---- disable and check the timer actually counted -----------------
        mtsr 2, r0               # cli -- stop further interrupts
        li   r14, 0x2080
        sw   r0, 8(r14)          # TCTRL = 0, disable timer

        # the handler should have run at least once
        li   r3, 4
        beq  r11, r0, fail

        # ---- ordinary code still works after all that ---------------------
        li   r5, 100
        li   r6, 23
        sub  r8, r5, r6
        li   r7, 77
        li   r3, 5
        bne  r8, r7, fail

        li   r14, 0x100
        li   r5, 0x1234ABCD
        sw   r5, 0(r14)
        lbu  r6, 0(r14)
        li   r7, 0xCD
        li   r3, 6
        bne  r6, r7, fail

        sw   r0, 0(r15)
        j    done
fail:
        sw   r3, 0(r15)
done:
        j    done

# ---------------------------------------------------------------------------
# TIMER0 handler
#
# Hardware saves NOTHING on entry -- this handler must preserve every register
# it touches, including caller-saved ones, because the interrupted code was
# not expecting a call. It uses r4/r5/r6 and saves all three.
#
# It must also clear BOTH the timer's own flag (TFLAG) and the controller's
# pending bit (ICLEAR), or it will be re-entered immediately after RETI.
# ---------------------------------------------------------------------------
timer0_isr:
        addi r2, r2, -12
        sw   r4, 0(r2)
        sw   r5, 4(r2)
        sw   r6, 8(r2)

        # record CAUSE for the main program to check
        mfsr r13, 1              # r13 = CAUSE (should be 4)

        # clear the timer's expiry flag
        li   r4, 0x2080
        li   r5, 1
        sw   r5, 12(r4)          # TFLAG = 1 -> clears bit 0

        # clear the controller's pending bit for vector 4
        li   r4, 0x2040
        li   r5, 0x10
        sw   r5, 8(r4)           # ICLEAR bit 4

        # signal the main program
        li   r10, 1
        addi r11, r11, 1

        lw   r6, 8(r2)
        lw   r5, 4(r2)
        lw   r4, 0(r2)
        addi r2, r2, 12
        reti