"""Food silhouettes and warm, text-free touch/UI art."""
from park import basket, leaf
from vector import contact, e, g, p, r


def acorn():
    art = p('M14 28 Q32 21 50 28 Q53 45 42 51 Q37 54 33 57 Q31 60 28 56 Q15 50 13 38Z','#B97232')
    art += p('M16 28 Q26 23 44 27 Q47 43 36 51 Q28 52 21 46 Q16 39 16 28Z','amber')
    art += p('M21 36 Q21 45 27 47','none','#F9CB74',3)
    art += p('M29 19 Q29 11 35 8 Q39 7 40 10 Q34 13 35 19Z','#67492E')
    art += p('M12 27 Q16 15 31 16 Q45 15 52 27 Q54 34 46 35 Q31 37 16 34 Q10 33 12 27Z','#775036')
    art += p('M13 26 Q18 17 31 17 Q45 16 50 26 Q39 23 27 26 Q21 28 13 26Z','#9F6D41')
    return art + p('M19 25 l3 2 3 -3 M29 24 l3 3 3 -3 M39 23 l3 3 3 -2 M21 30 l3 2 3 -2 M34 30 l3 2 3 -2','none','#BF8951',1.6)


def sandwich():
    return (p('M8 38 L31 16 Q35 13 40 19 L58 38 L57 49 L35 58 L9 48Z','#A96E43')+
            p('M8 39 l6 -2 6 4 6 -1 5 4 5 -1 5 1 7 -4 9 0 -1 6 -20 9 -25 -10Z','#5C903D')+
            p('M14 42 L36 51 L53 43 L52 47 L35 54Z','#D56C4E')+
            p('M8 34 L30 14 Q35 9 41 15 L58 35 Q60 39 55 42 L36 50 L10 40 Q6 37 8 34Z','#C38A52')+
            p('M10 34 L31 15 Q35 12 39 17 L54 34 Q56 36 53 38 L36 45 L11 37Z','#F7D699')+
            e(24,31,1.8,1.2,'#DAB479')+e(35,38,2.1,1.4,'#DAB479')+e(38,26,2,1.3,'#DAB479'))


def apple():
    return (p('M31 25 Q29 14 34 9','none','#795136',4)+leaf(42,13,-20,1.3,'#74A647')+
            p('M32 25 Q22 18 13 24 Q7 30 11 43 Q13 54 23 58 Q28 60 32 57 Q39 61 46 55 Q54 48 55 36 Q55 25 47 22 Q38 18 32 25Z','#BD4D3C')+
            p('M29 25 Q19 21 14 28 Q11 34 14 43 Q18 53 25 55 Q33 56 34 52 Q45 56 50 43 Q55 30 45 25 Q37 22 32 28Z','#E16C51')+
            p('M17 36 Q16 29 23 28','none','#F7AB78',3)+e(24,46,1.4,1.1,'#F6AA78'))


def cake():
    return (p('M9 31 L12 49 L44 58 Q49 58 55 51 L54 34Z','#BA8153')+
            p('M12 36 L43 47 Q48 48 54 42 V49 Q49 55 44 54 L13 45Z','#E6BA7D')+
            p('M12 39 L43 49 Q49 50 54 45','none','#CD6E62',3)+
            p('M9 31 L39 15 Q52 22 56 34 Q54 42 44 46Z','#F2CAB0')+
            p('M10 30 L39 15 Q51 21 54 31 Q52 37 44 39Z','#FFF0CF')+
            p('M36 24 Q28 23 30 19 Q32 15 37 19 Q42 15 44 20 Q45 26 37 30Z','coral')+e(34,21,1.5,1.1,'#FFBD8E'))


def can():
    return (r(16,14,33,42,6,'#BE664A')+r(19,16,23,37,4,'#DF8057')+
            p('M17 33 Q29 37 48 25 V43 Q29 53 17 47Z','#F3AD65')+
            e(33,15,16.5,6.5,'#797D68')+e(32,13,16,5.5,'#CECCB2')+e(32,13,10,3,'#A9A992')+
            e(33,12.5,4,1.7,'#EEE8D0','#66715B',1)+p('M19 52 Q32 59 46 52','none','#AEAD97',3)+
            e(24,40,2.4,2.4,'cream')+e(30,43,1.6,1.6,'paper')+e(29,37,1.2,1.2,'paper'))


def chips():
    return (p('M12 10 Q32 13 51 8 L48 16 Q55 31 50 48 L54 55 Q31 61 11 56 L15 47 Q10 28 15 18Z','#9C7842')+
            p('M13 11 Q33 15 50 10 L46 18 Q53 36 48 48 L51 53 Q33 58 13 54 L17 47 Q12 32 17 19Z','#D9A945')+
            p('M17 18 Q28 22 45 17 L47 21 Q28 26 16 22Z','#FAD075')+
            p('M13 53 Q30 56 50 51 M14 14 Q31 17 48 12','none','#AC803D',2.5)+
            e(29,39,11,7,'#865A33')+e(27,37,9,6,'#F0CA71')+e(36,34,8,6,'#F9D788')+
            p('M31 34 q5 -3 9 -1 M21 38 q4 -2 7 -1','none','#C99948',1.2))


def picnic_basket():
    return basket()+p('M16 30 L26 26 L33 37 L26 42 L19 39Z','#E59576')+p('M21 31 l7 8 M25 29 l7 8 M20 35 l10 -4','none','#F8D9AB',1.45)


FOOD = {'acorn':(57,acorn()),'sandwich':(57,sandwich()),'apple':(58,apple()),'cake_slice':(57,cake()),
        'soda_can':(56,can()),'chips_bag':(57,chips()),'picnic_basket':(57,picnic_basket())}


def symbol(name):
    if name=='acorn':
        return acorn()
    if name=='eye':
        return (p('M5 31 Q17 16 32 16 Q47 16 59 31 Q48 47 32 47 Q16 47 5 31Z','ink')+
                e(32,31,11,11,'paper')+e(33,31,6,6,'ink')+e(35,29,2,2,'paper'))
    if name=='clock':
        return (e(32,33,23,23,'ink')+e(32,33,17,17,'cream')+p('M32 22 v12 l8 5','none','ink',4)+r(26,5,12,7,3,'ink'))
    if name=='hand':
        return p('M18 48 L10 35 Q8 31 11 29 Q14 27 18 31 L22 36 V14 Q22 10 26 10 Q30 10 30 14 V26 H32 V9 Q32 5 36 5 Q40 5 40 9 V26 H42 V14 Q42 10 46 10 Q50 10 50 14 V29 H52 V22 Q52 18 56 18 Q60 18 60 22 V36 Q59 48 50 59 H27Z','ink')
    if name=='alert':
        return e(32,32,26,26,'coral')+r(28,14,8,22,4,'paper')+e(32,44,4,4,'paper')
    if name=='sneak':
        # Soft paw over two quiet-motion dashes.
        return (p('M19 37 Q24 33 27 27 Q31 23 35 26 Q39 28 42 34 Q50 40 48 45 Q44 52 36 49 Q31 47 25 49 Q17 51 15 45 Q14 41 19 37Z','ink')+
                e(16,28,4.1,5.8,'ink')+e(25,20,4.7,6.2,'ink')+e(36,18,4.6,6,'ink')+e(46,24,4,5.8,'ink')+
                p('M7 52 l7 2 M41 56 l10 -4','none','ink',2.7))
    raise KeyError(name)


def round_button(name,pressed=False):
    face = '#E7BB7C' if pressed else 'paper'
    y = 65 if pressed else 62
    return (contact(64,75,62,50,.24)+e(64,66,56,55,'#795C3E')+e(64,y,55,53,'#9E794D')+
            e(64,y,51,49,face)+p(f'M26 {y-14} Q34 {y-36} 58 {y-40}','none','#FFF3D1',3)+
            g(f'translate(28 {y-36}) scale(1.13)',symbol(name)))


def joystick(knob=False):
    if knob:
        return (contact(48,56,43,37)+e(48,51,41,37,'#795F42')+e(48,47,40,36,'#A68155')+e(48,45,37,33,'paper')+
                e(48,45,24,21,'#EBC88E')+e(48,44,19,16,'#E2B980')+p('M31 38 Q37 29 47 29','none','#FFF5D5',2.6))
    art = e(112,115,103,100,'ink',o=.28)+e(112,112,101,99,'paper','#866E47',3,.88)
    art += e(112,112,83,81,'#B79862','#907247',2,.47)+e(112,112,69,67,'#FCE6B2',o=.53)
    for a in (0,90,180,270):
        art += g(f'rotate({a} 112 112)',p('M104 35 L112 26 L120 35','none','#816443',3))
    return art


def panel(button=False):
    return (r(4,7,88,86,22,'#60482D',o=.15)+r(5,6,86,85,21,'#644A32',o=.27)+
            r(6,4,84,84,20,'#DAB07C' if button else 'paper','#96744F',2,.97 if button else 1.0)+
            r(10,8,76,75,16,'none','#FFF1CC' if button else '#E9CCA0',1.4,.9))

def butterfly():
    """A park butterfly: cream wings with amber cores, dark body and antennae.
    Small on purpose, it reads as movement, not as a pickup."""
    return (p('M11 10 Q4 3.5 2.5 8.5 Q1.5 14 7 14 Q10 14 11 12Z','#F7EDD2') +
            p('M13 10 Q20 3.5 21.5 8.5 Q22.5 14 17 14 Q14 14 13 12Z','#F7EDD2') +
            p('M11 10 Q6 4.5 4 8.5 Q3 12.5 7 12.5 Q9.5 12.5 11 11Z','#E9B562') +
            p('M13 10 Q18 4.5 20 8.5 Q21 12.5 17 12.5 Q14.5 12.5 13 11Z','#E9B562') +
            p('M12 5 Q14 9 12 15','none','#5B4630',2) +
            p('M11 5 Q8.5 2.5 7.5 1.5 M13 5 Q15.5 2.5 16.5 1.5','none','#5B4630',1.2))
