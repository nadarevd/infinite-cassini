#!/usr/bin/env python3
"""Deterministic 20s / 60fps compositor. All phone pixels come from real captures."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import subprocess as sp, pathlib, argparse, math, json
R=pathlib.Path(__file__).resolve().parent
FF=R.parent/'node_modules/ffmpeg-static/ffmpeg'
W,H=1920,1080
PAPER=(254,254,253); INK='#1d2c23'; GREEN='#389e4b'
FONT='/System/Library/Fonts/SFNS.ttf'
def font(n):
    f=ImageFont.truetype(FONT,n)
    try: f.set_variation_by_name('Semibold')
    except Exception: pass
    return f
logo=Image.open(R/'logo.png').convert('RGBA')
def ease(x):
    x=max(0,min(1,x)); return 1-(1-x)**4
def smooth(x):
    x=max(0,min(1,x)); return x*x*(3-2*x)
def text(im,s,xy,size,fill=INK):
    ImageDraw.Draw(im).text(xy,s,font=font(size),fill=fill,spacing=0,stroke_width=0)
def brand(im,x,y,w):
    p=logo.resize((w,round(w*39/169)),Image.Resampling.LANCZOS); im.paste(p,(int(x),int(y)),p)
# Lengths follow eight 2.5s musical bars. The detail gets two beats of breathing room.
SHOTS=[
 dict(scene='explore',start=2.5,end=5,source=5.5,title='Songs, planted\nin places.',label='01  /  EXPLORE',sub='A new way to hear your city.',zoom=(1,1.14),focus=.50),
 dict(scene='seed',start=5,end=7.5,source=6.5,title='Walk to\ndiscover.',label='02  /  DISCOVER',sub='Every song has a story.',zoom=(1.35,1.8),focus=.50),
 dict(scene='plant',start=7.5,end=10,source=6.6,speed=1.4,title='Leave one\nbehind.',label='03  /  PLANT',sub='Your song. This place.',zoom=(1.03,1.14),focus=.49),
 dict(scene='plant',start=10,end=12.5,source=10.1,speed=1.5,title='Make someone’s\nnext discovery.',label='03  /  PLANT',sub='A little sunshine for their walk.',zoom=(1.14,1.03),focus=.55),
 dict(scene='garden',start=12.5,end=15,source=5.0,title='Keep every\nsong you find.',label='04  /  YOUR GARDEN',sub='Music with a memory.',zoom=(1.04,1.15),focus=.50),
 dict(scene='feed',start=15,end=17.5,source=9.0,title='Your city.\nIn full chorus.',label='05  /  MEADOW',sub='See what your city is planting.',zoom=(1.03,1.13),focus=.50),
]
def extract():
    for j,s in enumerate(SHOTS):
        out=R/'clips'/str(j); out.mkdir(parents=True,exist_ok=True)
        sp.run([str(FF),'-y','-loglevel','error','-ss',str(s['source']),'-i',str(R/'raw'/f"{s['scene']}.mp4"),'-t',str(s['end']-s['start']),'-vf',f"setpts=(PTS-STARTPTS)/{s.get('speed',1)},fps=60,scale=792:1720",'-q:v','2',str(out/'%04d.jpg')],check=True)
def phone(im,screen,z,focus,arrival,center=1327,cy=540,base=924):
    h=round(base*z); w=round(h*1320/2868); x=round(center-w/2+80*(1-arrival)); y=round(cy-h*focus)
    # Fine satin titanium edge; black inner gasket. Screen includes its own actual Dynamic Island.
    pad=12; r=round(w*.135)
    layer=Image.new('RGBA',(w+100,h+100)); d=ImageDraw.Draw(layer)
    d.rounded_rectangle((35,28,w+65,h+60),radius=r+12,fill=(20,38,27,43))
    layer=layer.filter(ImageFilter.GaussianBlur(17)); im.paste(layer,(x-50,y-34),layer)
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((x-pad,y-pad,x+w+pad,y+h+pad),radius=r+pad,fill='#777a77',outline='#bdc0bb',width=2)
    d.rounded_rectangle((x-pad+4,y-pad+4,x+w+pad-4,y+h+pad-4),radius=r+8,fill='#161916',outline='#e0e1dc',width=2)
    d.rounded_rectangle((x-16,y+145*z,x-12,y+192*z),radius=2,fill='#898d87')
    d.rounded_rectangle((x-16,y+215*z,x-12,y+290*z),radius=2,fill='#898d87')
    d.rounded_rectangle((x+w+12,y+226*z,x+w+16,y+326*z),radius=2,fill='#898d87')
    screen=screen.resize((w,h),Image.Resampling.LANCZOS)
    mask=Image.new('L',(w,h)); ImageDraw.Draw(mask).rounded_rectangle((0,0,w,h),radius=r,fill=255)
    im.paste(screen,(x,y),mask)
def frame(i):
    t=i/60; im=Image.new('RGB',(W,H),PAPER)
    if t<2.5 or t>=17.5:
        end=t>=17.5; u=t-17.5 if end else t
        a=ease(u/.9); w=640 if end else round(560+35*a)
        if end:
            brand(im,(W-w)/2,380+20*(1-a),w)
        else:
            lockup=logo.resize((595,137),Image.Resampling.LANCZOS)
            icon=lockup.crop((0,0,117,137))
            reveal=round(137*ease(u/.65))
            if reveal:
                sprout=icon.crop((0,137-reveal,117,137))
                ix=round(901+(662-901)*ease((u-.45)/.7))
                im.paste(sprout,(ix,380+137-reveal),sprout)
            word=lockup.crop((117,0,595,137))
            word.putalpha(word.getchannel('A').point(lambda v:round(v*ease((u-.55)/.65))))
            im.paste(word,(779,380),word)
        line='Coming soon to iOS' if end else 'Music grows here.'
        f=font(42 if end else 44); d=ImageDraw.Draw(im); b=d.textbbox((0,0),line,font=f)
        d.text(((W-(b[2]-b[0]))/2,592+22*(1-ease((u-.25)/.8))),line,font=f,fill=INK)
        # The logo's own botanical note is the only flourish.
        alpha=ease(u/.55)
        if end: alpha*=1-smooth((u-2.1)/.39)
        return Image.blend(Image.new('RGB',(W,H),PAPER),im,alpha)
    j=next(k for k,s in enumerate(SHOTS) if s['start']<=t<s['end']); s=SHOTS[j]; u=t-s['start']; p=u/(s['end']-s['start'])
    src=R/'clips'/str(j)/f'{min(150,1+int(u*60)):04d}.jpg'
    screen=Image.open(src).convert('RGB')
    z=s['zoom'][0]+(s['zoom'][1]-s['zoom'][0])*smooth(p)
    phone(im,screen,z,s['focus'],ease(u/.75) if j==0 else 1)
    brand(im,152,118,188)
    text(im,s['label'],(155,303),22,GREEN)
    dy=round(18*(1-ease(u/.6)))
    text(im,s['title'],(148,371+dy),86)
    text(im,s['sub'],(155,606+dy),29,'#737a75')
    # A quiet beat-count line anchors the whitespace.
    d=ImageDraw.Draw(im); d.rounded_rectangle((155,908,405,911),radius=2,fill='#e7eae6'); d.rounded_rectangle((155,908,155+250*((t-2.5)/15),911),radius=2,fill=GREEN)
    return im

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--extract',action='store_true');ap.add_argument('--preview',action='store_true');a=ap.parse_args()
    if a.extract: extract()
    out=R/'output'; out.mkdir(exist_ok=True)
    times=[.8,2.49,2.5,4.99,5,7.49,7.5,9.99,10,12.49,12.5,14.99,15,17.49,17.5,18.6]
    sheet=Image.new('RGB',(1920,1080),'#e7eae6')
    for k,t in enumerate(times):
        im=frame(round(t*60)); im.save(out/f'still-{t:05.2f}.jpg',quality=95)
        thumb=im.resize((480,270),Image.Resampling.LANCZOS); text(thumb,f'{t:.2f}s',(10,242),16); sheet.paste(thumb,((k%4)*480,(k//4)*270))
    sheet.save(out/'contact-sheet.jpg',quality=95)
    if a.preview: return
    cmd=[str(FF),'-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s','1920x1080','-r','60','-i','-','-i',str(R.parent/'audio/music.wav'),'-map','0:v','-map','1:a','-frames:v','1200','-t','20','-c:v','libx264','-preset','fast','-crf','17','-pix_fmt','yuv420p','-c:a','aac','-b:a','256k','-movflags','+faststart',str(out/'meadow-trailer.mp4')]
    proc=sp.Popen(cmd,stdin=sp.PIPE)
    for i in range(1200):
        proc.stdin.write(frame(i).tobytes())
        if i%120==0: print(f'{i}/1200 frames',flush=True)
    proc.stdin.close()
    if proc.wait(): raise RuntimeError('Encoding failed')
    (out/'edit.json').write_text(json.dumps(SHOTS,indent=2))
if __name__=='__main__':main()
