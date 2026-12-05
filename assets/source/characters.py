"""Original registered character rigs; 160 px cells, ground at y=150."""
from vector import e, g, p, r

ROWS = ['down','left','right','up']

def maxun(face, pose='idle', i=0):
    stride = {'idle':[0,0], 'walk':[-8,-5,0,8,5,0], 'sneak':[-4,0,4,0]}[pose][i]
    bob = {'idle':[0,1], 'walk':[0,1,0,-1,1,0], 'sneak':[6,7,6,7]}[pose][i]
    swing_foot = {'walk':{2:-1,5:1}, 'sneak':{1:-1,3:1}}.get(pose,{}).get(i,0)
    side = {'left':-1,'right':1}.get(face,0)
    back = face == 'up'
    fur, dark, lit, sole = 'fur','#54392D','fur_light','#402F29'
    out = ''
    for k in (-1,1):
        x = 80+k*(14 if side else 19)+k*stride*(1 if side else .38)
        y = 149-min(4,max(0,k*stride*.66))-(3 if swing_foot==k else 0)
        out += e(x+side*4,y-6,16 if side else 14,7,sole)+e(x+side*5,y-8,14 if side else 12,5,fur)
        if not back:
            out += p(f'M{x+side*6-6} {y-10} q2 -2 6 -2','none',lit,2)
    body = p('M55 91 Q80 78 108 94 Q119 109 111 124 L115 131 L104 130 Q101 144 79 144 Q60 144 52 134 L43 134 L48 125 Q44 106 55 91Z',dark)
    body += p('M57 95 Q77 85 101 95 Q110 108 102 126 Q92 139 69 135 Q53 130 54 114Z',fur)
    body += p('M62 109 Q69 114 75 110 M80 120 Q85 123 92 117','none',lit,2.5,.8)
    for k in (-1,1):
        x = 80 + k*(31 if not side else 19) + k*stride*.8 + side*(6 if pose=='sneak' else 0)
        dy = -5 if pose=='sneak' else k*stride*.43
        arm = p(f'M{x-7} 98 Q{x+5} 93 {x+9} 103 Q{x+15} 118 {x+8} 126 Q{x+4} 131 {x-4} 127 L{x-9} 130 L{x-9} 123 Q{x-17} 111 {x-7} 98Z',dark)
        arm += p(f'M{x-5} 100 Q{x-13} 107 {x-9} 116 Q{x-7} 120 {x-3} 119 Q{x-7} 111 {x-2} 104Z',lit)
        arm = g(f'translate(0 {dy})',arm)
        body = body+arm if k==1 or not side else arm+body
    out += g(f'translate(0 {bob*.46})',body)
    head = p('M40 68 Q39 54 53 53 L50 48 Q61 48 66 45 L63 41 Q74 42 82 46 Q103 41 117 57 L126 60 L121 66 Q130 75 126 88 L132 91 L122 94 L125 101 L114 100 Q100 115 76 113 Q54 113 43 103 L35 105 L37 97 L29 95 L36 88 Q29 80 34 72Z',fur)
    head += p('M39 69 Q43 58 58 55 L56 51 Q70 53 76 49 Q96 46 109 57 Q96 54 86 59 Q65 57 55 74 Q46 82 36 82Z',lit)
    head += p('M42 98 Q54 103 68 103 Q100 112 124 89 L132 91 L122 94 L125 101 L114 100 Q99 115 76 113 Q54 113 43 103 L35 105 L37 97Z',dark)
    if back:
        head += p('M53 72 q8 1 12 -7 M54 83 q11 3 18 -5 M77 92 q11 3 21 -6 M100 71 q7 1 12 -4','none',lit,3)
    else:
        cheek = p('M51 81 Q53 68 66 67 Q76 66 81 74 Q91 66 102 72 Q112 77 112 90 Q113 102 100 106 Q77 113 58 101 Q49 96 51 81Z','#DFAC78')
        cheek += p('M54 81 Q60 70 70 71 Q77 71 81 77 Q91 71 101 76 Q105 77 107 81 Q91 77 82 85 Q67 79 54 87Z','cream')
        cheek += e(83,95,17,9,'#F3C696')+e(83+side*4,91,6,3.7,'#684435')
        cheek += p(f'M{82+side*4} 96 q5 4 10 -1','none','#784D3A',1.8)
        cheek += e(59,92,4,2.5,'#C5765B',o=.65)
        cheek += p('M62 78 q3 -3 7 -3 M94 76 q4 0 7 3','none','#976746',1.8)
        for x in ([68,95] if not side else ([65,91] if side==1 else [74,97])):
            if side and (x==65 or x==97):
                cheek += e(x,83,2.05,3,'ink')
            else:
                cheek += e(x,83,2.8,3.7,'ink')+e(x+.4+side,82,0.85,.85,'paper')
        head += g(f'translate({side*17} {2 if pose=="sneak" else 0}) scale({.98 if side else 1} 1)',cheek)
    sx = {'up':-8,'right':6,'left':-4,'down':0}[face]
    head += g(f'translate({sx} 3)',p('M77 52 Q80 41 89 34','none','#36552F',3.8)+p('M83 43 Q82 31 105 28 Q105 42 89 46Z','#456B36')+p('M85 42 Q91 32 104 29 Q102 39 89 43Z','#9FC556')+p('M86 43 Q92 37 99 34','none','#E0E278',1.7))
    return out + g(f'translate({side*(4 if pose=="sneak" else 0)} {bob})',head)

def ranger(face, pose='walk', i=0):
    side = {'left':-1,'right':1}.get(face,0)
    back = face=='up'
    stride = [-7,0,7,0][i] if pose=='walk' else 0
    bob = [0,-1,0,-1][i] if pose=='walk' else -i
    lean = side*3 if pose=='alert' else 0
    out = ''
    for k in (-1,1):
        x = 80+k*(13 if side else 17)+k*stride*(1 if side else .35)
        lift = pose=='walk' and ((i==1 and k==-1) or (i==3 and k==1))
        y = 149-min(4,max(0,k*stride*.6))-(3 if lift else 0)
        out += r(x-9,y-27,18,23,5,'#4E5838')
        out += r(x-13+side*3,y-14,25,15,5,'#49392D')+p(f'M{x-8+side*3} {y-8} h10','none','#785C44',2)
    body = p('M56 87 Q79 80 104 87 Q115 94 114 111 L109 128 Q82 137 51 128 L46 107 Q45 95 56 87Z','#52613C')
    body += p('M57 88 Q77 84 103 90 Q109 102 105 121 Q81 128 56 121Z','#778353')
    body += p('M52 121 Q80 128 109 121 L108 127 Q80 135 52 127Z','#554333')
    if not back:
        cx = 80+side*16
        body += p(f'M{cx-14} 91 l9 13 6 -7 6 7 9 -13','none','#ABB17B',3)
        body += p(f'M{cx-7} 98 l7 -4 7 4 -4 6 -3 10 -4 -10Z','#95CAC0','#557566',1.3)
        body += p(f'M{cx} 102 v20','none','#54633F',2)+r(cx-4,122,8,6,2,'#B89958')
        bx = {'down':95,'left':68,'right':100}[face]
        body += e(bx,109,5.2,5.2,'#574A33')+e(bx,108,4.1,4.1,'amber')+e(bx-1,107,1.4,1.4,'cream')
        if not side:
            body += p('M60 106 h11 v7 q-5 4 -11 0Z','#626F46')
    else:
        body += p('M60 96 Q80 103 100 96 M80 103 v15','none','#9AA26B',2.5)
    for k in (-1,1):
        x=80+k*(33 if not side else 24)+k*stride*.45
        dy=k*stride*.55- (6 if pose=='alert' and k==1 else 0)
        arm = p(f'M{x-7} 92 Q{x+3} 89 {x+7} 96 Q{x+11} 104 {x+9} 114 L{x-9} 113 Q{x-13} 101 {x-7} 92Z','#65744C')
        arm += p(f'M{x-7} 100 Q{x-5} 94 {x+1} 95','none','#A0AA73',2.8)
        arm += e(x,118,8,7,'#CF936B')+e(x-2,116,5,4,'#EAB286')
        arm = g(f'translate(0 {dy})',arm)
        body = arm+body if side and k==-1 else body+arm
    head = ''
    if not back:
        x = 80+side*12
        head += e(x,77,27 if not side else 24,22,'#CC9168')+e(x-2,74,24 if not side else 21,19,'#EDB98D')
        head += e(x+side*10,82,6,4.3,'#CF885F')
        for ex in ([x-11,x+11] if not side else [x+side*11]):
            head += e(ex,77,2.6,3.3,'ink')+p(f'M{ex-4} 72 q4 -3 8 -1','none','#70513B',2)
        head += g(f'translate({side*15} 0)',p('M80 85 Q73 81 68 86 Q64 92 60 89 Q64 98 74 94 L80 91 Q90 99 98 91 Q95 94 91 87 Q87 82 80 85Z','#684A36')+p('M77 96 q4 2 7 -1','none','#955739',1.8))
    else:
        head += e(80,78,26,19,'#805E43')+e(80,91,13,5,'#D39C72')
    # Crown sits on a low ellipse; brim is visibly wider than the head.
    head += e(80,67,40 if not side else 36,12,'#645337')+e(79,63,39 if not side else 35,12,'#A38F58')
    head += p('M57 62 L61 47 Q65 39 79 39 Q95 39 101 47 L106 61 Q93 69 77 68 Q64 67 57 62Z','#9D8A54')
    head += p('M61 49 Q65 39 79 39 Q90 39 98 45 Q87 50 78 47 Q69 47 64 53Z','#C5AF72')
    head += p('M58 57 Q78 64 104 56 L106 62 Q82 72 57 63Z','#61533B')
    if not back:
        head += e(80+side*13,61,4,3.2,'amber')
    else:
        body += p('M68 96 q12 6 24 0 l-5 9 -7 -3 -7 3Z','#95CAC0','#557566',1.3)
    if pose=='alert' and not side:
        head = g(f'translate(0 {1+i})',head)
    return out+g(f'translate({lean} {bob})',body+head)
