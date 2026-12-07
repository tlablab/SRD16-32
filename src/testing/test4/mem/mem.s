# ============================================================================
#  mem.s -- loads and stores. Not one LW has executed in the assembled core,
#           so the registered dmem read into wb_sel=01 is untested end to end.
#
#  addr    value      what
#  0x1000  aaaa0001   store then load back
#  0x1004  aaaa0002   positive offset from a base
#  0x1008  aaaa0003   struct-field idiom, three offsets off one pointer
#  0x100c  aaaa0004
#  0x1010  aaaa0005
#  0x1014  aaaa0002   negative offset reaches backwards
#  0x1018  0000002a   value that made a round trip through memory
#  0x101c  00000001   load-use: the loaded value feeds the next instruction
#  0x1020  cccccccc   read back after the aliased write
#  0x1100  cccccccc   written via the ALIASED address 0x3100 (see note)
# ============================================================================

    li   r14, 0x1000

# ---- store, then load the same word back ----
    li   r1, 0xaaaa0001
    sw   r1, 0(r14)
    lw   r2, 0(r14)               # r2 must equal r1

# ---- a pointer plus fixed displacements: the struct-field idiom ----
    li   r1, 0xaaaa0002
    sw   r1, 4(r14)
    li   r1, 0xaaaa0003
    sw   r1, 8(r14)
    li   r1, 0xaaaa0004
    sw   r1, 12(r14)
    li   r1, 0xaaaa0005
    sw   r1, 16(r14)

# ---- negative offset: base above the target ----
    li   r3, 0x1010               # base
    lw   r4, -12(r3)              # reads 0x1004 -> aaaa0002
    sw   r4, 20(r14)

# ---- a value that round-trips through memory and back ----
    li   r1, 42
    li   r5, 0x1200
    sw   r1, 0(r5)
    lw   r6, 0(r5)
    sw   r6, 24(r14)              # 0x2a if the load path works

# ---- load-use: the loaded value is consumed immediately ----
#  harmless in the multi-cycle core, but this is the exact pattern the
#  hazard unit will have to stall on once pipelined
    li   r1, 1
    li   r5, 0x1204
    sw   r1, 0(r5)
    lw   r7, 0(r5)
    add  r8, r7, r0
    sw   r8, 28(r14)

# ---- address aliasing above the decoded range ----
#  Only the low K address bits are decoded, so 0x3100 is the same location
#  as 0x1100 when K = 13. If the model and the RTL disagree here, they are
#  configured with different K -- check ADDR_BITS against the model.
    li   r1, 0xbbbbbbbb
    li   r9, 0x1100
    sw   r1, 0(r9)                # write the real address
    li   r1, 0xcccccccc
    li   r10, 0x3100              # 0x1100 + 0x2000
    sw   r1, 0(r10)               # must overwrite the same word
    lw   r11, 0(r9)               # reads back cccccccc if aliasing works
    sw   r11, 32(r14)             # cccccccc if the alias landed on the same word

# ---- halt ----
    li   r15, 0x1ffc
    sw   r0, 0(r15)