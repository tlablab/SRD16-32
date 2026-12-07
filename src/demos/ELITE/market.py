
MASK = 0xFFFFFFFF

#          name          base  grad  qbase qgrad mask  minTL
COMMODITIES = [
    ("Grain",             52,   -4,   40,   +5,  0x0F,  0),
    ("Livestock",         74,   -6,   30,   +4,  0x0F,  0),
    ("Textiles",          96,   -8,   24,   +3,  0x1F,  0),
    ("Water",             36,   -3,   50,   +2,  0x07,  0),
    ("Minerals",         142,  -11,   28,   -2,  0x1F,  2),
    ("Alloys",           196,  +16,   20,   -3,  0x1F,  4),
    ("Machinery",        268,  +21,   16,   -4,  0x3F,  5),
    ("Medicine",         340,  +27,   12,   -2,  0x3F,  7),
    ("Computers",        520,  +42,    9,   -3,  0x3F,  9),
    ("Luxuries",         760,  +60,    6,   -2,  0x7F, 10),
]

def market(sys_seed, economy, tech):
    """Returns [(name, price_tenths, quantity), ...]. Price 0 means the good
    is unavailable at this tech level."""
    out = []
    rnd = sys_seed & MASK
    for name, base, grad, qbase, qgrad, mask, mintl in COMMODITIES:
        rnd = (rnd * 0x19660D + 0x3C6EF35F) & MASK   # rolling step
        r1 = (rnd >> 8) & mask
        r2 = (rnd >> 20) & 0x0F

        if tech < mintl:
            out.append((name, 0, 0))
            continue

        price = base + economy * grad + r1
        if price < 4: price = 4                       # never free

        qty = qbase + economy * qgrad + r2
        if qty < 0:  qty = 0
        if qty > 63: qty = 63
        out.append((name, price, qty))
    return out

if __name__ == "__main__":
    import sys as _s
    _s.path.insert(0, ".")
    from galaxy import galaxy, ECONOMY
    g = galaxy(0x5A17C0DE)
    for s in (g[4], g[2]):     # an industrial world and a poor-agri one
        print(f"\n{s.name}  {ECONOMY[s.economy]}  TL{s.tech}")
        for n, p, q in market(s.seed, s.economy, s.tech):
            if p == 0: print(f"    {n:11}      --")
            else:      print(f"    {n:11} {p/10:7.1f} cr  x{q}")
