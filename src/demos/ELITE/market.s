#     price = base + economy*grad + (rnd & mask)      tenths of a credit
#     qty   = qbase + economy*qgrad + (rnd2 & 15)     clamped 0..63
#
# Economy runs 0 (Industrial) .. 7 (Poor Agricultural), and the SIGN of grad
# is the entire trade model:
#
#     grad < 0   cheaper on AGRICULTURAL worlds   (grain, textiles, minerals)
#     grad > 0   cheaper on INDUSTRIAL worlds     (machinery, computers)
#
#   in   SYS_SEED / SYS_ECONOMY / SYS_TECH  (written by gen_system)
#   out  MARKET block, 10 x (price, qty); price 0 means unavailable
#
#   0x0780  MARKET      10 x 2 words: price (tenths of a credit), quantity
#   0x0800  COMMODITY   10 x 8 bytes, from the data image:
#             word 0  bits 15:0  base price
#                     bits 23:16 gradient   (SIGNED)
#                     bits 31:24 price mask
#             word 1  bits  7:0  base quantity
#                     bits 15:8  qty gradient (SIGNED)
#                     bits 23:16 minimum tech level
#
#   r1 link, r2 stack
#   r4  commodity index      r5  rolling rnd
#   r9  table pointer        r10 output pointer
#   r11 economy              r12 tech
#   r6, r7, r8, r13, r14, r15  scratch

gen_market:
        addi r2, r2, -4
        sw   r1, 0(r2)

        li   r14, 0x0700
        lw   r5,  0(r14)         # SYS_SEED  -> rnd
        lw   r11, 12(r14)        # SYS_ECONOMY
        lw   r12, 20(r14)        # SYS_TECH

        li   r9,  0x0800         # commodity table
        li   r10, 0x0780         # market output
        li   r4,  0              # commodity index

mk_loop:
        li   r6, 10
        slt  r6, r4, r6
        beq  r6, r0, mk_done

        # rnd = rnd * 0x19660D + 0x3C6EF35F
        li   r6, 0x0019660D
        mul  r5, r5, r6
        li   r6, 0x3C6EF35F
        add  r5, r5, r6

        lw   r13, 0(r9)          # base | grad<<16 | mask<<24
        lw   r14, 4(r9)          # qbase | qgrad<<8 | mintl<<16

        srli r6, r14, 16
        andi r6, r6, 0xFF        # mintl
        slt  r6, r12, r6
        beq  r6, r0, mk_avail
        sw   r0, 0(r10)          # price = 0 means unavailable
        sw   r0, 4(r10)
        j    mk_next
mk_avail:

        li   r6, 0xFFFF
        and  r7, r13, r6         # base

        srli r8, r13, 16
        andi r8, r8, 0xFF
        slli r8, r8, 24   
        srai r8, r8, 24
        mul  r8, r8, r11
        add  r7, r7, r8

        srli r8, r13, 24
        andi r8, r8, 0xFF        # mask
        srli r6, r5, 8
        and  r6, r6, r8
        add  r7, r7, r6          # r7 = price

        li   r6, 4
        slt  r8, r7, r6
        beq  r8, r0, mk_price_ok
        mv   r7, r6
mk_price_ok:
        sw   r7, 0(r10)

        # qty = qbase + economy*qgrad + (rnd>>20 & 15), clamp 0..63
        andi r7, r14, 0xFF       # qbase
        srli r8, r14, 8
        andi r8, r8, 0xFF
        slli r8, r8, 24          # sign extend qgrad
        srai r8, r8, 24
        mul  r8, r8, r11
        add  r7, r7, r8

        srli r6, r5, 20
        andi r6, r6, 0x0F
        add  r7, r7, r6

        slt  r8, r7, r0          # clamp low
        beq  r8, r0, mk_q_hi
        li   r7, 0
mk_q_hi:
        li   r6, 63              # clamp high
        slt  r8, r6, r7
        beq  r8, r0, mk_q_ok
        mv   r7, r6
mk_q_ok:
        sw   r7, 4(r10)

mk_next:
        addi r9,  r9,  8
        addi r10, r10, 8
        addi r4,  r4,  1
        j    mk_loop
mk_done:
        lw   r1, 0(r2)
        addi r2, r2, 4
        ret
