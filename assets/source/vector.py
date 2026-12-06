"""Small SVG authoring helpers and deterministic PNG rendering (librsvg/Cairo)."""
import ctypes as C
from io import BytesIO
from PIL import Image, PngImagePlugin

PALETTE = dict(grass_light='#66C94F', grass_base='#48A73F', grass_deep='#38622D',
               dirt_light='#C79A5B', dirt_base='#AA7A41', bark='#7A5233', cream='#F9DCA8',
               fur='#6B4A36', fur_light='#8A6247', leaf='#7FAE4A', water='#63BFC6',
               sky='#95CAC0', amber='#E3A33B', coral='#D95B45', ink='#26331F', paper='#FFF4D6')

def color(c):
    return PALETTE.get(c, c)

def style(fill, stroke, sw, opacity):
    return f'fill="{color(fill)}" stroke="{color(stroke)}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round" opacity="{opacity}"'

def p(d, f, s='none', sw: float=1, o: float=1):
    return f'<path d="{d}" {style(f,s,sw,o)}/>'

def e(x,y,rx,ry,f,s='none',sw: float=1,o: float=1):
    return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" {style(f,s,sw,o)}/>'

def r(x,y,w,h,rr,f,s='none',sw: float=1,o: float=1):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rr}" {style(f,s,sw,o)}/>'

def linear_gradient(gid, stops, x1=0.0, y1=0.0, x2=1.0, y2=1.0):
    """`stops` is a list of (offset, colour, opacity) run top-left to bottom-right."""
    body = ''.join(f'<stop offset="{off}" stop-color="{color(c)}" stop-opacity="{op}"/>'
                   for off, c, op in stops)
    return (f'<linearGradient id="{gid}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'
            f'{body}</linearGradient>')


def defs(*items):
    return '<defs>' + ''.join(items) + '</defs>'


def g(transform, body):
    return f'<g transform="{transform}">{body}</g>'

def svg(w,h,body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>'

def render(w,h,body,scale=2):
    raw = svg(w,h,body).encode()
    def lib(library, name, args, result=None):
        func = getattr(library,name)
        func.argtypes, func.restype = args,result
        return func
    cairo = C.CDLL('libcairo.so.2')
    rsvg = C.CDLL('librsvg-2.so.2')
    gobj = C.CDLL('libgobject-2.0.so.0')
    ptr, num, integer = C.c_void_p, C.c_double, C.c_int
    cb = C.CFUNCTYPE(integer, ptr, ptr, C.c_uint)
    surface = lib(cairo,'cairo_image_surface_create',[integer,integer,integer],ptr)(0,w*scale,h*scale)
    cr = lib(cairo,'cairo_create',[ptr],ptr)(surface)
    handle = lib(rsvg,'rsvg_handle_new_from_data',[C.c_char_p,C.c_size_t,ptr],ptr)(raw,len(raw),None)
    output = BytesIO()
    @cb
    def write(_, data, length):
        output.write(C.string_at(data,length))
        return 0
    try:
        if not handle:
            raise ValueError('Invalid SVG')
        lib(cairo,'cairo_scale',[ptr,num,num])(cr,scale,scale)
        if not lib(rsvg,'rsvg_handle_render_cairo',[ptr,ptr],integer)(handle,cr):
            raise RuntimeError('SVG rendering failed')
        if lib(cairo,'cairo_surface_write_to_png_stream',[ptr,cb,ptr],integer)(surface,write,None):
            raise RuntimeError('PNG encoding failed')
    finally:
        if handle:
            lib(gobj,'g_object_unref',[ptr])(handle)
        lib(cairo,'cairo_destroy',[ptr])(cr)
        lib(cairo,'cairo_surface_destroy',[ptr])(surface)
    output.seek(0)
    image = Image.open(output).convert('RGBA')
    return image.resize((w,h),Image.Resampling.LANCZOS) if scale != 1 else image

def save(image, path):
    info = PngImagePlugin.PngInfo()
    info.add(b'sRGB', b'\x00')
    image.convert('RGBA').save(path, pnginfo=info, optimize=True)

def contact(x, y, rx, ry, opacity=.26):
    steps = 12
    return ''.join(e(x,y,rx*i/steps,ry*i/steps,'#252D22',o=opacity*(1.15-i/steps)/6)
                   for i in range(steps,0,-1))
