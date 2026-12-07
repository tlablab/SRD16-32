# ============================================================================
#  branch_range.s -- long-distance branches and jumps.
#
#  Every branch in the other test programs jumps a handful of instructions,
#  so only the low few bits of the offset were ever exercised. This program
#  uses offsets near the architectural limit in BOTH directions, which is
#  where a sign-extension slip or a lost upper immediate bit shows up.
#
#  BEQ/BNE reach   +-2047 instructions  (12-bit signed offset)
#  JAL reaches     +-524287 instructions (20-bit signed offset)
#
#  Offsets used here (the assembler computes them; these are the values):
#      forward BEQ   ~+1852   backward BEQ   ~-1852
#      forward JAL   ~+1591   backward JAL   ~-1591
#      forward BNE   ~+1712   backward BNE   ~-1712
#      not-taken BEQ ~+1867   (offset must be ignored entirely)
#
#  The exact maximum backward branch (-2048 instructions) is NOT reachable
#  at K=13: the branch would have to sit at least 8 KB above its target, and
#  the whole address space is 8 KB. Raise ADDR_BITS to 14 in imem, dmem and
#  the testbench if you want to push to the true limit.
#
#  ---------------------------------------------------------------------------
#  Control walks: start -> far_beq -> back -> far_jal -> back -> far_bne
#                       -> back -> fall through -> halt
#
#  Result table at 0x1E00, above the program image and below the halt word.
#  The markers record the ORDER things happened, so a branch landing in the
#  wrong place shows up as a missing or out-of-place marker.
#
#  addr    value    meaning
#  0x1E00  00000001  reached the start
#  0x1E04  00000002  landed at far_beq          (long forward BEQ worked)
#  0x1E08  00000003  returned from far_beq      (long backward BEQ worked)
#  0x1E0C  00000004  landed at far_jal          (long forward JAL worked)
#  0x1E10  00000005  returned from far_jal      (long backward JAL worked)
#  0x1E14  00000006  landed at far_bne          (long forward BNE worked)
#  0x1E18  00000007  returned from far_bne      (long backward BNE worked)
#  0x1E1C  00000008  fell through the not-taken branch
#
#  0x1E40..0x1E4C must NOT appear in the dump at all. Any of them present
#  means a branch was taken that should not have been, or a jump landed
#  short and ran into poison.
# ============================================================================

    li   r14, 0x1E00              # result table, clear of the program image
    li   r1, 1
    sw   r1, 0(r14)               # marker 1

# ---- long FORWARD conditional branch ----
    beq  r0, r0, far_beq          # always taken, ~+1852 instructions
    li   r1, 0x7ff                # poison: only runs if the branch fell through
    sw   r1, 0x40(r14)

ret_beq:                          # landing site for the long BACKWARD branch
    li   r1, 3
    sw   r1, 8(r14)               # marker 3

# ---- long FORWARD unconditional jump (20-bit offset field) ----
    jal  r0, far_jal              # ~+1591 instructions
    li   r1, 0x7ff
    sw   r1, 0x44(r14)

ret_jal:
    li   r1, 5
    sw   r1, 16(r14)              # marker 5

# ---- long FORWARD branch on the not-equal sense ----
    li   r2, 1                    # r2 != r0, so the BNE below is taken
    bne  r2, r0, far_bne          # ~+1712 instructions
    li   r1, 0x7ff
    sw   r1, 0x48(r14)

ret_bne:
    li   r1, 7
    sw   r1, 24(r14)              # marker 7

# ---- a NOT-TAKEN branch carrying a long offset ----
#  r2 is 1, so this BEQ fails its condition. The large offset must be
#  ignored completely and control must fall straight through.
    beq  r2, r0, never            # ~+1867 instructions, NOT taken
    li   r1, 8
    sw   r1, 28(r14)              # marker 8: fell through correctly

# ---- halt ----
    li   r15, 0x1ffc
    sw   r0, 0(r15)

# ============================================================================
#  far regions -- reached only by long branches, so the gaps between them
#  are never executed. The assembler fills gaps with zero words, which
#  happen to encode as "add r0, r0, r0", i.e. harmless nops if anything
#  ever did fall into them.
# ============================================================================

    .org 0x1900
far_jal:
    li   r1, 4
    sw   r1, 12(r14)              # marker 4
    jal  r0, ret_jal              # long BACKWARD jump, ~-1591

    .org 0x1B00
far_bne:
    li   r1, 6
    sw   r1, 20(r14)              # marker 6
    bne  r2, r0, ret_bne          # long BACKWARD branch, ~-1712

    .org 0x1D00
far_beq:
    li   r1, 2
    sw   r1, 4(r14)               # marker 2
    beq  r0, r0, ret_beq          # long BACKWARD branch, ~-1852

    .org 0x1D80
never:
    li   r1, 0x7ff                # must never execute
    sw   r1, 0x4c(r14)