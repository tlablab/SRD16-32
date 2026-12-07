
FRAC = 16
ONE  = 1 << FRAC
CX, CY = 64, 32
FOCAL  = 110
NEAR   = ONE // 2
FAR    = 4000 * ONE

def mul(a, b): return (a * b) >> FRAC

def to_view(M, p):
    return [sum(mul(M[i][k], p[k]) for k in range(3)) for i in range(3)]

def idiv(a, b):
    q = abs(a) // abs(b)
    return q if (a < 0) == (b < 0) else -q

def project(v):
    x, y, z = v
    if z < NEAR or z > FAR:
        return None
    px = CX + idiv(x * FOCAL, z)
    py = CY - idiv(y * FOCAL, z)
    return (px, py)

def render(M, objects, models):
    out = []
    for obj in objects:
        vp = to_view(M, obj['pos'])
        if vp[2] < NEAR or vp[2] > FAR:
            continue
        model = models[obj['type']]
        proj = []
        for vert in model['verts']:
            vv = to_view(M, vert)
            vv = [vv[k] + vp[k] for k in range(3)]
            proj.append(project(vv))
        for a, b in model['edges']:
            if proj[a] is None or proj[b] is None:
                continue
            out.append((proj[a], proj[b]))
    return out
