#!/usr/bin/env python3
"""Generate ikon & splash THRIDS PARTY (orisinal) untuk Android/iOS.

Dijalankan lokal atau di CI sebelum build agar file biner PNG tidak perlu
disimpan di repository:
    pip install Pillow && python3 tools/generate_brand.py
"""
from PIL import Image, ImageDraw, ImageFont
import os, math
ROOT=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),'mobile')
os.makedirs(f'{ROOT}/assets/branding',exist_ok=True)
BOLD='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
REG='/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'

def lerp(a,b,t): return tuple(int(a[i]+(b[i]-a[i])*t) for i in range(3))
def gradient(size, top=(38,16,84), mid=(124,58,237), bot=(236,72,153)):
    w,h=size; img=Image.new('RGB',size)
    px=img.load()
    for y in range(h):
        t=y/max(h-1,1)
        c=lerp(top,mid,t*2) if t<0.5 else lerp(mid,bot,(t-0.5)*2)
        for x in range(w):
            # diagonal light sweep
            s=max(0,1-abs((x/w+y/h)-1.0))*18
            px[x,y]=tuple(min(255,int(v+s)) for v in c)
    return img

def draw_logo(img, cx, cy, r):
    d=ImageDraw.Draw(img,'RGBA')
    # outer ring (party circle)
    d.ellipse([cx-r,cy-r,cx+r,cy+r],outline=(255,255,255,235),width=max(4,r//14))
    d.ellipse([cx-r*0.86,cy-r*0.86,cx+r*0.86,cy+r*0.86],fill=(255,255,255,28))
    # play triangle
    tw=r*0.52; th=r*0.62
    d.polygon([(cx-tw*0.55,cy-th/2),(cx-tw*0.55,cy+th/2),(cx+tw*0.75,cy)],fill=(255,255,255,255))
    # sound bars right-bottom
    for i,hf in enumerate([0.22,0.38,0.30]):
        x=cx+r*0.42+i*r*0.20; bh=r*hf
        d.rounded_rectangle([x,cy+r*0.52-bh,x+r*0.11,cy+r*0.52],radius=r*0.05,fill=(253,224,71,255))
    # chat dots top-left
    for i in range(3):
        x=cx-r*0.62+i*r*0.24; y=cy-r*0.58
        d.ellipse([x-r*0.07,y-r*0.07,x+r*0.07,y+r*0.07],fill=(103,232,249,255))
    return img

# master icon 1024
icon=gradient((1024,1024))
icon=draw_logo(icon,512,512,360)
icon.save(f'{ROOT}/assets/branding/thrids_party_icon.png')
# adaptive foreground transparent
fg=Image.new('RGBA',(1024,1024),(0,0,0,0)); fg=draw_logo(fg,512,512,330)
fg.save(f'{ROOT}/assets/branding/thrids_party_foreground.png')
# android mipmaps
sizes={'mdpi':48,'hdpi':72,'xhdpi':96,'xxhdpi':144,'xxxhdpi':192}
for dens,s in sizes.items():
    p=f'{ROOT}/android/app/src/main/res/mipmap-{dens}/ic_launcher.png'
    os.makedirs(os.path.dirname(p),exist_ok=True)
    icon.resize((s,s),Image.LANCZOS).save(p)
# Android adaptive-icon foreground + native splash icon
_drawable=f'{ROOT}/android/app/src/main/res/drawable-nodpi'
os.makedirs(_drawable,exist_ok=True)
fg.save(f'{_drawable}/ic_launcher_foreground.png')
icon.save(f'{_drawable}/splash_icon.png')
# splash portrait + landscape
for name,(w,h) in {'thrids_party_splash.png':(1080,1920),'thrids_party_splash_landscape.png':(1920,1080)}.items():
    img=gradient((w,h),top=(18,10,44),mid=(76,29,149),bot=(190,24,93))
    d=ImageDraw.Draw(img,'RGBA')
    # confetti dots
    import random; random.seed(7)
    for _ in range(90):
        x,y=random.randint(0,w),random.randint(0,h); r=random.randint(3,9)
        col=random.choice([(253,224,71,160),(103,232,249,160),(255,255,255,130),(249,168,212,160)])
        d.ellipse([x-r,y-r,x+r,y+r],fill=col)
    cy=int(h*0.40) if h>w else int(h*0.38)
    img=draw_logo(img,w//2,cy,int(min(w,h)*0.24))
    d=ImageDraw.Draw(img)
    f1=ImageFont.truetype(BOLD,int(min(w,h)*0.105))
    f2=ImageFont.truetype(REG,int(min(w,h)*0.038))
    t1='THRIDS PARTY'; t2='Nonton • Musik • Ngobrol Video Bareng'
    for txt,f,yy,col in [(t1,f1,cy+int(min(w,h)*0.30),(255,255,255)),(t2,f2,cy+int(min(w,h)*0.30)+int(min(w,h)*0.14),(237,233,254))]:
        bb=d.textbbox((0,0),txt,font=f); d.text(((w-(bb[2]-bb[0]))/2,yy),txt,font=f,fill=col)
    img.save(f'{ROOT}/assets/branding/{name}')
print('brand assets done')

# Ikon iOS semua ukuran dari master (bila folder iOS ada)
try:
    import json as _json
    _appicon = os.path.join(ROOT, 'ios/Runner/Assets.xcassets/AppIcon.appiconset')
    if os.path.isdir(_appicon):
        _icon = Image.open(os.path.join(ROOT, 'assets/branding/thrids_party_icon.png')).convert('RGB')
        _contents = _json.loads(open(os.path.join(_appicon, 'Contents.json')).read())
        for _img in _contents['images']:
            _size = float(_img['size'].split('x')[0])
            _scale = int(_img['scale'].replace('x', ''))
            _px = int(_size * _scale)
            _icon.resize((_px, _px), Image.LANCZOS).save(os.path.join(_appicon, _img['filename']))
        _launch = os.path.join(ROOT, 'ios/Runner/Assets.xcassets/LaunchImage.imageset')
        if os.path.isdir(_launch):
            for _name, _px in [('LaunchImage.png', 180), ('LaunchImage@2x.png', 360), ('LaunchImage@3x.png', 540)]:
                _icon.resize((_px, _px), Image.LANCZOS).save(os.path.join(_launch, _name))
        print('iOS icons generated')
except Exception as _e:
    print('iOS icon generation skipped:', _e)
