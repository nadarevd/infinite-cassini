#!/usr/bin/env python3
"""Focused v5 edit. Reuses v3 capture, camera, and soundtrack."""
import importlib.util, pathlib, math, argparse, subprocess as sp
import numpy as np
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

def intro(t,size,headline=True):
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
    if not headline:return im
    layer=Image.new('RGBA',size);d=ImageDraw.Draw(layer)
    # A compact kinetic headline: two phrase entrances, no extra labels.
    for text,y,delay,col in [('Good music.',cy-48,0,v.INK),('All around you.',cy+48,.28,v.GREEN)]:
        a=v.out((t-delay)/.45)
        if a:
            textlayer=Image.new('RGBA',size);td=ImageDraw.Draw(textlayer)
            centered(td,(cx,y+28*(1-a)),text,70 if vertical else 74,col)
            textlayer.putalpha(textlayer.getchannel('A').point(lambda p:round(p*a)));layer.alpha_composite(textlayer)
    im.paste(layer,(0,0),layer);return im

CAPTIONS=[(2.85,4,'Your city.','Your soundtrack.'),
 (4,7,'Find your','next favourite.'),
 (7,11.5,'Leave a song','at your favourite park.'),
 (11.5,14,'Collect songs.','Grow your garden.'),
 (14,17,'See what locals','are listening to.')]

def middle(t,size,portrait):
    paper=Image.new('RGB',size,v.PAPER)
    amount=v.mix(1,.14,v.ease((t-2.55)/.85))*(1-v.ease((t-16.3)/.8))
    im=Image.blend(paper,intro(t,size,False),amount)
    arrival=v.out((t-2.55)/.8)
    if t<3.88:
        target=[540,1260,1160] if portrait else [1400,540,970]
        c=[v.mix(size[0]/2,target[0],arrival),v.mix(size[1]+600,target[1],arrival),v.mix(550,target[2],arrival)]
        p=v.transform(v.sprite(t),c,size)
    else:p=v.phone(t,size,portrait)
    im.paste(p,(0,0),p)
    for start,end,one,two in CAPTIONS:
        if not start<=t<end:continue
        fs=66 if portrait else 72;x=86 if portrait else 112
        # Each line rises through a crisp clipping window; outgoing words peel upward.
        lineh=fs+24;cy=330 if portrait else size[1]/2
        for j,(text,col) in enumerate([(one,v.INK),(two,v.GREEN)]):
            enter=v.out((t-start-j*.055)/.25);leave=v.ease((t-(end-.20)+j*.035)/.20)
            tile=Image.new('RGBA',(940 if not portrait else 925,lineh));d=ImageDraw.Draw(tile)
            offset=round((1-enter)*lineh-leave*lineh)
            d.text((0,lineh/2+offset),text,font=v.font(fs),fill=col,anchor='lm')
            im.paste(tile,(x,round(cy-lineh+j*lineh)),tile)
    return im

# A sharp refractive lens, not a blurred/frosted panel. Edge normals displace
# the actual moving background, with opposing highlights and a clear centre.
def glass(im,box,t):
    x,y,w,h=box;r=h/2
    yy,xx=np.mgrid[0:h,0:w].astype(float)
    dx=xx-np.clip(xx,r,w-r);dy=yy-r
    dist=np.sqrt(dx*dx+dy*dy);edge=np.clip((dist-(r-17))/17,0,1)
    nx=dx/np.maximum(dist,1);ny=dy/np.maximum(dist,1)
    bend=15*np.sin(edge*np.pi*.85)
    sx=np.clip(x+xx+nx*bend,0,im.width-1).astype(int)
    sy=np.clip(y+yy+ny*bend,0,im.height-1).astype(int)
    sample=np.asarray(im)[sy,sx].astype(float)
    tint=.18+.13*edge
    sample=sample*(1-tint[:,:,None])+255*tint[:,:,None]
    spec=np.clip((-ny*.8-nx*.35),0,1)*edge**5*.72
    sample=sample*(1-spec[:,:,None])+255*spec[:,:,None]
    lens=Image.fromarray(np.uint8(np.clip(sample,0,255)))
    mask=Image.fromarray(np.uint8(np.clip(r-dist,0,1)*255))
    im.paste(lens,(x,y),mask)
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((x,y,x+w-1,y+h-1),radius=r,outline=(240,250,255),width=2)
    d.arc((x+3,y+3,x+h-3,y+h-3),100,260,fill='white',width=2)
    d.arc((x+w-h+3,y+3,x+w-3,y+h-3),-75,70,fill='#d9f3ff',width=2)
    # Dark green lettering stays legible through the clear white-tinted material.
    centered(d,(x+w/2,y+h/2),'Coming soon to iOS',38,v.INK)

def ending(t,size):
    w,h=size;portrait=h>w
    n=min(240,max(1,round((t-16.6)*60)+1))
    im=ImageOps.fit(Image.open(R.parent/'render-v4/assets/hero-frames'/f'{n:04d}.jpg').convert('RGB'),size)
    lw=660 if not portrait else 710;ly=round(h*.36)
    logo=v.logo.resize((lw,round(lw*39/169)),Image.Resampling.LANCZOS)
    white=Image.new('RGBA',logo.size,'white');white.putalpha(logo.getchannel('A'))
    im.paste(white,((w-lw)//2,ly),white)
    glass(im,((w-510)//2,round(h*.59)-53,510,106),t)
    return im

def frame(i,portrait=False):
    t=i/60;size=(1080,1920) if portrait else (1920,1080)
    if t<2.55:return intro(t,size)
    if t<2.85:
        # The radar persists while its headline clears and the device arrives.
        base=middle(t,size,portrait)
        title=intro(t,size)
        return Image.blend(title,base,v.ease((t-2.55)/.30))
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
    name='meadow-trailer-v5'+('-vertical' if portrait else '')+'.mp4';size='1080x1920' if portrait else '1920x1080'
    enc=sp.Popen([str(FF),'-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',size,'-r','60','-i','-','-i',str(v.R/'music.wav'),'-map','0:v','-map','1:a','-frames:v','1200','-t','20','-c:v','libx264','-crf','16','-preset','fast','-pix_fmt','yuv420p','-c:a','aac','-b:a','256k','-movflags','+faststart',str(out/name)],stdin=sp.PIPE)
    try:
        for i in range(1200):
            enc.stdin.write(frame(i,portrait).tobytes())
            if i%240==0:print(f'{name}: {i}/1200',flush=True)
    finally:enc.stdin.close()
    if enc.wait():raise RuntimeError('Encoder failed')
if __name__=='__main__':main()
