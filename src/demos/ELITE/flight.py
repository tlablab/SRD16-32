import math

FRAC = 16
ONE  = 1 << FRAC
RENORM_INTERVAL = 16

def mul(a, b):  return (a * b) >> FRAC
def dot(a, b):  return sum(mul(a[k], b[k]) for k in range(3))
def cross(a, b):
    return [mul(a[1],b[2]) - mul(a[2],b[1]),
            mul(a[2],b[0]) - mul(a[0],b[2]),
            mul(a[0],b[1]) - mul(a[1],b[0])]

def matmul(A, B):
    return [[sum(mul(A[i][k], B[k][j]) for k in range(3)) for j in range(3)]
            for i in range(3)]

def rot_pitch(s, c): return [[ONE,0,0], [0,c,-s], [0,s,c]]
def rot_roll (s, c): return [[c,-s,0], [s,c,0], [0,0,ONE]]

def normalise(v):
    n   = dot(v, v)
    inv = (3*ONE - n) >> 1          # 1/sqrt(n) for n near 1
    return [mul(x, inv) for x in v]

def reorthonormalise(M):
    r0 = normalise(M[0])
    d  = dot(M[1], r0)
    r1 = normalise([M[1][k] - mul(d, r0[k]) for k in range(3)])
    r2 = cross(r0, r1)              # true rotation by construction
    return [r0, r1, r2]

RATE   = 0.03                        # radians per frame, ~1.7 degrees
SIN_R  = int(round(math.sin(RATE) * ONE))
COS_R  = int(round(math.cos(RATE) * ONE))

MAX_SPEED = 40                       # world units per frame
ACCEL     = 2

class Ship:
    def __init__(self):
        self.M      = [[ONE,0,0],[0,ONE,0],[0,0,ONE]]
        self.speed  = 0
        self.frame  = 0

    def update(self, pitch, roll, thrust):
        """pitch/roll/thrust are -1, 0 or +1."""
        if pitch:
            s = SIN_R if pitch > 0 else -SIN_R
            self.M = matmul(self.M, rot_pitch(s, COS_R))
        if roll:
            s = SIN_R if roll > 0 else -SIN_R
            self.M = matmul(self.M, rot_roll(s, COS_R))

        self.speed = max(0, min(MAX_SPEED, self.speed + thrust*ACCEL))

        self.frame += 1
        if self.frame % RENORM_INTERVAL == 0:
            self.M = reorthonormalise(self.M)

    def to_view(self, p):
        """World-space point -> view space. This is the transform every ship
        vertex goes through before projection."""
        return [sum(mul(self.M[i][k], p[k]) for k in range(3)) for i in range(3)]

    def advance_world(self, objects):
        """The player does not move; the world moves past. Forward is row 2
        of the orientation matrix."""
        fwd = self.M[2]
        for o in objects:
            for k in range(3):
                o[k] -= fwd[k] * self.speed >> FRAC

def orthonormality_error(M):
    e = 0.0
    for i in range(3):
        e = max(e, abs(sum((M[i][j]/ONE)**2 for j in range(3)) - 1.0))
    for i in range(3):
        for j in range(i+1, 3):
            e = max(e, abs(sum((M[i][k]/ONE)*(M[j][k]/ONE) for k in range(3))))
    return e
