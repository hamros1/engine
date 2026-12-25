"""How the machine (melee) stands, goes and winds up, ours: a boiler on two legs. Wide, low, straight back, everything from the shoulders.

    blender -b --factory-startup --disable-autoexec --python-exit-code 1 -P machine_moves.py -- --skeleton UAL1_Standard.glb --glb machine_moves.glb"""
import math
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from moves import FPS, Skeleton, Stride, blend, ease, keyed, option


def arm(swing, out, bend, inwards=10, lift=0, roll=0, wrist=0, fist=1, reach=0):
    return dict(swing=swing, out=out, bend=bend, inwards=inwards, lift=lift, roll=roll, wrist=wrist, fist=fist, reach=reach)


def leg(ahead, out, yaw=20, heel=0, up=0, knee=30):
    return dict(ball=(ahead, out, .0152 + up), yaw=yaw, heel=heel, knee=knee, toe=1)


STAND = dict(hips=(0, 0, -.19), hip=(0, 0, 0), back=(0, 3, 0), head=(0, 4, 0),
             arm_l=arm(14, 46, 78, 2, 2), arm_r=arm(6, 48, 82, 2, 2), leg_l=leg(.13, .40, 26, knee=38), leg_r=leg(-.05, .43, 34, knee=44))


def stand(t):
    """One stroke of the piston in 2.4 s: up at once, held, and slowly down."""
    k = ease(0, .11, t) * (1 - ease(.40, .97, t)) + .18 * math.sin(math.pi * min(max((t - .06) / .16, 0), 1))
    up = blend(STAND, dict(STAND, hips=(0, 0, -.15), back=(0, -7, 0), head=(0, 2, 0), arm_l=arm(2, 58, 94, 0, 18), arm_r=arm(-6, 60, 98, 0, 18)), k)
    return up


def going(stride, low, bob, lean, shoulders, hips, arms, pump, aside=.02):
    def pose(t):
        w = 2 * math.pi
        m = stride.middle()
        swing = math.cos(w * (t - m + .25 * 1.0))       # 1 while the left leg is before the body
        down = math.cos(2 * w * (t - m))                # 1 while a foot is under the body
        side = math.cos(w * (t - m))                    # 1 while that is the left one
        left, right = arms * -swing, arms * swing
        return dict(hips=(0, aside * side, low - bob * down), hip=(-hips * swing, lean * .4, -3 * side), back=(shoulders * swing, lean + 2 * down, 2 * side), head=(0, 5, 0),
                    arm_l=arm(left - 4, 40, 84 + pump * max(left, -20) / max(arms, 1), 8, 4 + 3 * down), arm_r=arm(right - 4, 40, 84 + pump * max(right, -20) / max(arms, 1), 8, 4 + 3 * down),
                    leg_l=stride.foot(t), leg_r=stride.foot(t + .5))
    return pose


WALK = Stride(24, .60, 1.06, .60, .19, .10, 40)
RUN = Stride(20, .28, 1.12, .60, .17, .26, 46)
FAST = Stride(18, .20, 1.22, .58, .15, .34, 52)
BACK = Stride(18, .46, 1.00, .50, .20, .12, 40, backwards=True)

# The strong shape at the end of each wind-up. Four outlines that nobody can take for each other.
HAUL = dict(hips=(-.12, 0, -.36), hip=(-48, 6, 0), back=(-82, 20, -8), head=(-8, 8, 0),              # the fist far behind, the other arm at the enemy
            arm_l=arm(88, 22, 6, 0, 8, fist=.1, reach=10), arm_r=arm(-74, 52, 58, 0, 20), leg_l=leg(.56, .17, 2, knee=8), leg_r=leg(-.52, .24, 62, knee=60))
PALM = dict(hips=(-.10, -.10, -.10), hip=(-22, -8, -4), back=(-44, -12, -6), head=(-4, 2, 0),        # one knee up, the open hand beside the head
            arm_l=arm(66, 10, 74, 34, 4), arm_r=arm(-14, 88, 128, -30, 20, wrist=-62, fist=0), leg_l=leg(.34, .10, 4, heel=20, up=.46, knee=4), leg_r=leg(-.10, .12, 40, knee=40))
RAM = dict(hips=(.06, 0, -.34), hip=(8, 58, 0), back=(14, 84, 0), head=(4, 26, 0),                   # one fist on the ground, the other thrown back, like before a race
           arm_l=arm(-46, 34, 24, 0, 10), arm_r=arm(72, 6, 12, 0, 4), leg_l=leg(.10, .20, 6, knee=14), leg_r=leg(-.62, .20, 6, heel=48, knee=12))
CORE = dict(hips=(.10, 0, -.26), hip=(0, -18, 0), back=(0, -44, 0), head=(0, -26, 0),                # the breast open, both arms torn back
            arm_l=arm(-52, 58, 26, 0, 8), arm_r=arm(-52, 58, 26, 0, 8), leg_l=leg(.20, .46, 34, knee=42), leg_r=leg(-.16, .48, 40, knee=46))


def wound(shape):
    """Slow at first and then with weight. The clip ends where the strong shape begins to be held."""
    dip = keyed([(0, 0), (.30, .16), (.52, .30), (1, 1)])
    return lambda t: blend(STAND, shape, dip(t))


def main():
    made = Skeleton(option("--skeleton"))
    made.clip("Machine_Stand", round(2.4 * FPS), stand)
    for name, stride, pose in (("Machine_Walk", WALK, going(WALK, -.15, .014, 5, 13, 7, 22, 10)), ("Machine_Run", RUN, going(RUN, -.225, .018, 11, 24, 10, 46, 14)),
                               ("Machine_Run_Fast", FAST, going(FAST, -.18, .024, 17, 28, 12, 58, 14)), ("Machine_Back", BACK, going(BACK, -.17, .014, 2, 9, 6, 16, 6))):
        made.clip(name, stride.frames, pose)
        print("SPEED", name, "%.4f yards a second" % stride.speed(), "contact", round(stride.frames * 0), round(stride.frames * .5))
    for name, shape in (("Machine_Haul", HAUL), ("Machine_Palm", PALM), ("Machine_Ram", RAM), ("Machine_Core", CORE)):
        made.clip(name, 24, wound(shape))
    made.save(option("--glb"))


main()
