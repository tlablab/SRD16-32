# ============================================================================
#  r0.s -- r0 must read as zero and must discard every write, from EVERY
#          writeback source. zero_guard sits at one boundary, so if it leaks
#          on any path then nop, clear-register and compare-with-zero all
#          break subtly, everywhere.
#
#  Every result below should be zero except the last two, which prove r0
#  still behaves as a source after all the attempted writes.
#
#  addr    value      what
#  0x1000  00000000   r0 after an ALU write        (addi r0, r0, 5)
#  0x1004  00000000   r0 after a register ALU write (add r0, r1, r2)
#  0x1008  00000000   r0 after a load              (lw r0, ...)
#  0x100c  00000000   r0 after a link write        (jal r0, ...)
#  0x1010  00000000   r0 after an upper immediate  (lui r0, 0xfffff)
#  0x1014  00000000   r0 after a multiply          (mul r0, r1, r2)
#  0x1018  00000000   r0 after a divide            (div r0, r1, r2)
#  0x101c  0000002a   r0 still usable as a source: addi r5, r0, 42
#  0x1020  00000001   beq r0, r0 is always taken
# ============================================================================

    li   r14, 0x1000
    li   r1, 0x11111111
    li   r2, 0x22222222

# ---- ALU result writeback (wb_sel = 00) ----
    addi r0, r0, 5
    sw   r0, 0(r14)
    add  r0, r1, r2
    sw   r0, 4(r14)

# ---- load data writeback (wb_sel = 01) ----
    li   r3, 0x1200
    li   r4, 0x33333333
    sw   r4, 0(r3)
    lw   r0, 0(r3)                # try to load into r0
    sw   r0, 8(r14)

# ---- link value writeback (wb_sel = 10) ----
    jal  r0, r0_after_jal         # try to link into r0
r0_after_jal:
    sw   r0, 12(r14)

# ---- upper immediate ----
    lui  r0, 0xfffff
    sw   r0, 16(r14)

# ---- the multi-cycle unit's result ----
    mul  r0, r1, r2
    sw   r0, 20(r14)
    div  r0, r1, r2
    sw   r0, 24(r14)

# ---- r0 still reads as zero when used as a source ----
    addi r5, r0, 42
    sw   r5, 28(r14)

# ---- and the always-taken branch idiom still works ----
    li   r6, 0
    beq  r0, r0, r0_taken
    li   r6, 99                   # poison, must not run
r0_taken:
    addi r6, r6, 1
    sw   r6, 32(r14)

# ---- halt ----
    li   r15, 0x1ffc
    sw   r0, 0(r15)