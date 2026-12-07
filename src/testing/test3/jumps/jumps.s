# ============================================================================
#  jumps.s -- JAL, JALR, the link register, and a nested call. No jump has
#             executed in the assembled core, so pc_plus4 as a writeback
#             source (wb_sel=10) and jalr_target = alu_res are both unproven.
#
#  addr    value      what
#  0x1000  ????????   link value written by JAL (an address -- see note)
#  0x1004  00000000   register the JAL skipped over, so never written
#  0x1008  00000007   nested call: f1 adds 1 and 4, f2 adds 2
#  0x100c  00000002   JALR to a computed address landed on the right word
#  0x1010  00000005   the "j" pseudo skipped the poison instruction
#  0x1014  ????????   ra saved and restored around the nested call
#
#  NOTE the two link values are addresses, so they depend on where the
#  assembler placed things. They will match between the model and the RTL
#  (same binary); just do not expect a round number.
# ============================================================================

    li   r14, 0x1000              # result table
    li   r2,  0x1800              # stack pointer

# ---- JAL writes PC+4 into rd, and control skips what follows ----
    jal  r3, after_jal
    li   r4, 0x7ff                # jumped over, so r4 stays 0
after_jal:
    sw   r3, 0(r14)               # the link value
    sw   r4, 4(r14)               # 0 if the jump really skipped the li

# ---- nested call: main -> f1 -> f2 ----
    li   r5, 0
    call f1                       # jal r1, f1
    sw   r5, 8(r14)               # 1 + 2 + 4 = 7

# ---- JALR to an address computed at run time ----
#  jal captures the address of the next instruction, then we add a
#  displacement and jump there, skipping one instruction.
    jal  r6, jr_base
jr_base:
    addi r6, r6, 12               # three instructions on from jr_base
    jalr r0, 0(r6)
    addi r8, r0, 1                # skipped
    addi r8, r0, 2                # landed here
    sw   r8, 12(r14)

# ---- the j pseudo (jal r0, target): jump with no link ----
    li   r9, 5
    j    skip
    li   r9, 99                   # poison, must not run
skip:
    sw   r9, 16(r14)

# ---- ra survived the nested call ----
    sw   r1, 20(r14)

# ---- halt ----
    li   r15, 0x1ffc
    sw   r0, 0(r15)

# ============================================================================
#  functions -- placed after the halt so control never falls into them
# ============================================================================

# f1 is a non-leaf: it must save ra before calling f2
f1:
    addi r2, r2, -4
    sw   r1, 0(r2)                # push ra
    addi r5, r5, 1
    call f2
    addi r5, r5, 4
    lw   r1, 0(r2)                # pop ra
    addi r2, r2, 4
    ret

# f2 is a leaf: it calls nothing, so it need not save ra
f2:
    addi r5, r5, 2
    ret