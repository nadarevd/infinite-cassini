#!/usr/bin/env python3
"""Focused v4 edit. Reuses v3 capture, camera, and soundtrack."""
import importlib.util, pathlib, math, argparse, subprocess as sp
from PIL import Image, ImageDraw, ImageFilter, ImageOps
R=pathlib.Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('v3',R.parent/'render-v3/render.py');v=importlib.util.module_from_spec(spec);spec.loader.exec_module(v)
ROOT=R.parents[2]; FF=v.FF
covers=[]
for name in ['pinkwhite','sos','volumealpha','deathofpeaceofmind','nightjob','thankmelater','seaofcloud','crazyform']:
    art=Image.open(ROOT/'Web/public/images'/f'{name}.jpg').convert('RGB')
    tile=Image.new('RGBA',(164,164));mask=Image.new('L',(140,140));ImageDraw.Draw(mask).rounded_rectangle((0,0,139,139),radius=22,fill=255)
    shadow=Image.new('RGBA',(164,164));ImageDraw.Draw(shadow).rounded_rectangle((12,16,152,156),radius=23,fill=(20,40,25,48));tile.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(6)))
    tile.paste(ImageOps.fit(art,(140,140)),(12,10),mask);covers.append(tile)

def centered(d,xy,text,size,fill):
    d.text(xy,text,font=v.font(size),fill=fill,anchor='mm')

def intro(t,size):
    w,h=size;vertical=h>w;im=Image.new('RGB',size,v.PAPER);d=ImageDraw.Draw(im)
    cx,cy=w/2,h/2;scale=1+0.08*v.ease(t/3)
    radii=[(340 if not vertical else 355)*scale,(465 if not vertical else 520)*scale,(590 if not vertical else 685)*scale]
    for j,r in enumerate(radii):
        for a in range(0,360,3):
            d.arc((cx-r,cy-r,cx+r,cy+r),a,a+1.25,fill='#cbd4ca',width=2)
        angle=t*58+j*109
        d.arc((cx-r,cy-r,cx+r,cy+r),angle-30,angle,fill='#71b78c',width=3)
    for j,tile in enumerate(covers):
        ring=j%3;slot=j//3;count=2 if ring==2 else 3
        r=radii[ring];a=math.radians(slot*360/count-100+ring*48+t*([17,-13,11][ring]))
        x=cx+math.cos(a)*r;y=cy+math.sin(a)*r
        pop=v.out((t-j*.035)/.4);s=round((126 if vertical else 140)*pop)
        if s>0:
            card=tile.resize((s,s),Image.Resampling.LANCZOS);im.paste(card,(round(x-s/2),round(y-s/2)),card)
    layer=Image.new('RGBA',size);d=ImageDraw.Draw(layer)
    # A compact kinetic headline: two phrase entrances, no extra labels.
    for text,y,delay,col in [('Good music.',cy-48,0,v.INK),('All around you.',cy+48,.28,v.GREEN)]:
        a=v.out((t-delay)/.45)
        if a:
            textlayer=Image.new('RGBA',size);td=ImageDraw.Draw(textlayer)
            centered(td,(cx,y+28*(1-a)),text,70 if vertical else 74,col)
            textlayer.putalpha(textlayer.getchannel('A').point(lambda p:round(p*a)));layer.alpha_composite(textlayer)
    im.paste(layer,(0,0),layer);return im

def middle(t,size,portrait):
    im=v.bg(t,size)
    if t<3.88 and not portrait:
        p=v.transform(v.sprite(t),[1400,540,970],size)
    else:p=v.phone(t,size,portrait)
    im.paste(p,(0,0),p)
    for start,end,one,two,_ in v.CAPTIONS:
        start=max(start,2.8)
        a=v.out((t-start)/.24)*(1-v.ease((t-(end-.17))/.17))
        if a<=0:continue
        layer=Image.new('RGBA',size);d=ImageDraw.Draw(layer)
        x=86 if portrait else 112;y=(235 if portrait else 346)+round(22*(1-a));fs=78 if portrait else 88
        d.text((x,y),one,font=v.font(fs),fill=v.INK);d.text((x,y+fs+7),two,font=v.font(fs),fill=v.GREEN)
        layer.putalpha(layer.getchannel('A').point(lambda p:round(p*a)));im.paste(layer,(0,0),layer)
    return im

def ending(t,size):
    w,h=size;portrait=h>w
    n=min(240,max(1,round((t-16.6)*60)+1))
    im=ImageOps.fit(Image.open(R/'assets/hero-frames'/f'{n:04d}.jpg').convert('RGB'),size)
    # Keep the original moving landscape visible, with a light central wash for the wordmark.
    wash=Image.new('RGB',size,(250,251,248));im=Image.blend(im,wash,.22)
    lw=660 if not portrait else 710;ly=h*.36
    v.brand(im,(w-lw)/2,ly,lw)
    d=ImageDraw.Draw(im);y=h*.59
    # Optical and geometric centering, with a growing green underline instead of a pill.
    centered(d,(w/2,y),'Coming soon to iOS',44 if not portrait else 46,v.INK)
    extent=100*v.out((t-17.25)/.55)
    d.rounded_rectangle((w/2-extent,y+43,w/2+extent,y+47),radius=2,fill=v.GREEN)
    return im

def frame(i,portrait=False):
    t=i/60;size=(1080,1920) if portrait else (1920,1080)
    if t<2.65:return intro(t,size)
    if t<3.3:
        return Image.blend(intro(t,size),middle(t,size,portrait),v.ease((t-2.65)/.65))
    if t<16.6:return middle(t,size,portrait)
    if t<17.35:return Image.blend(middle(t,size,portrait),ending(t,size),v.ease((t-16.6)/.75))
    return ending(t,size)

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--preview',action='store_true');ap.add_argument('--vertical',action='store_true');a=ap.parse_args()
    out=R/'output';out.mkdir(exist_ok=True);portrait=a.vertical
    times=[.35,1.2,2.4,3.5,4.5,5.7,7.7,9.5,10.4,12.7,14.4,15.8,16.9,17.5,18.6,19.8]
    thumb=(270,480) if portrait else (480,270);sheet=Image.new('RGB',(thumb[0]*4,thumb[1]*4))
    for j,t in enumerate(times):
        im=frame(round(t*60),portrait);im.save(out/f'{"portrait" if portrait else "still"}-{t:.2f}.jpg',quality=92)
        tile=im.resize(thumb,Image.Resampling.LANCZOS);sheet.paste(tile,(j%4*thumb[0],j//4*thumb[1]))
    sheet.save(out/f'contact{"-vertical" if portrait else ""}.jpg',quality=93)
    if a.preview:return
    name='meadow-trailer-v4'+('-vertical' if portrait else '')+'.mp4';size='1080x1920' if portrait else '1920x1080'
    enc=sp.Popen([str(FF),'-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',size,'-r','60','-i','-','-i',str(v.R/'music.wav'),'-map','0:v','-map','1:a','-frames:v','1200','-t','20','-c:v','libx264','-crf','16','-preset','fast','-pix_fmt','yuv420p','-c:a','aac','-b:a','256k','-movflags','+faststart',str(out/name)],stdin=sp.PIPE)
    try:
        for i in range(1200):
            enc.stdin.write(frame(i,portrait).tobytes())
            if i%240==0:print(f'{name}: {i}/1200',flush=True)
    finally:enc.stdin.close()
    if enc.wait():raise RuntimeError('Encoder failed')
if __name__=='__main__':main()
