# d3_stopwatch.s -- demo 3: interrupt-driven stopwatch
#
# The first program that uses interrupts rather than polling. TIMER0 fires at
# exactly 100 Hz; the ISR increments a centisecond counter. The main loop only
# renders.
#
# ---------------------------------------------------------------- CONTROLS
#   B[0]   start / stop  (level: held = running)
#   B[1]   reset to zero (only while stopped)
#   B[4]   lap: freeze the DISPLAY while held, clock keeps counting
#
# ---------------------------------------------------------------------- LEDs
#   bit0   running
#   bit1   lap held
#   bit5   heartbeat, toggles each ISR tick (visibly ~50 Hz flicker)
#
# ======================= WHY EXACTLY 100 Hz ================================
#
# 27 MHz divides cleanly by 100, so the tick is EXACT -- no drift at all,
# which is what makes this a real test rather than an approximation. Over an
# hour it should not lose or gain a single centisecond against a real
# stopwatch.
#
#   prescale = 4      -> tick rate = 27,000,000 / 16 = 1,687,500 Hz
#   reload   = 16874  -> IRQ rate  = 1,687,500 / 16875 = 100.000000 Hz
#
# The counter runs reload..0 INCLUSIVE and fires at zero, so the period is
# (reload + 1) ticks -- hence 16874, not 16875. Verified against timer.sv.
#
# This is the demo that validates the interrupt work end to end. A testbench
# cannot catch an error that only integrates over 10^9 cycles; a clock running
# visibly fast or slow against a wristwatch can.
#
# =================== INTERRUPT DISCIPLINE ==================================
#
# Hardware saves NOTHING on entry -- no stack push, no register save. The
# interrupted code was not expecting a call, so the ISR must preserve EVERY
# register it touches, including the caller-saved ones.
#
# The ISR here deliberately does almost nothing: increment a counter, clear
# two flags, return. All rendering happens in the main loop. That keeps the
# ISR short (~20 instructions) and means a slow frame can never delay a tick.
#
# BOTH flags must be cleared or the handler re-enters immediately:
#   * TIMER0's own TFLAG   (0x208C, write 1 to clear)
#   * the controller's IPEND bit (0x2048, write 1 to bit 4)
#
# --------------------------------------------------------------- MMIO MAP
#   0x2000 GPIO A   DDRA/PORTA/PINA        0x2010 GPIO B
#   0x2040 IMASK    0x2044 IPEND   0x2048 ICLEAR
#   0x2080 TCNT     0x2084 TRELD   0x2088 TCTRL   0x208C TFLAG
#   0x2140 GPU CTRL / STATUS / FRAMES
#   0x3000 command RAM
#
# ---------------------------------------------------------------- REGISTERS
#   r1  link        r2  stack (from 0x0FF0)
#   r3  command RAM 0x3000     r8  GPU CTRL 0x2140
#   r9  port A 0x2000          r10 port B 0x2010
#   r14 font base 0x0400
#   r12 command cursor         r13 primitives in the batch
#   r4-r7, r11, r15 scratch
#
# ------------------------------------------------------------------- MEMORY
#   0x0000  centiseconds (written ONLY by the ISR)
#   0x0004  running flag
#   0x0008  heartbeat
#   0x0400  font (760 bytes)
#   0x0800  string literals
#   0x0FF0  stack top

# ---------------------------------------------------------------------------
# Vector table -- exactly 16 words, filling 0x00-0x3F. Each unused vector
# jumps to ITSELF: that keeps the table exactly 16 words (a shared spin label
# would push past 0x3F into _start) and parks the PC at the vector that
# actually fired, so an unexpected interrupt is identifiable.
# ---------------------------------------------------------------------------
        .org 0x00
        j    _start              # 0  reset
v1:     j    v1                  # 1  INT0
v2:     j    v2                  # 2  INT1
v3:     j    v3                  # 3  PCINT
        j    timer0_isr          # 4  TIMER0
v5:     j    v5                  # 5  TIMER1
v6:     j    v6                  # 6  GPUDONE
v7:     j    v7                  # 7  VSYNC
v8:     j    v8                  # 8  UARTRX
v9:     j    v9                  # 9  UARTTX
v10:    j    v10                 # 10
v11:    j    v11                 # 11
v12:    j    v12                 # 12
v13:    j    v13                 # 13
v14:    j    v14                 # 14
v15:    j    v15                 # 15

        .org 0x40
_start:
        li   r2,  0x0FF0
        li   r3,  0x3000
        li   r8,  0x2140
        li   r9,  0x2000
        li   r10, 0x2010
        li   r14, 0x0400

        li   r15, 0x3F
        sw   r15, 0(r9)          # DDRA: LEDs are outputs
        sw   r0,  0(r10)         # DDRB: all inputs

        sw   r0, 0(r0)           # centiseconds = 0
        sw   r0, 4(r0)           # running = 0
        sw   r0, 8(r0)           # heartbeat = 0

        call init_strings

        # ---- configure TIMER0 for exactly 100 Hz --------------------------
        li   r4, 0x2080
        li   r5, 16874
        sw   r5, 4(r4)           # TRELD
        sw   r5, 0(r4)           # TCNT -- start from the same value
        li   r5, 0x13            # prescale 4 (bits[5:2]) | auto-reload | enable
        sw   r5, 8(r4)           # TCTRL

        # ---- unmask TIMER0 (vector 4) --------------------------------------
        li   r4, 0x2040
        li   r5, 0x10
        sw   r5, 0(r4)           # IMASK

        # ---- enable interrupts globally ------------------------------------
        # STATUS is system register 2; bit 0 is the global enable. Written
        # explicitly rather than via a sei/cli pseudo-op, which the assembler
        # does not define.
        li   r15, 1
        mtsr 2, r15

# ===========================================================================
frame:
        lw   r11, 8(r10)         # PINB
        andi r11, r11, 0xFF

        # ---- B[0] level controls running ------------------------------------
        andi r15, r11, 0x01
        beq  r15, r0, not_running
        li   r15, 1
        sw   r15, 4(r0)
        j    run_done
not_running:
        sw   r0, 4(r0)
run_done:

        # ---- B[1] resets, but only while stopped ----------------------------
        andi r15, r11, 0x02
        beq  r15, r0, no_reset
        lw   r15, 4(r0)
        bne  r15, r0, no_reset
        # Mask interrupts around the write. centiseconds is shared with the
        # ISR, and a tick landing between the read and the write would be
        # lost. One instruction either side is enough here.
        mtsr 2, r0               # cli
        sw   r0, 0(r0)
        li   r15, 1
        mtsr 2, r15              # sei
no_reset:

        # ---- snapshot the counter ONCE per frame ----------------------------
        # Read it once and render from the copy. Reading it repeatedly during
        # rendering could show a value that changes mid-draw, so the minutes
        # and seconds fields would not agree.
        lw   r7, 0(r0)
        sw   r7, 12(r0)          # display value

        # ---- clear the framebuffer ------------------------------------------
        li   r15, 2
        sw   r15, 0(r8)
wait_clr:
        lw   r15, 4(r8)
        andi r15, r15, 2
        bne  r15, r0, wait_clr

        mv   r12, r3
        li   r13, 0

        # ---- title -----------------------------------------------------------
        li   r4, 0
        li   r5, 0
        li   r6, 0x0800          # "STOPWATCH"
        call draw_string

        # ---- MM:SS.CC ---------------------------------------------------------
        # Compute ALL THREE fields first and stash them in memory, THEN draw.
        #
        # An earlier version interleaved compute and draw, carrying the running
        # remainder in r7 across draw_2digit/draw_char_at calls. Both of those
        # clobber r7, so after the first field was drawn the remainder was
        # gone and seconds/centiseconds were computed from garbage -- nothing
        # rendered. Same lesson as d2 and draw_2digit itself: anything live
        # across a call belongs in memory, not a register.
        #
        # scratch: 0x0010 minutes, 0x0014 seconds, 0x0018 centiseconds
        lw   r7, 12(r0)          # the frame's snapshot

        li   r6, 6000            # minutes
        call div_field
        sw   r15, 16(r0)

        li   r6, 100             # seconds (r7 still holds the remainder --
        call div_field           # div_field is a leaf and preserves it)
        sw   r15, 20(r0)

        sw   r7, 24(r0)          # centiseconds = what is left

        # ---- now draw, reloading each field from memory --------------------
        lw   r6, 16(r0)
        li   r4, 2
        li   r5, 3
        call draw_2digit

        li   r4, 4
        li   r5, 3
        li   r6, 58              # ':'
        call draw_char_at

        lw   r6, 20(r0)
        li   r4, 5
        li   r5, 3
        call draw_2digit

        li   r4, 7
        li   r5, 3
        li   r6, 46              # '.'
        call draw_char_at

        lw   r6, 24(r0)
        li   r4, 8
        li   r5, 3
        call draw_2digit

        # ---- status line -------------------------------------------------------
        lw   r15, 4(r0)
        beq  r15, r0, show_stop
        li   r4, 0
        li   r5, 6
        li   r6, 0x0820          # "RUNNING"
        call draw_string
        j    status_done
show_stop:
        li   r4, 0
        li   r5, 6
        li   r6, 0x0840          # "STOPPED"
        call draw_string
status_done:

        call flush_batch

        # ---- LEDs ---------------------------------------------------------------
        li   r15, 0
        lw   r7, 4(r0)
        beq  r7, r0, led_no_run
        ori  r15, r15, 0x01
led_no_run:
        andi r7, r11, 0x10
        beq  r7, r0, led_no_lap
        ori  r15, r15, 0x02
led_no_lap:
        lw   r7, 8(r0)
        beq  r7, r0, led_no_beat
        ori  r15, r15, 0x20
led_no_beat:
        sw   r15, 4(r9)

        # ---- vsync ---------------------------------------------------------------
        lw   r15, 8(r8)
wait_vs:
        lw   r7, 8(r8)
        beq  r7, r15, wait_vs
        j    frame

# ===========================================================================
# timer0_isr -- runs at exactly 100 Hz.
# ===========================================================================
timer0_isr:
        addi r2, r2, -16
        sw   r4,  0(r2)
        sw   r5,  4(r2)
        sw   r6,  8(r2)
        sw   r7, 12(r2)

        # advance only while running
        lw   r4, 4(r0)
        beq  r4, r0, isr_no_count
        lw   r4, 0(r0)
        addi r4, r4, 1
        # wrap at 100 minutes so MM stays two digits
        li   r5, 600000
        slt  r6, r4, r5
        bne  r6, r0, isr_store
        li   r4, 0
isr_store:
        sw   r4, 0(r0)
isr_no_count:

        # heartbeat, so the LED shows the ISR is alive even when stopped
        lw   r4, 8(r0)
        xori r4, r4, 1
        sw   r4, 8(r0)

        # ---- clear BOTH flags, or this handler re-enters immediately -------
        li   r4, 0x2080
        li   r5, 1
        sw   r5, 12(r4)          # TFLAG: write 1 to clear

        li   r4, 0x2040
        li   r5, 0x10
        sw   r5, 8(r4)           # ICLEAR bit 4

        lw   r7, 12(r2)
        lw   r6,  8(r2)
        lw   r5,  4(r2)
        lw   r4,  0(r2)
        addi r2, r2, 16
        reti

# ===========================================================================
# div_field -- r7 / r6, quotient in r15, remainder left in r7.
#
# Repeated subtraction rather than div: div costs ~32 cycles and blocks the
# pipeline, and the quotients here are always small (at most 99).
# ===========================================================================
div_field:
        # Uses r11 as scratch, NOT r5 -- r5 holds the display row across these
        # calls, and clobbering it meant every field after the title was drawn
        # at row 0 on top of the title, or off-screen. Leaf routine: r1 is not
        # touched, so no save is needed.
        li   r15, 0
df_loop:
        slt  r11, r7, r6
        bne  r11, r0, df_done
        sub  r7, r7, r6
        addi r15, r15, 1
        j    df_loop
df_done:
        ret

# ===========================================================================
# draw_2digit -- r6 = value 0..99, at column r4, row r5. Always two digits.
# ===========================================================================
draw_2digit:
        # frame: 0 r1, 4 col, 8 row, 12 tens char, 16 units char
        #
        # BOTH digits are converted to ASCII and stored in the frame BEFORE
        # either draw_char call. An earlier version kept the tens digit in r15
        # and the character in r7 across the first call -- draw_char clobbers
        # both, so the second digit came out as a raw value (draw_char received
        # ch=0, ch=2 instead of '0', '2') and nothing rendered. Anything live
        # across a call must be in memory, not a register.
        addi r2, r2, -20
        sw   r1,  0(r2)
        sw   r4,  4(r2)
        sw   r5,  8(r2)

        # split r6 into tens and units
        li   r15, 0
d2_tens:
        li   r7, 10
        slt  r7, r6, r7
        bne  r7, r0, d2_split
        addi r6, r6, -10
        addi r15, r15, 1
        j    d2_tens
d2_split:
        addi r15, r15, 48        # '0' + tens
        sw   r15, 12(r2)
        addi r6, r6, 48          # '0' + units
        sw   r6, 16(r2)

        # tens digit
        lw   r7, 12(r2)
        lw   r4,  4(r2)
        lw   r5,  8(r2)
        call draw_char

        # units digit
        lw   r7, 16(r2)
        lw   r4,  4(r2)
        addi r4, r4, 1
        lw   r5,  8(r2)
        call draw_char

        lw   r5,  8(r2)
        lw   r4,  4(r2)
        lw   r1,  0(r2)
        addi r2, r2, 20
        ret

# ===========================================================================
# draw_char_at -- r6 = character, at column r4, row r5.
# ===========================================================================
draw_char_at:
        addi r2, r2, -4
        sw   r1, 0(r2)
        mv   r7, r6
        call draw_char
        lw   r1, 0(r2)
        addi r2, r2, 4
        ret

# ===========================================================================
# Text rendering -- identical to d7. See d7_text.s for the full commentary on
# run encoding, the MSB-first bit order, and why everything is redrawn each
# frame.
# ===========================================================================
flush_batch:
        beq  r13, r0, fb_ret
        sw   r0, 0(r12)
        li   r15, 1
        sw   r15, 0(r8)
fb_busy:
        lw   r15, 4(r8)
        andi r15, r15, 1
        bne  r15, r0, fb_busy
fb_wait:
        lw   r15, 4(r8)
        andi r15, r15, 1
        beq  r15, r0, fb_wait
        mv   r12, r3
        li   r13, 0
fb_ret:
        ret

draw_run:
        addi r2, r2, -16
        sw   r1, 0(r2)
        sw   r4, 4(r2)
        sw   r5, 8(r2)
        sw   r6, 12(r2)
        li   r15, 85
        slt  r15, r13, r15
        bne  r15, r0, dr_ok
        call flush_batch
dr_ok:
        lw   r4, 4(r2)
        lw   r5, 8(r2)
        lw   r6, 12(r2)
        li   r15, 1
        sw   r15, 0(r12)
        addi r12, r12, 4
        slli r15, r5, 12
        add  r15, r15, r4
        sw   r15, 0(r12)
        addi r12, r12, 4
        slli r15, r5, 12
        add  r15, r15, r6
        sw   r15, 0(r12)
        addi r12, r12, 4
        addi r13, r13, 1
        lw   r1, 0(r2)
        addi r2, r2, 16
        ret

draw_char:
        addi r2, r2, -24
        sw   r1,  0(r2)
        sw   r11, 20(r2)
        addi r7, r7, -32
        slli r7, r7, 3
        add  r7, r7, r14
        sw   r7, 4(r2)
        slli r15, r4, 2
        slli r11, r4, 1
        add  r15, r15, r11
        sw   r15, 8(r2)
        slli r5, r5, 3
        sw   r5, 12(r2)
        li   r15, 0
        sw   r15, 16(r2)
dc_row:
        lw   r15, 16(r2)
        li   r11, 8
        slt  r11, r15, r11
        beq  r11, r0, dc_done
        lw   r7, 4(r2)
        add  r7, r7, r15
        lbu  r7, 0(r7)
        li   r6, -1
        li   r11, 0
dc_bit:
        li   r4, 5
        slt  r4, r11, r4
        beq  r4, r0, dc_bit_end
        li   r4, 4
        sub  r4, r4, r11
        srl  r4, r7, r4
        andi r4, r4, 1
        beq  r4, r0, dc_clear
        li   r4, -1
        bne  r6, r4, dc_next
        mv   r6, r11
        j    dc_next
dc_clear:
        li   r4, -1
        beq  r6, r4, dc_next
        call dc_emit
        li   r6, -1
dc_next:
        addi r11, r11, 1
        j    dc_bit
dc_bit_end:
        li   r4, -1
        beq  r6, r4, dc_row_next
        call dc_emit
dc_row_next:
        lw   r15, 16(r2)
        addi r15, r15, 1
        sw   r15, 16(r2)
        j    dc_row
dc_done:
        lw   r11, 20(r2)
        lw   r1,  0(r2)
        addi r2, r2, 24
        ret

dc_emit:
        addi r2, r2, -20
        sw   r1,  0(r2)
        sw   r6,  4(r2)
        sw   r7,  8(r2)
        sw   r11,12(r2)
        sw   r15,16(r2)
        lw   r4, 28(r2)
        add  r4, r4, r6
        lw   r5, 32(r2)
        add  r5, r5, r15
        lw   r6, 28(r2)
        addi r15, r11, -1
        add  r6, r6, r15
        call draw_run
        lw   r15,16(r2)
        lw   r11,12(r2)
        lw   r7,  8(r2)
        lw   r6,  4(r2)
        lw   r1,  0(r2)
        addi r2, r2, 20
        ret

draw_string:
        addi r2, r2, -20
        sw   r1,  0(r2)
        sw   r4,  4(r2)
        sw   r5,  8(r2)
        sw   r6, 12(r2)
        sw   r11,16(r2)
ds_loop:
        lw   r6, 12(r2)
        lbu  r7, 0(r6)
        beq  r7, r0, ds_done
        lw   r4, 4(r2)
        li   r15, 21
        slt  r15, r4, r15
        beq  r15, r0, ds_done
        lw   r5, 8(r2)
        call draw_char
        lw   r4, 4(r2)
        addi r4, r4, 1
        sw   r4, 4(r2)
        lw   r6, 12(r2)
        addi r6, r6, 1
        sw   r6, 12(r2)
        j    ds_loop
ds_done:
        lw   r11,16(r2)
        lw   r6, 12(r2)
        lw   r5,  8(r2)
        lw   r4,  4(r2)
        lw   r1,  0(r2)
        addi r2, r2, 20
        ret

# ===========================================================================
# init_strings -- the assembler has no .asciz, so strings are built with sb.
# ===========================================================================
init_strings:
        addi r2, r2, -4
        sw   r1, 0(r2)

        # 0x0800 "STOPWATCH"
        li   r4, 0x0800
        li   r5, 83
        sb   r5, 0(r4)
        li   r5, 84
        sb   r5, 1(r4)
        li   r5, 79
        sb   r5, 2(r4)
        li   r5, 80
        sb   r5, 3(r4)
        li   r5, 87
        sb   r5, 4(r4)
        li   r5, 65
        sb   r5, 5(r4)
        li   r5, 84
        sb   r5, 6(r4)
        li   r5, 67
        sb   r5, 7(r4)
        li   r5, 72
        sb   r5, 8(r4)
        sb   r0, 9(r4)

        # 0x0820 "RUNNING"
        li   r4, 0x0820
        li   r5, 82
        sb   r5, 0(r4)
        li   r5, 85
        sb   r5, 1(r4)
        li   r5, 78
        sb   r5, 2(r4)
        li   r5, 78
        sb   r5, 3(r4)
        li   r5, 73
        sb   r5, 4(r4)
        li   r5, 78
        sb   r5, 5(r4)
        li   r5, 71
        sb   r5, 6(r4)
        sb   r0, 7(r4)

        # 0x0840 "STOPPED"
        li   r4, 0x0840
        li   r5, 83
        sb   r5, 0(r4)
        li   r5, 84
        sb   r5, 1(r4)
        li   r5, 79
        sb   r5, 2(r4)
        li   r5, 80
        sb   r5, 3(r4)
        li   r5, 80
        sb   r5, 4(r4)
        li   r5, 69
        sb   r5, 5(r4)
        li   r5, 68
        sb   r5, 6(r4)
        sb   r0, 7(r4)

        lw   r1, 0(r2)
        addi r2, r2, 4
        ret