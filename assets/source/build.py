"""Build the pilot PNGs/manifest in place: python -B assets/source/build.py."""
import json
from pathlib import Path
from PIL import Image
from characters import ROWS, maxun, ranger
from items import FOOD, butterfly, joystick, panel, round_button, symbol
from park import ENV, fence, grass, path, verge_tuft
from promotional import app_icon, hub_badge, hub_wordmark, key_art
from vector import PALETTE, contact, render, r, save

ROOT = Path(__file__).resolve().parents[2]
FILES = {}


def put(key, image, anchor=None, tags=(), grid=None, order=None, fps=0, **extra):
    key = 'assets/pilot/'+key+'.png'
    w,h = image.size
    entry = dict(path=key,pixel_size=[w,h],anchor=anchor if anchor is not None else [w//2,h//2],
                 frame_grid=grid or dict(columns=1,rows=1,cell_size=[w,h]),row_order=order or ['static'],
                 fps=fps,tags=list(tags),provenance='programmatic vector',**extra)
    output = ROOT/key
    output.parent.mkdir(parents=True,exist_ok=True)
    save(image,output)
    FILES[key] = entry


def single(key,w,h,art,anchor=None,tags=(),scale=2,**extra):
    put(key,render(w,h,art,scale),anchor,tags,**extra)


def character(name, rig):
    turn = Image.new('RGBA',(1280,400))
    still = 'idle' if name=='maxun' else 'still'
    for col,face in enumerate(ROWS):
        frame = render(160,160,rig(face,still,0),3).resize((320,320),Image.Resampling.LANCZOS)
        turn.paste(frame,(col*320,40))
    put(f'characters/{name}_turnaround',turn,[160,340],['character','model_sheet'],
        dict(columns=4,rows=1,cell_size=[320,400]),['all_views'],column_order=ROWS)
    states = [('walk',6,10),('sneak',4,8),('idle',2,4)] if name=='maxun' else [('walk',4,10),('alert',2,6)]
    for state,cols,fps in states:
        sheet = Image.new('RGBA',(160*cols,640))
        for row,face in enumerate(ROWS):
            for col in range(cols):
                sheet.paste(render(160,160,rig(face,state,col)),(160*col,160*row))
        put(f'characters/{name}_{state}',sheet,[80,150],['character',state],
            dict(columns=cols,rows=4,cell_size=[160,160]),ROWS,fps,loop=True)


def board():
    # Text-free, manifest order. Matched green and cream samples side by side.
    ordered=list(FILES.values())
    sheet=render(1568,((len(ordered)+3)//4)*144+16,r(0,0,1568,3000,0,'#304730'),1)
    for i,a in enumerate(ordered):
        image=Image.open(ROOT/a['path']).convert('RGBA')
        image.thumbnail((179,119),Image.Resampling.LANCZOS)
        x=10+(i%4)*388
        y=10+(i//4)*144
        for j,bg in enumerate(('#56894C','#F7E6BE')):
            swatch=Image.new('RGBA',(188,132),bg)
            swatch.alpha_composite(image,((188-image.width)//2,(132-image.height)//2))
            sheet.paste(swatch,(x+j*190,y))
    put('contact_sheet',sheet,[0,0],['review_only'],layout=dict(columns=4,backgrounds=['#56894C','#F7E6BE'],
        row_major_paths=[entry['path'] for entry in ordered]))


def main():
    character('maxun',maxun)
    character('ranger',ranger)
    single('characters/contact_shadow',128,48,contact(64,24,54,20,.37),[64,24],['effect','ground_shadow'])
    for i in range(1,4):
        single(f'environment/grass_{i:02}',64,64,grass(i),[0,0],['terrain','tile','seamless'],scale=1)
    # Grass clumps that break the ruler-straight path edge; drawn on top of the
    # tiles, so the clump art has to carry the bite rather than a wash band.
    for v in range(3):
        single('environment/verge_tuft' + ('' if v == 0 else '_' + 'bc'[v - 1]), 48, 32,
               verge_tuft(v), [24, 30], ['environment', 'detail', 'verge'])

    for kind,edges in {'straight_h':'EW','straight_v':'NS','corner_ne':'NE','t_end':'ESW','end':'N','cross':'NESW'}.items():
        # The straight run is stamped hundreds of times, so it ships three stone
        # scatters: the same stones every 48 px read as an obvious repeat.
        for v in range(3 if kind == 'straight_h' else 1):
            suffix = '' if v == 0 else '_' + 'bc'[v - 1]
            single('environment/path_'+kind+suffix,64,64,path(kind, v),[0,0],['terrain','tile','dirt_overlay'],scale=1,
                   ports=list(edges),centerline=32,width=38)
    for kind,edges in {'h':'EW','v':'NS','corner':'SW'}.items():
        single('environment/fence_'+kind,64,64,fence(kind),[32,56],['fence','tile'],scale=1,ports=list(edges))
    for n,(w,h,y,art) in ENV.items():
        single('environment/'+n,w,h,art,[w//2,y],['park','world_prop'])
    for n,(y,art) in FOOD.items():
        single('props/'+n,64,64,art,[32,y],['pickup','food'])
    single('props/butterfly',24,20,butterfly(),[12,10],['ambient','prop'])
    single('ui/joystick_base',224,224,joystick(),tags=['ui','touch'])
    single('ui/joystick_knob',96,96,joystick(True),tags=['ui','touch'])
    for control,icon in [('sneak','sneak'),('interact','hand')]:
        for pressed in (False,True):
            suffix='_pressed' if pressed else ''
            single('ui/button_'+control+suffix,128,128,round_button(icon,pressed),tags=['ui','touch','pressed' if pressed else 'idle'])
    for n in ('acorn','eye','clock','hand','alert'):
        single('ui/icon_'+n,64,64,symbol(n),tags=['ui','icon'])
    single('ui/icon_badge',64,64,hub_badge(),tags=['ui','icon','hub'])
    single('ui/hub_wordmark',720,354,hub_wordmark(),tags=['ui','lettering','hub'])
    for name in ('panel','button'):
        single('ui/'+name+'_9slice',96,96,panel(name=='button'),tags=['ui','nine_slice'],
               margins=dict(left=28,top=28,right=28,bottom=28),
               pressed_treatment={'modulate':'#EBC894','artwork_offset_px':[0,2],'reflow_hit_target':False} if name=='button' else None)
    single('keyart/app_icon_1024',1024,1024,app_icon(),tags=['keyart','opaque','app_icon'],scale=1)
    single('keyart/key_art_1920x1080',1920,1080,key_art(),tags=['keyart','opaque','marketing'],scale=1)
    board()
    manifest = dict(version='1.0.0',palette=PALETTE,texture=dict(format='RGBA PNG',color_space='sRGB',alpha='straight'),
                    shadow=dict(path='assets/pilot/characters/contact_shadow.png',mode='separate',
                                note='Center on ground anchor; independent of animation bob. Scale to trunk, feet or item footprint.'),
                    files=list(FILES.values()),licenses={
                    'game_art':{'provenance':'original programmatic artwork authored for Sneaky Maxun','details':'docs/ASSET_LICENSES.md'},
                    'font':{'name':'Fredoka','license':'SIL Open Font License 1.1','included':False,
                            'source':'https://github.com/google/fonts/tree/main/ofl/fredoka',
                            'license_url':'https://github.com/google/fonts/blob/main/ofl/fredoka/OFL.txt'},
                    'render_tools':'docs/ASSET_LICENSES.md'})
    (ROOT/'assets/manifest.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf-8')
    print(f'Built {len(FILES)} PNGs and manifest')


if __name__=='__main__':
    main()
