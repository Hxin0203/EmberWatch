"""Rebuild the skinned, single-surface field cast. Coordinates are Godot Y-up, +Z forward.

The alpha channel on the opaque vertex colors masks the lanterns, eyes and crystals.
Each loft is authored in bind space and weighted to a named pivot. Runtime poses are
shared between all copies of a species, while their skeletons remain independent.
"""

import array
import json
import math
import struct
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "godot" / "assets" / "actors"


def plus(a, b):
    return tuple(x + y for x, y in zip(a, b))


def minus(a, b):
    return tuple(x - y for x, y in zip(a, b))


def times(a, k):
    return tuple(x * k for x in a)


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def normal(a):
    return times(a, 1 / max(1e-9, math.sqrt(dot(a, a))))


def cross(a, b):
    x, y, z = a
    u, v, w = b
    return y*w - z*v, z*u - x*w, x*v - y*u


def rgb(code):
    values = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [v / 12.92 if v <= .04045 else ((v + .055) / 1.055)**2.4 for v in values]


class Cast:
    def __init__(self, name):
        self.name = name
        self.bones = []
        self.bone_ids = {}
        self.positions, self.normals, self.colors, self.joints = [], [], [], []
        self.bone("Root", (0, 0, 0))

    def bone(self, name, at, parent=None):
        self.bone_ids[name] = len(self.bones)
        self.bones.append((name, at, parent))
        return name

    def face(self, verts, color, bone, glow=0):
        n = normal(cross(minus(verts[1], verts[0]), minus(verts[2], verts[0])))
        # A restrained baked face variation keeps the silhouettes legible under cold ambient light.
        tone = .93 + .10*n[1] + .055*n[0]
        linear = [min(1, c*tone) for c in rgb(color)] + [glow]
        for i in range(1, len(verts) - 1):
            self.positions.extend((verts[0], verts[i], verts[i+1]))
            self.normals.extend([n] * 3)
            self.colors.extend([linear] * 3)
            self.joints.extend([self.bone_ids[bone]] * 3)

    def tube(self, bone, path, widths, color, sides=7, glow=0, spin=.0):
        rings = []
        direction = normal(minus(path[-1], path[0]))
        # Transport the same lateral axis along the stroke to prevent twists on horns and tails.
        ref = (1, 0, 0) if abs(direction[0]) < .86 else (0, 0, 1)
        for i, (p, width) in enumerate(zip(path, widths)):
            tangent = normal(minus(path[min(i+1, len(path)-1)], path[max(0, i-1)]))
            u = normal(minus(ref, times(tangent, dot(tangent, ref))))
            v = cross(u, tangent)
            w, d = (width, width) if isinstance(width, (float, int)) else width
            ring = []
            for side in range(sides):
                ang = spin + 2*math.pi*side/sides
                ring.append(plus(p, plus(times(u, w*math.sin(ang)), times(v, d*math.cos(ang)))))
            rings.append(ring)
        self.face(list(reversed(rings[0])), color, bone, glow)
        for lower, upper in zip(rings, rings[1:]):
            for i in range(sides):
                j = (i + 1) % sides
                self.face([lower[i], lower[j], upper[j], upper[i]], color, bone, glow)
        self.face(rings[-1], color, bone, glow)

    def stone(self, bone, p, size, color, glow=0, sides=7):
        x, y, z = p
        w, h, d = size
        heights = [-.98, -.62, .03, .62, .98]
        widths = [.16, .78, 1, .82, .18]
        self.tube(bone, [(x, y+h*t, z) for t in heights],
                  [(w*t, d*t) for t in widths], color, sides, glow, .20)

    def stick(self, bone, a, b, r1, r2, color, sides=6, glow=0):
        self.tube(bone, [a, b], [r1, r2], color, sides, glow)

    def save(self):
        binary, views, acc = bytearray(), [], []

        def attribute(rows, fmt, component, kind, bounds=False):
            while len(binary) % 4:
                binary.append(0)
            values = array.array(fmt, (v for row in rows for v in row)).tobytes()
            views.append({"buffer": 0, "byteOffset": len(binary), "byteLength": len(values)})
            binary.extend(values)
            data = {"bufferView": len(views)-1, "componentType": component,
                    "count": len(rows), "type": kind}
            if bounds:
                data.update(min=list(map(min, zip(*rows))), max=list(map(max, zip(*rows))))
            acc.append(data)
            return len(acc)-1

        attrs = {"POSITION": attribute(self.positions, "f", 5126, "VEC3", True),
                 "NORMAL": attribute(self.normals, "f", 5126, "VEC3"),
                 "COLOR_0": attribute(self.colors, "f", 5126, "VEC4"),
                 "JOINTS_0": attribute([(j, 0, 0, 0) for j in self.joints], "B", 5121, "VEC4"),
                 "WEIGHTS_0": attribute([(1, 0, 0, 0)]*len(self.joints), "f", 5126, "VEC4")}
        mats = []
        nodes = [{"name": self.name, "mesh": 0, "skin": 0}]
        for name, at, parent in self.bones:
            pos = at if parent is None else minus(at, self.bones[self.bone_ids[parent]][1])
            nodes.append({"name": name, "translation": list(pos)})
            if parent is not None:
                nodes[self.bone_ids[parent]+1].setdefault("children", []).append(len(nodes)-1)
            x, y, z = at
            mats.append([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -x, -y, -z, 1])
        inverse = attribute(mats, "f", 5126, "MAT4")
        data = {"asset": {"version": "2.0", "generator": "Emberwatch field cast"},
                "scene": 0, "scenes": [{"nodes": [0, 1]}], "nodes": nodes,
                "meshes": [{"name": self.name, "primitives": [{"attributes": attrs, "material": 0}]}],
                "materials": [{"name": "Dyed facets", "pbrMetallicRoughness":
                               {"metallicFactor": 0, "roughnessFactor": .88}}],
                "skins": [{"inverseBindMatrices": inverse, "joints": list(range(1, len(nodes))),
                           "skeleton": 1}], "accessors": acc, "bufferViews": views,
                "buffers": [{"byteLength": len(binary)}]}
        json_bytes = json.dumps(data, separators=(",", ":")).encode()
        json_bytes += b" " * (-len(json_bytes) % 4)
        binary.extend(bytes(-len(binary) % 4))
        data_bytes = (struct.pack("<I4s", len(json_bytes), b"JSON") + json_bytes
                      + struct.pack("<I4s", len(binary), b"BIN\x00") + binary)
        out = OUT / (self.name + ".glb")
        out.write_bytes(struct.pack("<4sII", b"glTF", 2, 12+len(data_bytes)) + data_bytes)
        print(f"{out.name}: {len(self.positions)//3} faces, {len(self.bones)} joints, 1 surface")


def hood(m, bone, center, size, fabric, trim, face):
    """Hollow peaked hood, with an inset brow and exposed angular lower face."""
    cx, cy, cz = center
    sx, sy, sz = size

    def pt(x, y, z):
        return cx+x*sx, cy+y*sy, cz+z*sz

    contours = [(-.74, .34, .44, .40), (-.46, .89, .89, .15),
                (.22, 1, 1, .03), (.79, .90, .89, -.06)]
    # Cross section around +Z, proceeding from the upper lip clockwise.
    outline = [(0, 1.12), (-.69, .75), (-.96, .08), (-.69, -.80),
               (0, -1.03), (.69, -.80), (.96, .08), (.69, .75)]
    hoops = []
    for z, w, h, dy in contours:
        hoops.append([pt(x*w, y*h+dy, z+.18*max(0, y)) for x, y in outline])
    m.face(list(reversed(hoops[0])), fabric, bone)
    for a, b in zip(hoops, hoops[1:]):
        for i in range(8):
            j = (i+1) % 8
            m.face([a[i], a[j], b[j], b[i]], fabric, bone)
    inner = [pt(x*.71, y*.68-.02, .80+.16*max(0, y)) for x, y in outline]
    for i in range(8):
        j = (i+1) % 8
        m.face([hoops[-1][i], hoops[-1][j], inner[j], inner[i]], trim, bone)
    m.face(inner, face, bone)


def keeper():
    m = Cast("keeper")
    hips = m.bone("Hips", (0, .83, 0), "Root")
    chest = m.bone("Chest", (0, 1.10, .01), hips)
    head = m.bone("Head", (0, 1.69, .01), chest)
    cape = m.bone("Cape", (0, 1.63, -.14), chest)
    # A flared, split mantle. The dark lining and two narrow copper hems are visible from the rear.
    for i in range(12):
        def fold(index, row):
            a = -1.82 + index * 3.64 / 12
            ridge = .043 * (index % 2)
            span, depth, height = [(.34,.21,1.65), (.47,.32,1.41),
                                   (.53,.43,.91), (.61,.53,.48)][row]
            y = height + (.13*abs(math.sin(a)) if row == 3 else 0)
            if row == 3:
                y -= (.13 if index % 3 == 1 else .035) * math.cos(a*.45)
            return (math.sin(a)*(span+ridge), y, -.05-math.cos(a)*(depth+ridge))
        for r in range(3):
            vertices = [fold(i,r),fold(i+1,r),fold(i+1,r+1),fold(i,r+1)]
            shade = ["893b41", "a04449", "71343f", "943e46"][i%4]
            m.face(list(reversed(vertices)), shade, cape)
            m.face(vertices, "5e333a", cape)
            if r == 2:
                p, q = vertices[3], vertices[2]
                m.face([plus(p,(0,.028,-.008)), plus(q,(0,.028,-.008)),
                        plus(q,(0,.065,-.008)), plus(p,(0,.065,-.008))], "cb8463", cape)
    m.tube(hips, [(0,.68,0),(0,.83,.01),(0,1.10,.01),(0,1.18,.01)],
           [(.32,.24),(.34,.23),(.26,.20),(.29,.21)], "574637", 9)
    m.tube(chest, [(0,1.09,.03),(0,1.25,.025),(0,1.51,-.01),(0,1.63,0)],
           [(.28,.22),(.30,.23),(.40,.25),(.26,.20)], "69533f", 9)
    m.tube(hips, [(0,1.00,.018),(0,1.095,.018)], [(.309,.236),(.300,.234)], "302e34", 9)
    m.stone(hips,(0,1.055,.251),(.10,.068,.033),"c99c56",sides=4)
    m.stick(chest,(-.29,1.57,.18),(.21,1.12,.229),.063,.050,"41332d",5)
    m.stone(chest,(-.22,1.50,.249),(.078,.084,.032),"dfae5c",sides=5)
    m.stone(hips,(-.30,.91,.13),(.13,.14,.092),"a4774a")
    m.stone(hips,(.30,.90,-.10),(.13,.16,.10),"806344")
    for side, tag in [(-1,"L"),(1,"R")]:
        x = side*.18
        thigh = m.bone("Thigh"+tag,(x,.81,0),hips)
        shin = m.bone("Shin"+tag,(x,.45,.035),thigh)
        m.stick(thigh,(x,.82,0),(x,.44,.035),.145,.117,"46474b")
        m.stick(shin,(x,.46,.025),(x,.16,-.01),.131,.109,"483931")
        m.stick(shin,(x,.40,.024),(x,.45,.024),.145,.142,"a0714a")
        m.stone(shin,(x,.13,.074),(.147,.139,.235),"453a35")
        m.stone(shin,(x,.075,.094),(.151,.070,.24),"302e30")
        m.stone(shin,(x,.19,.167),(.113,.087,.095),"725642")
    hood(m, head, (0,1.88,.025), (.35,.36,.33), "4b6363","71827a","342e32")
    m.stone(head,(0,1.81,.292),(.135,.13,.075),"b58365",sides=6)
    m.stone(head,(0,1.88,.332),(.058,.071,.049),"d6a27d",sides=5)
    for side in [-1,1]:
        m.stick(head,(side*.057,1.925,.307),(side*.143,1.943,.291),.014,.012,"e2b673",5,.20)
    m.stick(head,(-.29,1.68,.043),(.27,1.68,.063),.128,.12,"813942")
    for side, tag in [(-1,"L"),(1,"R")]:
        arm = m.bone("Arm"+tag,(side*.34,1.49,.01),chest)
        m.stone(arm,(side*.349,1.47,0),(.18,.17,.16),"885548" if side < 0 else "626a66")
        m.stick(arm,(side*.37,1.45,.015),(side*.46,1.23,.045),.127,.09,"504b46")
        m.stick(arm,(side*.46,1.23,.045),(side*.47,1.12,.22),.114,.082,"79614a")
        hand = (side*.47,1.11,.22)
        m.stone(arm,hand,(.104,.091,.104),"402f2b")
        if side < 0:
            lantern = m.bone("Lantern",hand,arm)
            for sign in [-1,1]:
                m.stick(lantern,(-.47,1.11,.22),(-.47+sign*.09,.937,.22),.019,.018,"cb9951",5)
            m.stone(lantern,(-.47,.92,.22),(.14,.067,.14),"936744",sides=6)
            m.stone(lantern,(-.47,.766,.22),(.108,.14,.108),"ffc24c",.93,6)
            m.stone(lantern,(-.47,.622,.22),(.13,.058,.13),"b17a46",sides=6)
            for a in [0, math.pi*.66, math.pi*1.33]:
                dx, dz = math.sin(a)*.111, math.cos(a)*.111
                m.stick(lantern,(-.47+dx,.64,.22+dz),(-.47+dx,.90,.22+dz),.014,.014,"79563c",4)
        else:
            a,b=(.13,.43,-.45),(.81,1.78,.91)
            m.stick(arm,a,b,.032,.028,"83573d",7)
            m.stick(arm,(.69,1.55,.68),b,.047,.041,"c2925b",6)
            m.tube(arm,[b,(.88,1.91,1.04),(1.03,2.22,1.36)],
                   [(.044,.034),(.12,.055),(.005,.008)],"c1d9d0",4,.15)
    return m


def beast(name):
    m = Cast(name)
    heavy = name != "shade"
    boss = name == "boss"
    scale = 1.52 if boss else 1.0
    body = m.bone("Spine", (0,.88,0), "Root")
    head = m.bone("Skull", (0,.98,.60), body)
    tail = m.bone("Tail", (0,1.03,-.78), body)
    hide = "554954" if heavy else "453f54"
    plate = "75645a" if heavy else "655973"
    glow = "ffad51" if heavy else "ff4359"
    width = .63 if heavy else .39
    m.tube(body,[(0,1.06,-.94),(0,1.00,-.64),(0,.97,-.25),(0,1.04,.22),(0,.91,.63)],
           [(.15,.22),(width*.88,.42),(width*.76,.34),(width,.49),(width*.62,.30)], hide, 9)
    m.tube(head,[(0,.93,.48),(0,.91,.83),(0,.74,1.12),(0,.71,1.49)],
           [(width*.57,.30),(width*.76,.31),(width*.62,.19),(.13,.095)],plate,7)
    m.stone(head,(0,.724,1.41),(.14,.109,.125),"342e3b",sides=5)
    for side in [-1,1]:
        m.tube(head,[(side*.18,1.01,.80),(side*.29,1.20,.71),(side*.32,1.46,.55)],
               [.12,.10,.006], "a87853" if not heavy else "aa8c68",5)
        m.stick(head,(side*.116,.916,1.19),(side*.294,.985,.985),.041,.072,glow,5,.95)
        m.stick(head,(side*.23,.78,1.13),(side*.22,.606,1.18),.051,.006,"d6bba3",5)
        if heavy:
            m.tube(head,[(side*.29,.76,.99),(side*.43,.77,1.21),(side*.48,1.04,1.37)],
                   [.13,.083,.012],"c4a47c",6)
    # Four jointed legs with elbows to the rear and raised hocks on the hind pair.
    for z, fore in [(.44,True),(-.61,False)]:
        for side, suffix in [(-1,"L"),(1,"R")]:
            tag=("Fore" if fore else "Hind")+suffix
            x=width*.73*side
            hip=(x,.98,z)
            knee=(x*1.19,.49,z+(-.12 if fore else .24))
            foot=(x*1.29,.12,z+(.09 if fore else -.085))
            leg=m.bone(tag,hip,body)
            shin=m.bone(tag+"Shin",knee,leg)
            m.tube(leg,[hip,plus(times(hip,.59),times(knee,.41)),knee],
                   [.18 if heavy else .14,.207 if heavy else .145,.116 if heavy else .086],hide,6)
            m.tube(shin,[knee,(foot[0],.30,foot[2]-.09),foot],[.122,.084,.075],plate,6)
            m.stone(shin,plus(foot,(0,0,.09)),(.142 if heavy else .115,.10,.212),"463d47",sides=6)
            for toe in [-1,1]:
                a=plus(foot,(toe*.053,-.016,.20))
                m.stick(shin,a,plus(a,(0,-.028,.116)),.036,.006,"bb9e88",4)
    # The shoulders carry broken planes of bark or a sweeping mass of violet mane.
    for i in range(6):
        z=.55-i*.245
        for side in [-1,1]:
            x=side*(.17 if heavy else .14)
            top=1.54 if heavy else 1.38
            m.tube(body,[(x,1.18,z),(x*1.77,top,z-.14),
                         (x*2.01,top+(.22 if heavy else .04),z-(.30 if heavy else .51))],
                   [(.155,.18),(.139,.105),(.007,.011)],plate if i%2 else ("736174" if not heavy else "876e60"),5)
    m.tube(tail,[(0,1.06,-.77),(.13,1.02,-1.14),(.24,1.12,-1.46),(.13,1.37,-1.75),(-.02,1.43,-1.97)],
           [(.13,.17),(.15,.17),(.16,.18),(.13,.11),(.008,.012)],plate,6)
    if heavy:
        for i,(x,y,z,size) in enumerate([(.0,1.55,.19,.52),(-.27,1.45,-.07,.35),(.24,1.41,-.29,.30)]):
            m.tube(body,[(x,y-.14,z),(x,y+.054,z-.04),(x*1.23,y+size,z-.18)],
                   [.14,.16,.009],glow if i==0 else "e47e44",5,.74)
    if boss:
        for side in [-1,1]:
            m.tube(head,[(side*.28,1.09,.65),(side*.59,1.53,.60),(side*.72,1.72,.43),
                         (side*.83,2.02,.40)],[.14,.094,.066,.010],"b29385",6)
            for up in [.0,.22]:
                m.stick(head,(side*(.55+up),1.48+up,.58-up*.65),(side*(.43+up),1.81+up,.65-up),.078,.008,"efb578",5)
        m.stone(head,(0,1.045,.98),(.123,.16,.073),"f6bb69",.9,5)
    if scale != 1:
        m.positions = [times(p,scale) for p in m.positions]
        m.bones = [(n,times(p,scale),parent) for n,p,parent in m.bones]
    return m


def lancer():
    m=Cast("lancer")
    cloak=m.bone("Mantle",(0,1.06,0),"Root")
    head=m.bone("Skull",(0,1.6,0),cloak)
    arm=m.bone("Spear",(.36,1.46,0),cloak)
    m.tube(cloak,[(0,.42,0),(0,.63,-.02),(0,1.10,0),(0,1.45,0),(0,1.60,0)],
           [(.32,.25),(.49,.39),(.24,.22),(.47,.28),(.20,.18)],"514862",8)
    for side in [-1,1]:
        m.tube(cloak,[(side*.26,1.46,-.05),(side*.39,1.36,-.12),(side*.54,.64,-.23),
                      (side*.65,.30,-.37)],[.12,.19,.13,.011],"716078",5)
        m.stick(cloak,(side*.25,1.45,.19),(side*.055,1.13,.21),.035,.024,"b89e81",5)
    hood(m,head,(0,1.74,.02),(.31,.33,.28),"655875","95829b","282d40")
    for side in [-1,1]:
        m.stick(head,(side*.035,1.74,.264),(side*.148,1.79,.236),.025,.033,"63ffed",5,.94)
    m.stone(arm,(.43,1.17,.20),(.108,.09,.11),"9b96a6")
    m.stick(arm,(.12,.44,-.76),(.69,1.78,1.01),.040,.033,"689197")
    m.tube(arm,[(.65,1.68,.88),(.75,1.91,1.15),(.95,2.32,1.72)],
           [(.06,.04),(.15,.055),(.007,.009)],"69fff0",4,.93)
    m.stone(cloak,(0,1.25,.238),(.073,.101,.036),"69e9e1",.65,5)
    return m


def sac():
    m=Cast("runner")
    body=m.bone("Bladder",(0,.67,0),"Root")
    m.stone(body,(0,.82,0),(.53,.62,.54),"b95131",.26,8)
    for j in range(8):
        a=math.tau*j/8
        x,z=math.sin(a),math.cos(a)
        m.tube(body,[(x*.17,.32,z*.17),(x*.47,.61,z*.47),(x*.50,.92,z*.50),
                     (x*.34,1.26,z*.34),(x*.13,1.38,z*.13)],
               [.089,.097,.076,.081,.043],"533c46",5)
        if j%2==0:
            m.stone(body,(x*.50,.80,z*.50),(.105,.18,.10),"ffb446",.85,5)
    m.tube(body,[(0,1.29,0),(.04,1.47,-.05),(.14,1.60,-.16)],[.17,.095,.038],"64515a",6)
    m.stone(body,(.14,1.62,-.16),(.085,.104,.084),"ffd16b",.95,5)
    for side,tag in [(-1,"L"),(1,"R")]:
        leg=m.bone("Claw"+tag,(side*.29,.51,.02),body)
        for z in [-.20,.20]:
            m.tube(leg,[(side*.30,.55,z),(side*.52,.33,z-.04),(side*.55,.14,z+.04),
                        (side*.60,.055,z+.20)],[.10,.086,.054,.012],"534654",5)
    return m


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for actor in [keeper(), beast("shade"), beast("brute"), lancer(), sac(), beast("boss")]:
        actor.save()
