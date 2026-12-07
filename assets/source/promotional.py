"""Title-free original promotional illustration using the pack's vector language."""
import random
from characters import maxun, ranger
from items import acorn, picnic_basket
from park import leaf, scenery
from vector import contact, defs, e, g, linear_gradient, p, r


LIGHT = '''<defs>
<radialGradient id="clearing" cx=".35" cy=".29" r=".85"><stop stop-color="#B7DB75"/><stop offset=".52" stop-color="#76B955"/><stop offset="1" stop-color="#3F7742"/></radialGradient>
<radialGradient id="beam"><stop stop-color="#FBEB9C" stop-opacity=".54"/><stop offset="1" stop-color="#FFF2BD" stop-opacity="0"/></radialGradient>
<linearGradient id="trail" x2=".7" y2="1"><stop stop-color="#D4A96D"/><stop offset="1" stop-color="#EDD196"/></linearGradient>
</defs>'''


def sparks(x,y,s,c='paper'):
    return g(f'translate({x} {y}) scale({s})',p('M0 -20 Q3 -4 17 0 Q3 3 0 20 Q-3 3 -17 0 Q-3 -4 0 -20Z',c))


def acorn_at(x,y,s,a):
    return g(f'translate({x} {y}) rotate({a}) scale({s}) translate(-32 -32)',acorn())


def actor(art,x,y,s):
    return g(f'translate({x} {y}) scale({s}) translate(-80 -150)',contact(80,151,45,13,.33)+art)


def app_icon():
    art = LIGHT+r(0,0,1024,1024,0,'url(#clearing)')
    art += e(473,410,421,382,'#C0DC78',o=.44)+e(462,401,352,342,'#AFCB63',o=.66)
    art += p('M0 690 Q235 626 426 758 Q635 906 1024 830 V1024 H0Z','#528F46')
    art += p('M0 808 C268 744 419 956 665 1008 L0 1024Z','#759A48')
    for x,y,a,s in [(87,264,55,11),(922,255,-28,9),(84,793,-11,11),(948,772,-59,12),(262,882,-24,9),(770,930,22,8)]:
        art += leaf(x,y,a,s,'#78A952')
    art += actor(maxun('down'),507,807,6.2)
    art += acorn_at(764,720,3.24,16)+sparks(848,613,1.8)+sparks(804,562,.8,'#FADD9D')
    return art


def key_art():
    art = LIGHT+r(0,0,1920,1080,0,'url(#clearing)')
    art += p('M0 270 Q340 108 632 207 T1210 154 Q1520 86 1920 229 L1920 0 H0Z','#649B4C',o=.52)
    art += p('M0 89 Q358 253 711 135 T1320 79 Q1670 229 1920 109 V0H0Z','#3E7943',o=.48)
    art += p('M-150 963 C1470 966 793 653 1396 590 C1858 538 1832 400 1642 306','none','#AD7E4D',229)
    art += p('M-150 949 C1470 956 793 640 1396 580 C1858 528 1832 391 1642 299','none','url(#trail)',201)
    art += p('M545 909 Q826 887 927 822 M1162 652 Q1204 622 1313 608 M1616 504 q63 -23 85 -49','none','#F6DD9D',6,.58)
    art += e(627,232,1062,650,'url(#beam)')
    rng = random.Random(2026)
    for _ in range(260):
        x,y=rng.randrange(1920),rng.randrange(85,1050)
        # Sparse ambient stipple; a fleck may also read as gravel on the trail.
        art += e(x,y,rng.choice([1.3,2.2,3.2]),rng.choice([.8,1.2,1.7]),rng.choice(['#F9E6A8','#527C40','#E2AB66']),o=.22)
    for name,x,y,s in [('tree_large',274,470,2.55),('tree_large',1550,249,1.4),('tree_large',1856,536,2.55),('tree_large',1062,254,1.15),
                        ('exit_gate',1622,343,1.18),('lamp_post',1762,416,1.2),('park_sign',1239,413,.92),('bench',775,435,1.3),
                        ('bush_large',45,526,2.3),('bush_large',1217,487,1.42),('bush_large',1535,498,1.2),('bush_large',334,497,1.34),
                        ('rock_01',879,482,1.2),('flowers_01',1110,395,.88),('flowers_01',385,599,1.2),('flowers_01',1468,754,1.4),
                        ('picnic_table',1497,866,2.25),('basket',1494,755,1.4),('cooler',1613,873,1.4),('bush_large',1919,962,2.9)]:
        art += scenery(name,x,y,s)
    art += p('M1202 589 L1444 500 Q1512 540 1547 633 L1514 674Z','#F5DA82',o=.32)
    art += actor(ranger('right','walk',2),1214,629,2.25)
    art += scenery('stump',200,932,1.6)+scenery('bush_large',131,899,2.7)
    art += actor(maxun('right','sneak',2),666,880,4.05)
    art += g('translate(890 823) rotate(9) scale(2.02) translate(-32 -57)',contact(32,56,31,9)+picnic_basket())
    art += acorn_at(860,698,1.53,13)+sparks(931,683,1.2)+sparks(827,646,.62,'#F8DD97')
    art += scenery('flowers_01',272,1039,2.1)+scenery('rock_01',1244,1033,1.6)
    for x,y,a,s in [(10,1032,-16,11),(55,1061,-43,9),(1833,1025,-55,8),(1885,995,-28,10),(187,27,30,7),(82,56,29,8),(1765,29,-18,9),(1912,62,-34,13)]:
        art += leaf(x,y,a,s,'#528D48')
    return art

# Hand-drawn sign lettering, not typeset or traced. Explicit placement gives
# the two lines a gentle arc; every letter has the same nominal cap height.
HUB_LETTERS = {
    'S': 'M67 12 C53 -1 16 0 13 22 C10 36 26 39 42 42 C58 46 72 50 68 64 C64 85 28 87 11 73',
    'N': 'M14 80 L14 6 L66 80 L66 5',
    'E': 'M64 5 H15 V80 H65 M16 41 H54',
    'A': 'M9 80 L37 7 Q41 1 45 7 L73 80 M20 56 H61',
    'K': 'M15 5 V80 M65 7 L17 49 M36 34 L68 79',
    'Y': 'M9 5 L39 42 L70 5 M39 42 V80',
    'M': 'M10 80 L14 5 L47 51 L81 5 L86 80',
    'X': 'M11 5 L68 80 M67 5 L12 80',
    'U': 'M13 5 V52 C13 90 69 90 69 52 V5',
}


def hub_wordmark():
    art = defs(
        linear_gradient('cream_letters', [(0,'#FFF4D6',1),(1,'#F1CF8F',1)],0,0,0,1),
        linear_gradient('gold_letters', [(0,'#FFE492',1),(.54,'#F5BD53',1),(1,'#EA9F45',1)],0,0,0,1),
    )
    rows = [
        ('SNEAKY', 1.29, 'cream_letters', [(61,54,-8),(163,46,-5),(266,43,-2),
                                          (369,43,2),(471,47,4),(573,54,8)]),
        ('MAXUN', 1.55, 'gold_letters', [(48,184,-5),(192,176,-3),(318,173,0),
                                        (445,176,3),(570,184,5)]),
    ]
    for word, scale, finish, coords in rows:
        for ch, (x,y,angle) in zip(word,coords):
            shape = HUB_LETTERS[ch]
            lettering = p(shape,'none','#182619',38)
            lettering += g('translate(0 -5)',p(shape,'none','#35402A',32))
            lettering += g('translate(0 -7)',p(shape,'none',f'url(#{finish})',20))
            art += g(f'translate({x} {y}) rotate({angle} 40 40) scale({scale})',lettering)
    # The sprout echoes Maxun's silhouette.
    art += p('M360 31 Q340 27 337 10 Q355 9 363 28 Q365 11 389 7 Q386 28 360 31Z',
             '#ACCC71','#253B24',4)
    art += p('M273 332 Q357 352 447 332 M318 341 Q299 337 292 324 M404 342 Q425 340 435 324',
             'none','#A0B56B',4)
    return art


def hub_badge():
    """Trail award: two ribbon tails and a stamped amber rosette."""
    return (p('M19 34 L10 60 L23 56 L29 62 L36 43Z','#A96B43','#382B22',3)
            +p('M45 34 L54 60 L41 56 L35 62 L28 43Z','#D88F57','#382B22',3)
            +p('M32 3 L39 8 L47 9 L50 17 L56 23 L54 32 L55 39 L47 44 L42 51 L32 49 L22 51 L17 44 L9 39 L10 32 L8 23 L14 17 L17 9 L25 8Z',
               '#D5974C','#443023',3)
            +e(32,27,15,15,'#F7D789','#A26A39',2)
            +p('M32 16 L35 23 L43 24 L37 30 L38 37 L32 34 L25 37 L26 30 L21 24 L29 23Z','#8D5734'))
