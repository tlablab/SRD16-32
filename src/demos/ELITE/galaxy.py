

MASK = 0xFFFFFFFF

def hash32(x):
    x &= MASK
    x ^= x >> 16
    x = (x * 0x7FEB352D) & MASK
    x ^= x >> 15
    x = (x * 0x846CA68B) & MASK
    x ^= x >> 16
    return x

ECONOMY = ["Industrial", "Heavy Ind", "Light Ind", "Mining",
           "Refinery",   "Farming",   "Rich Agri", "Poor Agri"]

GOVERNMENT = ["Anarchy", "Feudal", "Multi-gov", "Dictatorship",
              "Communist", "Confederacy", "Democracy", "Corporate"]

SYLLABLES = ["ar","be","ce","di","en","fa","ge","ho",
             "il","ju","ka","le","ma","ne","or","pa",
             "qu","ra","se","ti","us","ve","wa","xe",
             "ya","ze","an","lo","mi","re","so","ta"]

class System:
    __slots__ = ("index","x","y","economy","government","tech",
                 "population","productivity","radius","name","seed")

def make_system(galaxy_seed, index):
    s = System()
    s.index = index
    h = hash32(galaxy_seed ^ (index * 0x9E3779B1 & MASK))
    s.seed = h

    s.x = h & 0xFF
    s.y = (h >> 8) & 0x7F

    s.economy    = (h >> 15) & 0x07
    s.government = (h >> 18) & 0x07

    s.tech = ((h >> 21) & 0x03) + (7 - s.economy) // 2 + s.government // 2 + 1
    if s.tech > 15: s.tech = 15

    s.population   = (s.tech * 4) + s.economy + s.government + 1
    s.productivity = ((s.economy ^ 7) + 3) * (s.government + 4) * s.population
    s.radius       = 2560 + ((h >> 24) & 0x0F) * 256

    n = 2 + ((h >> 28) & 0x01) + ((h >> 29) & 0x01)
    parts = []
    hh = h
    for i in range(n):
        parts.append(SYLLABLES[(hh >> (i * 5)) & 0x1F])
        hh = (hh * 0x2545F491 + 0x9E3779B1) & MASK
    nm = "".join(parts)
    s.name = nm[0].upper() + nm[1:]
    return s

def galaxy(galaxy_seed, n=256):
    return [make_system(galaxy_seed, i) for i in range(n)]

if __name__ == "__main__":
    import sys
    seed = int(sys.argv[1], 0) if len(sys.argv) > 1 else 0x5A17C0DE
    for s in galaxy(seed)[:24]:
        print(f"{s.index:3}  {s.name:14} ({s.x:3},{s.y:3})  "
              f"{ECONOMY[s.economy]:10} {GOVERNMENT[s.government]:12} "
              f"TL{s.tech:2}  pop {s.population/10:.1f}B")
