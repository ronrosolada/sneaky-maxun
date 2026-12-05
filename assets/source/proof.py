"""Render a grounded pilot at source, 64 px and ~40 px heights; no game inputs."""
import sys
from characters import maxun, ranger
from park import grass, path, scenery
from vector import contact, g, p, render, save


def place(art,x,y,scale):
    return g(f'translate({x} {y}) scale({scale}) translate(-80 -150)',art)


def proof():
    def tile(kind):
        return f'<svg width="64" height="64" viewBox="0 0 64 64" overflow="hidden">{path(kind)}</svg>'
    art = ''.join(g(f'translate({x*64} {y*64})',grass((x+2*y)%3)) for x in range(12) for y in range(6))
    art += ''.join(g(f'translate({x*64} 192)',tile('straight_h')) for x in range(9))
    art += g('translate(576 192) rotate(-90 32 32)',tile('corner_ne'))
    art += ''.join(g(f'translate(576 {y*64})',tile('straight_v')) for y in range(3))
    art += scenery('tree_large',548,213,.88)+scenery('bush_large',687,260,.76)+scenery('rock_01',539,274,.75)
    art += p('M312 216 L470 172 Q496 221 473 276 Z','#FBE884',o=.37)
    for size,y in [(1.0,159),(.55,229),(.34,307)]:
        art += place(contact(80,150,40,12)+maxun('down'),138,y,size)
        art += place(contact(80,150,38,11)+ranger('down','still'),312,y,size)
    return art


if __name__=='__main__':
    save(render(768,384,proof(),1),sys.argv[1])
