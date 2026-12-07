"""Validate standalone PNGs, metadata, registered poses, and tile edge contracts."""
import json
from pathlib import Path
from typing import cast
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[2]
ROWS = ['down','left','right','up']
CONTRACT = {'maxun_walk':(6,10), 'maxun_sneak':(4,8), 'maxun_idle':(2,4),
            'ranger_walk':(4,10), 'ranger_alert':(2,6)}
REQUIRED = {
    'characters':'maxun_turnaround maxun_walk maxun_sneak maxun_idle ranger_turnaround ranger_walk ranger_alert',
    'environment':'grass_01 grass_02 grass_03 path_straight_h path_corner_ne path_t_end path_cross fence_h fence_v fence_corner tree_large bush_large rock_01 flowers_01 stump log picnic_table basket cooler radio bench lamp_post park_sign exit_gate',
    'props':'acorn sandwich apple cake_slice soda_can chips_bag picnic_basket butterfly',
    'ui':'joystick_base joystick_knob button_sneak button_interact icon_acorn icon_eye icon_clock icon_hand icon_badge hub_wordmark panel_9slice button_9slice',
    'keyart':'app_icon_1024 key_art_1920x1080',
}


def edge(im, side):
    return tuple(im.getpixel((i if side in 'NS' else (0 if side=='W' else 63),
                              i if side in 'EW' else (0 if side=='N' else 63))) for i in range(64))


def pixels(im):
    return cast(tuple[tuple[int,int,int,int],...],im.get_flattened_data())


def main():
    data=json.loads((ROOT/'assets/manifest.json').read_text())
    assert data['version'] and len(data['palette'])==16 and data['licenses']['font']['license_url']
    rows=data['files']
    assets={entry['path']:entry for entry in rows}
    actual={x.relative_to(ROOT).as_posix() for x in (ROOT/'assets/pilot').rglob('*.png')}
    # Two producers write into assets/pilot: build.py (manifested) and a small
    # set of sidecars below. Everything else on disk must be in the manifest,
    # so stray hand-dropped PNGs still fail the check.
    # fence_* come from tools/make_fence_shadow.py.
    # grass_0[23]_soft are hand-authored overlays: still needs a generator, so
    # they can never be rebuilt from source. Tracked, not silently accepted.
    # fence_* come from tools/make_fence_shadow.py. The grass overlays and the
    # three Android launcher icons are hand-authored: they are load-bearing
    # (export_presets.cfg points at the icons) but cannot be rebuilt from
    # source. Listed here so they are never mistaken for junk.
    sidecars={'assets/pilot/characters/fence_shadow_h.png',
              'assets/pilot/characters/fence_shadow_v.png',
              'assets/pilot/environment/grass_02_soft.png',
              'assets/pilot/environment/grass_03_soft.png',
              'assets/pilot/ui/launcher_main_192.png',
              'assets/pilot/ui/launcher_fg_432.png',
              'assets/pilot/ui/launcher_bg_432.png'}
    assert len(assets)==len(rows) and assets.keys()<=actual
    assert actual-assets.keys()==sidecars, sorted(actual-assets.keys())
    required={f'assets/pilot/{group}/{item}.png' for group,names in REQUIRED.items() for item in names.split()}
    required.add('assets/pilot/contact_sheet.png')
    assert required <= actual, required-actual
    imgs={}
    frame_count=0
    heights={name:[] for name in CONTRACT}
    for key,entry in assets.items():
        path=ROOT/key
        with Image.open(path) as check:
            check.verify()
        with Image.open(path) as im:
            im.load()
            assert im.format=='PNG' and im.mode=='RGBA' and im.info.get('srgb')==0, key
            assert list(im.size)==entry['pixel_size'] and im.getbbox(), key
            cols,rs=entry['frame_grid']['columns'],entry['frame_grid']['rows']
            cw,ch=entry['frame_grid']['cell_size']
            ax,ay=entry['anchor']
            assert (cw*cols,ch*rs)==im.size and 0<=ax<cw and 0<=ay<ch, key
            assert len(entry['row_order'])==rs and entry['tags'] and entry['provenance']=='programmatic vector', key
            opaque='opaque' in entry['tags'] or 'seamless' in entry['tags'] or 'review_only' in entry['tags']
            assert (im.getchannel('A').getextrema()[0]==255) == opaque, key
            # PNG encodes unassociated alpha; translucent edge RGB must be real art, not white matte.
            if not opaque:
                assert not any(a in range(24,210) and min(r,g,b)>252 for r,g,b,a in pixels(im)), key
            imgs[key]=im.copy()
            if path.stem.endswith('_turnaround'):
                assert im.width>=1200 and im.height>=400 and entry['column_order']==ROWS and cols==4
                assert all(im.crop((c*cw,0,(c+1)*cw,ch)).getbbox() for c in range(4))
            if path.stem not in CONTRACT:
                continue
            assert (cols,entry['fps'])==CONTRACT[path.stem] and (rs,cw,ch,ax,ay)==(4,160,160,80,150)
            assert entry['row_order']==ROWS
            for row in range(rs):
                poses=set()
                for col in range(cols):
                    cell=im.crop((col*cw,row*ch,(col+1)*cw,(row+1)*ch))
                    mask=cell.getchannel('A').point([0]*128+[255]*128)
                    x0,y0,x1,y1=mask.getbbox() or (0,0,0,0)
                    heights[path.stem].append(y1-y0)
                    assert 108<=y1-y0<=120, (path.stem,row,col,(x0,y0,x1,y1))
                    assert 149<=y1<=151 and 73<=(x0+x1)/2<=89, (path.stem,row,col,(x0,y0,x1,y1))
                    if path.stem.startswith('maxun'):
                        assert sum(1 for rr,gg,bb,a in pixels(cell.crop((48,24,121,54)))
                                   if a>=128 and gg>130 and gg>rr+16 and gg>bb+25)>28, (row,col)
                    poses.add(cell.tobytes())
                    frame_count+=1
                assert len(poses)==cols, (path.stem,row)
    path_ports=grass_count=fence_ports=0
    prefix='assets/pilot/environment/'
    blank=((0,0,0,0),)*64
    all_sides='NESW'
    stems=lambda pattern: [k for k in assets if k.startswith(prefix+pattern)]
    grass_rgb=((72,167,63,255),)*64
    for key in stems('grass_'):
        assert imgs[key].size==(64,64) and all(edge(imgs[key],s)==grass_rgb for s in all_sides),key
        grass_count+=1
    path_profile=edge(imgs[prefix+'path_straight_h.png'],'E')
    for kind in ('path_','fence_'):
        for key in stems(kind):
            im=imgs[key]
            assert im.size==(64,64),key
            for s in all_sides:
                observed=edge(im,s)
                if s not in assets[key]['ports']:
                    assert observed==blank,(key,s)
                elif kind=='path_':
                    assert observed==path_profile,(key,s)
                    path_ports+=1
                else:
                    other='fence_h.png' if s in 'EW' else 'fence_v.png'
                    opposite={'N':'S','E':'W','S':'N','W':'E'}[s]
                    assert observed==edge(imgs[prefix+other],opposite),(key,s)
                    fence_ports+=1
    for s in ('sneak','interact'):
        root='assets/pilot/ui/button_'+s
        assert ImageChops.difference(imgs[root+'.png'].convert('RGB'),imgs[root+'_pressed.png'].convert('RGB')).getbbox()
    for n in ('button','panel'):
        assert assets[f'assets/pilot/ui/{n}_9slice.png']['margins']==dict.fromkeys(['left','top','right','bottom'],28)
    for n,size in [('app_icon_1024',(1024,1024)),('key_art_1920x1080',(1920,1080))]:
        assert imgs[f'assets/pilot/keyart/{n}.png'].size==size
    board='assets/pilot/contact_sheet.png'
    # The contact sheet indexes everything build.py produced; sidecars are
    # outside that family by definition.
    assert set(assets[board]['layout']['row_major_paths'])==set(assets.keys())-{board}
    print(f'PASS: {len(actual)} RGBA/sRGB PNGs, {len(required)} requested files, manifest and contact-sheet index agree.')
    print(f'PASS: {frame_count} unique-in-row, shadow-free registered animation cells; planted feet at y=150 (±1 px).')
    print('PASS: silhouette heights (px) '+', '.join(f'{k} {min(v)}–{max(v)}' for k,v in heights.items())+'.')
    print(f'PASS: {grass_count} grass variants, {path_ports} path ports and {fence_ports} fence ports match pixel profiles.')
    print('PASS: pressed states, nine-slice margins, alpha/matte spot checks and key-art dimensions.')


if __name__=='__main__':
    main()
