#!/usr/bin/env python3
"""A separately composed portrait cut, using the same verified source edit."""
from render import *
def vertical(i):
    t=i/60
    im=Image.new('RGB',(1080,1920),PAPER)
    if t<2.5 or t>=17.5:
        card=frame(i).crop((450,240,1470,820)).resize((1080,614),Image.Resampling.LANCZOS)
        im.paste(card,(0,650)); return im
    j=next(k for k,s in enumerate(SHOTS) if s['start']<=t<s['end']); s=SHOTS[j]; u=t-s['start']; p=u/2.5
    brand(im,100,94,220)
    text(im,s['label'],(100,230),24,GREEN)
    text(im,s['title'],(94,288+round(16*(1-ease(u/.6)))),80)
    text(im,s['sub'],(100,492),30,'#737a75')
    screen=Image.open(R/'clips'/str(j)/f'{min(150,1+int(u*60)):04d}.jpg').convert('RGB')
    z=(1.05+.13*smooth(p)) if j==1 else (.96+.06*smooth(p))
    phone(im,screen,z,.5,ease(u/.75) if j==0 else 1,center=540,cy=1270,base=1130)
    return im
if __name__=='__main__':
    out=R/'output'
    sheet=Image.new('RGB',(1080,960),PAPER)
    for k,t in enumerate([1.4,3.8,6.7,9.4,11.5,13.7,16.2,18.7]):
        v=vertical(round(t*60));v.save(out/f'vertical-{t:04.1f}.jpg',quality=95)
        sheet.paste(v.resize((270,480),Image.Resampling.LANCZOS),((k%4)*270,(k//4)*480))
    sheet.save(out/'contact-sheet-vertical.jpg',quality=95)
    if '--preview' in __import__('sys').argv: raise SystemExit
    proc=sp.Popen([str(FF),'-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s','1080x1920','-r','60','-i','-','-i',str(R.parent/'audio/music.wav'),'-map','0:v','-map','1:a','-frames:v','1200','-t','20','-c:v','libx264','-preset','fast','-crf','17','-pix_fmt','yuv420p','-c:a','aac','-b:a','256k','-movflags','+faststart',str(out/'meadow-trailer-vertical.mp4')],stdin=sp.PIPE)
    for i in range(1200):
        proc.stdin.write(vertical(i).tobytes())
        if i%240==0: print(f'{i}/1200 portrait frames',flush=True)
    proc.stdin.close()
    if proc.wait(): raise RuntimeError('Encoding failed')
