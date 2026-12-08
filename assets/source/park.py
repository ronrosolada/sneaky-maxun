"""Modular park illustration. All path mouths are 36 px wide, centered at 32."""
import random
from vector import contact, defs, e, g, linear_gradient, p, r


def grass(index):
    rng = random.Random(70+index)
    art = r(0,0,64,64,0,'grass_base')
    for _ in range(17):
        x,y = rng.randrange(6,58),rng.randrange(7,58)
        if rng.random()<.35:
            art += p(f'M{x} {y} q-1 -3 -3 -4 M{x} {y} q1 -3 4 -5','none','grass_light',1.2,.55)
        else:
            art += e(x,y,rng.choice([.7,1,1.7]),.75,rng.choice(['grass_deep','grass_light','#A3CF65']),o=.38)
    return art


def path(kind, variant=0):
    roads = {'straight_h':'M-30 32 H94','straight_v':'M32 -30 V94',
             'corner_ne':'M32 -30 V12 Q32 32 52 32 H94',
             't_end':'M-30 32 H94 M32 32 V94', 'end':'M32 -30 V36',
             'cross':'M-30 32 H94 M32 -30 V94'}
    d = roads[kind]
    art = p(d,'none','#986E46',38)+p(d,'none','dirt_base',36)+p(d,'none','dirt_light',28)
    coords = [(24,19),(28,28),(36,38),(42,27),(47,35)] if kind=='corner_ne' else [(9,31),(22,23),(28,37),(38,31),(49,41)]
    if kind in ('straight_v','end'):
        coords = [(y,x) for x,y in coords if kind!='end' or x<46]
    # One tile stamped every 48 px repeats its stones down the whole track, so the
    # straight run ships scatter variants: same band edges, different stones.
    if variant and kind == 'straight_h':
        coords = [(x + ((variant * 5 + j * 3) % 7) - 3, y + ((variant * 4 + j * 5) % 5) - 2)
                  for j, (x, y) in enumerate(coords)]
        coords = coords[:4] if variant == 1 else coords[1:]
    for j,(x,y) in enumerate(coords):
        art += e(x,y,1.3+(j%2)*.7,.75,'#9B6D40',o=.42)
        art += e(x+2,y-3,1.15,.65,'#E3B97A',o=.45)
    return art


def fence(kind):
    art = ''
    if kind in ('h','corner'):
        extent = 84 if kind=='h' else 32
        for y in (29,44):
            art += r(-20,y,extent+20,8,1,'#644531')+r(-20,y,extent+20,3,0,'#BB8956')
            # V2b #12: a 2px underside shadow gives each rail depth so the run stops
            # reading as a flat placeholder strip. Uniform across the width, so the
            # EW tile ports stay continuous.
            art += r(-20,y+6,extent+20,2,0,'#4E392A')
    if kind in ('v','corner'):
        top = -20 if kind=='v' else 35
        art += r(24,top,15,86-top,0,'#694832')+r(25,top,4,86-top,0,'#AC7851')
        art += r(35,top,3,86-top,0,'#855838')
    # V2b #12: 'h' segments carried the post cap with nothing below it, so the post
    # floated over the rails. A short stub grounds it; it stops at row 62 so the
    # blank-S-edge tile contract (row 63 fully transparent) still holds, and the
    # interior x26-38 span keeps the EW ports clear for seamless horizontal tiling.
    if kind=='h':
        art += r(26,56,12,7,0,'#634631')
    art += p('M25 22 L31 18 L39 21 L39 54 L32 58 L25 55Z','#634631')
    art += p('M25 22 L31 24 L31 55 L25 54Z','#A8784A')+p('M25 22 L31 18 L39 21 L32 25Z','#D5A66D')
    art += p('M34 32 v12','none','#956441',1.5)+e(34,34,1.1,1.1,'#4E392A')
    return art


def leaf(x,y,angle=0,s: float=1,c='#9ACF58',o: float=1):
    return g(f'translate({x} {y}) rotate({angle}) scale({s})',p('M-6 2 Q-4 -5 6 -4 Q5 3 -2 4Z',c,o=o))


def canopy(kind):
    # A single light direction across the canopy reads as volume; flat fills per
    # layer read as paper cut-outs. Upper-left light, lower-right shade.
    lit = defs(linear_gradient('canopy_lit',[(0,'#78AE54',1),(1,'#4B8944',1)]),
               linear_gradient('canopy_warm',[(0,'#6FA24C',1),(1,'#437F3C',1)]))
    if kind.startswith('tree_large'):
        idx = {'tree_large':0, 'tree_large_b':1, 'tree_large_c':2}.get(kind, 0)
        art = lit + p('M78 105 Q84 130 78 156 L65 168 Q67 173 78 170 L92 164 L101 175 Q111 180 116 170 L110 156 L114 107Z','#674A34')
        art += p('M86 103 L100 98 Q95 146 100 163 Q89 169 82 165 Q92 151 86 103Z','#B28253')
        art += p('M89 143 Q96 135 93 118 M99 160 l4 7','none','#805437',2.4)
        # Each variant keeps one light direction (upper-left lit, lower-right
        # shade) and the same 192 px cell, so a park of them reads as one drawn
        # style while the individual crowns stop being the same silhouette.
        layers = [
            [('M23 83 Q10 64 25 52 Q20 35 43 28 Q48 13 72 20 Q93 7 111 23 Q133 12 151 34 Q175 34 171 56 Q192 68 176 93 Q178 113 150 117 Q130 137 108 126 Q83 140 64 123 Q41 128 34 107 Q16 105 23 83Z','#335935'),
             ('M22 76 Q13 59 30 50 Q25 35 46 30 Q50 16 73 23 Q89 10 111 26 Q135 17 149 37 Q170 34 169 58 Q187 64 177 81 Q169 97 149 98 Q135 117 112 105 Q91 122 73 108 Q51 121 39 99 Q17 97 22 76Z','#428741'),
             ('M28 58 Q34 44 49 44 Q51 25 75 27 Q87 18 105 29 Q105 41 121 44 Q123 59 109 64 Q99 79 82 69 Q70 82 53 72 Q34 79 28 66Z','url(#canopy_lit)'),
             ('M104 70 Q113 57 130 59 Q143 45 157 59 Q170 65 162 80 Q154 91 138 86 Q128 104 111 91Z','url(#canopy_warm)')],
            [('M26 86 Q8 72 22 54 Q16 33 42 26 Q54 10 78 22 Q101 6 118 26 Q143 18 158 40 Q186 44 176 66 Q196 84 174 100 Q170 122 142 118 Q122 135 100 122 Q74 132 56 116 Q30 118 26 96Z','#335935'),
             ('M25 79 Q15 66 29 52 Q25 36 46 30 Q56 17 78 26 Q97 12 116 30 Q139 24 154 44 Q176 46 168 66 Q184 80 166 92 Q160 110 138 106 Q120 121 100 110 Q77 119 61 105 Q38 106 31 90Z','#428741'),
             ('M30 62 Q36 47 53 47 Q56 28 79 30 Q92 20 110 32 Q112 45 128 48 Q132 63 116 68 Q105 83 87 73 Q74 86 56 76 Q37 83 30 62Z','url(#canopy_lit)'),
             ('M110 74 Q120 61 137 63 Q150 50 164 64 Q177 71 168 86 Q159 96 143 91 Q132 108 116 95Z','url(#canopy_warm)')],
            [('M24 88 Q12 68 28 56 Q24 36 46 32 Q50 12 76 22 Q96 4 114 22 Q139 14 152 38 Q177 42 170 64 Q190 78 172 96 Q172 118 146 116 Q124 134 104 120 Q78 132 60 116 Q32 116 24 88Z','#335935'),
             ('M26 80 Q16 64 32 54 Q28 38 48 34 Q54 20 76 28 Q94 14 112 28 Q134 24 146 44 Q168 48 162 66 Q178 80 162 92 Q158 110 136 106 Q118 120 100 108 Q76 120 62 104 Q40 104 32 86Z','#428741'),
             ('M32 60 Q38 46 54 46 Q60 28 80 32 Q98 22 112 36 Q120 50 110 62 Q104 78 86 72 Q70 84 54 74 Q38 80 32 60Z','url(#canopy_lit)'),
             ('M96 78 Q104 64 120 66 Q132 54 146 66 Q158 76 148 88 Q138 98 122 92 Q110 106 96 78Z','url(#canopy_warm)')],
        ]
        for d, f in layers[idx]:
            art += p(d, f)
        points=[[(48,53,-20),(57,57,32),(67,38,-44),(93,47,28),(128,44,10),(144,70,-25),(126,78,29),(78,91,-16),(53,91,36)],
                [(44,58,18),(60,44,-30),(74,40,-52),(98,50,22),(132,48,-8),(150,74,26),(120,84,-18),(70,96,30),(50,96,-38)],
                [(50,56,-26),(64,38,34),(84,44,-48),(104,40,16),(134,54,-22),(152,78,32),(118,86,-40),(72,92,24),(46,84,38)]][idx]
    else:
        art = lit + p('M10 79 Q6 61 24 52 Q22 39 44 36 Q51 19 73 30 Q89 18 105 39 Q125 40 126 59 Q143 70 132 86 Q123 103 104 101 Q85 111 70 104 Q45 112 29 100 Q10 99 10 79Z','grass_deep')
        art += p('M11 75 Q10 61 28 53 Q26 40 48 39 Q58 24 75 32 Q91 23 104 42 Q125 45 125 63 Q140 71 129 83 Q118 94 100 91 Q86 102 69 94 Q43 103 33 89 Q15 91 11 75Z','#4F913F')
        art += p('M20 67 Q26 57 39 57 Q39 44 55 43 Q68 33 80 44 Q99 38 105 55 Q120 55 125 68 Q116 78 101 72 Q86 83 72 75 Q57 85 46 73 Q30 80 20 67Z','url(#canopy_lit)')
        points=[(39,57,32),(52,48,-35),(63,62,37),(87,51,0),(100,64,-42),(115,75,12),(38,82,35),(79,86,-12)]
    for j,(x,y,a) in enumerate(points):
        art += leaf(x,y,a,.76 if j%2 else 1.05,'#89BE53' if kind=='bush_large' else '#9ACF58')
        if j%3==0:
            art += leaf(x+7,y+2,a+38,.62,'#85B94C',o=.65)
    return art


def rock():
    return (p('M8 45 Q6 38 15 29 L24 18 Q30 13 42 17 L53 23 Q61 33 58 45 Q49 56 23 53 Q12 52 8 45Z','#62674D')+
            p('M8 42 Q8 36 16 28 L24 18 Q30 13 42 17 L53 23 Q56 28 55 34 L45 39 Q27 43 17 46Z','#ABAC88')+
            p('M15 36 L25 22 Q33 18 41 21 L34 25 L29 31Z','#C9C7A1')+p('M42 39 l4 8 M48 27 l-6 4','none','#83876A',1.8)+
            p('M11 44 Q19 41 25 47 Q30 43 36 50 Q21 55 11 49Z','#678348'))


def flowers():
    art=''
    for x,y,h,t in [(15,29,20,'#F4BD65'),(28,17,34,'paper'),(42,25,26,'#EEA98C'),(52,37,19,'paper'),(23,40,17,'paper')]:
        art += p(f'M{x+h/6} 56 Q{x+6} {y+10} {x} {y}','none','#456839',2.5)+leaf(x+1,y+12,15,.75)
        art += ''.join(e(x+dx,y+dy,3.5,3.5,t) for dx,dy in [(-4,0),(0,-4),(4,0),(0,4)]) + e(x,y,2.6,2.6,'amber')
    return art


def wood_ring():
    # V2b #12: a dark pith anchors the growth rings so the cut end reads as clear
    # end grain instead of a pale bullseye (shared by the log and the stump).
    return e(34,24,23,11,'#D6A86A')+e(34,24,17,7,'#BE8955','none')+e(34,24,14,5,'#D9AD73')+e(34,24,7,2.8,'#BA8852')+e(34,24,3.2,1.5,'#4E392A')+p('M22 30 l7 -6','none','#9B6947',1.7)


def stump():
    return (p('M11 25 Q34 18 57 25 L55 45 L64 52 L54 53 L46 50 Q34 60 24 51 L15 55 L5 53 L13 45Z','bark')+
            p('M14 30 L23 33 L20 50 L11 52 L15 44Z','#AC7951')+p('M31 34 v15 M44 33 l-2 15','none','#65452F',2.5)+wood_ring())


def log():
    # V2b #12: thin secondary grain breaks up the flat bark fill so the log reads
    # as bark rather than a plain plank; the wood_ring pith sharpens the cut end.
    return (p('M23 48 Q10 35 24 20 L97 13 Q111 12 126 23 L126 46 L74 58 L38 55Z','bark')+
            p('M21 28 L98 17 Q112 15 120 23 L111 27 L33 37Z','#B78455')+
            p('M38 41 Q75 39 104 30 M49 48 l43 -10','none','#614934',3)+
            p('M28 31 Q56 25 85 20 M35 45 Q67 41 99 33 M60 51 l30 -7','none','#614934',1.5)+
            g('translate(110 34) rotate(12) scale(.67 1.29) translate(-34 -24)',wood_ring())+leaf(62,32,-18,1.3))


def slat(x,y,w,h):
    return r(x,y,w,h,2,'#9D6844')+r(x,y,w, h-4,2,'#CE965F')+p(f'M{x+7} {y+3} h{w-14}','none','#E4B07C',1.4)


def table(bench=False):
    art = ''
    if bench:
        art += p('M17 35 L15 78 M107 34 l3 42 M25 65 l-2 22 M101 64 l3 22','none','#594A3A',6)
        for y in [24,35,58,68]: art += slat(11,y,106,10)
        for x in (20,108): art += e(x,40,1.5,1.5,'#62442F')
        return art
    art += p('M35 75 L22 103 M61 74 l13 29 M132 74 l-12 29 M154 73 l15 29','none','#624630',8)
    art += p('M44 54 L32 85 M67 54 l12 31 M124 54 l-10 31 M146 54 l14 31','none','#805537',8)
    art += slat(20,63,152,12)+slat(20,76,152,11)
    art += r(28,31,136,29,3,'#825337')
    for y in (27,36,45): art += slat(28,y,136,10)
    for x in (36,156): art += e(x,32,1.4,1.4,'#785337')+e(x,50,1.4,1.4,'#785337')
    return art


def basket():
    art = p('M14 28 Q31 4 50 28','none','#785335',6)+p('M14 26 Q31 5 49 26','none','#CF9D59',2.4)
    art += p('M7 29 Q32 23 57 29 L52 53 Q47 58 31 58 Q14 58 11 52Z','#966039')
    art += p('M8 31 Q30 32 53 30 L47 51 Q28 56 14 51Z','#BF894E')
    for y in (38,44,50):
        art += p(f'M14 {y} Q31 {y+5} 49 {y}','none','#E0A961',2)
        for x in range(18+(y%4),49,9): art += r(x,y-1,3,3,1,'#865335')
    return art + e(32,30,26,8,'#A76D3B')+e(32,28,26,6,'#E5B577')+p('M31 24 l2 8 M13 28 q13 -5 32 -3','none','#97643D',1.8)


def cooler():
    return (r(8,22,48,34,6,'#508E86')+r(11,27,43,20,4,'#87BEB2')+r(6,18,52,13,4,'#E0CA9A')+r(6,16,51,9,4,'paper')+
            p('M24 16 q0 -8 8 -8 t8 8','none','#585B43',3)+r(28,25,8,10,2,'#D6D8AB')+r(30,30,4,2,1,'#687257'))


def radio():
    art = p('M44 21 l9 -17','none','#606148',2)+p('M19 22 v-5 q0 -2 3 -2 h16 q3 0 3 2 v5','none','#595A45',3)
    art += r(7,21,50,33,6,'#4E503B')+r(8,21,48,27,5,'#7A8054')+r(13,27,23,15,4,'#414A36')
    for y in (30,34,38): art += p(f'M17 {y} h15','none','#8D946B',1.3)
    return art + r(41,29,12,5,1,'sky')+e(46,39,3.3,3.3,'amber')+e(52,39,1.4,1.4,'cream')


def lamp():
    return (r(27,48,10,112,4,'#4E5741')+r(29,48,3,105,1,'#7C875C')+r(21,151,22,17,4,'#46503B')+e(32,151,11,3,'#929C69')+
            p('M17 29 H47 L43 51 Q32 56 21 51Z','#D49843','#4A5138',3)+p('M22 29 h9 v24 l-8 -2Z','#FFE099')+
            p('M13 30 Q15 21 30 17 V10 Q32 7 34 10 V17 Q48 21 51 30 Q34 34 13 30Z','#505D41')+
            p('M20 26 Q29 20 36 21','none','#8E9D68',2.5)+p('M32 32 v20','none','#675B3E',2.3))


def sign():
    return (r(56,58,15,59,3,'#6A4733')+r(57,57,6,58,2,'#AA7A51')+
            p('M23 37 Q28 29 45 27 L106 27 L121 49 L106 71 L23 71 Q16 68 16 61 V44Z','#785034')+
            p('M20 41 Q28 33 44 31 L104 31 L117 46 L104 65 H22 Q19 64 19 60Z','#C58C54')+
            p('M25 40 Q41 34 95 35 M30 61 h64','none','#DFAC72',2)+p('M42 56 L55 38 L67 55 L77 43 L90 56Z','#527742')+
            p('M51 44 L55 38 L60 45 L56 44 L54 46Z','cream')+e(28,49,2,2,'#745239')+e(104,47,2,2,'#745239'))


def gate(open_state=False):
    art = p('M21 152 L50 117 H145 L171 153 Q94 170 21 152Z','#E2A34A',o=.42)
    art += p('M28 151 L52 123 H142 L164 151 Q90 163 28 151Z','#F7CC7E',o=.4)
    for x in (32,147):
        art += r(x,48,14,104,3,'#775035')+r(x+1,51,5,98,1,'#BA8752')+r(x-4,137,22,17,4,'#8A7150')
        art += p(f'M{x-3} 58 l2 -13 9 -7 9 7 v13Z','#95613A')
        art += r(x-4,69,22,15,4,'#84613D')+r(x,71,14,9,3,'#F8C66C')+e(x+4,74,2,2,'paper')
    art += p('M37 57 Q51 20 96 22 Q144 20 156 57 L143 60 Q132 35 96 35 Q62 35 51 60Z','#885B39')
    art += p('M39 50 Q58 20 96 22 Q139 22 154 48 L146 52 Q129 29 96 29 Q66 28 47 52Z','#C39055')
    art += r(72,33,48,29,7,'#684A33')+r(74,32,44,25,6,'amber')
    art += p('M84 45 h20 M97 38 l8 7 -8 7','none','#584429',3.5)
    # The two leaves swing flat back against their posts when the gate is open,
    # so an open park exit looks open instead of looking like the same fence.
    # A closed gate has to look closed: the leaves meet in the middle. At 22 px
    # each they left a 62 px gap, so the "open" pose had nothing to change.
    for x,dx in [(43,43),(149,-43)]:
        if open_state:
            # Swung right back against its post: thin, near-vertical, no longer
            # crossing the path.
            art += p(f'M{x} 95 l{6 if dx>0 else -6} 5 v38 l{-6 if dx>0 else 6} -4Z','#865B39')
        else:
            art += p(f'M{x} 95 l{dx} 11 v36 l{-dx} -8Z','#865B39')+p(f'M{x} 97 l{dx} 10 M{x} 120 l{dx} 10','none','#C18D56',4)
    if not open_state:
        # Shut is a silhouette question, not a geometry puzzle: one bar across
        # the opening with a latch reads as "locked" at 40 px, where two 20 px
        # leaves meeting in the middle just read as more fence.
        art += p('M28 111 h136','none','#7A4E33',10)+p('M28 111 h136','none','#A9723F',4)
        art += e(96,111,7.5,7.5,'#D9A94E')+e(96,111,3.2,3.2,'#6B4526')
    return art


ENV = {'tree_large':(192,192,175,canopy('tree_large')), 'tree_large_b':(192,192,175,canopy('tree_large_b')),
       'tree_large_c':(192,192,175,canopy('tree_large_c')),
       'bush_large':(144,128,104,canopy('bush_large')),
       'rock_01':(64,64,52,rock()),'flowers_01':(64,64,56,flowers()),'stump':(72,64,54,stump()),
       'log':(128,72,57,log()),'picnic_table':(192,128,106,table()),'basket':(64,64,57,basket()),
       'cooler':(64,64,55,cooler()),'radio':(64,64,53,radio()),'bench':(128,96,86,table(True)),
       'lamp_post':(64,192,167,lamp()),'park_sign':(128,128,116,sign()),'exit_gate':(192,176,153,gate()),'exit_gate_open':(192,176,153,gate(True))}


def scenery(name, x, y, scale: float=1, shadow=True):
    w,h,ay,art = ENV[name]
    rw = 32 if name.startswith('tree_large') else min(w*.48,75)
    shade = contact(w/2,ay-2,rw,min(w*.11,13)) if shadow else ''
    return g(f'translate({x} {y}) scale({scale}) translate({-w/2} {-ay})', shade+art)


def verge_tuft(variant=0):
    """Grass clump that leans over a path edge. Anchored at its base, 48x32."""
    art = ''
    for i in range(8):
        bx = 9 + i * 4 + ((variant * 5 + i * 3) % 3)
        hgt = 10 + ((variant * 7 + i * 5) % 10)
        lean = ((variant * 11 + i * 7) % 9) - 4
        art += p(f'M{bx} 30 q{lean} {-hgt//2} {lean*2} {-hgt}', 'none',
                 'grass_deep' if i % 3 else 'grass_light', 1.6 + (i % 2) * 0.5, 0.92)
    return art
