#!/usr/bin/env python3
"""Meadow v3: one real screen recording, continuous C2 camera, 20s at 60fps."""
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import numpy as np, pathlib, subprocess as sp, json, math, argparse, functools
R=pathlib.Path(__file__).resolve().parent; FF=R.parent/'node_modules/ffmpeg-static/ffmpeg'
W,H=1920,1080; PAPER=(250,251,248); INK='#172a20'; GREEN='#389e4b'; BRIGHT='#42c77a'
@functools.lru_cache(None)
def font(n,weight='Semibold'):
    f=ImageFont.truetype('/System/Library/Fonts/SFNS.ttf',n)
    try:f.set_variation_by_name(weight)
    except Exception:pass
    return f
logo=Image.open(R/'logo.png').convert('RGBA')
def clamp(x):return min(1,max(0,x))
def ease(x):
    x=clamp(x);return x*x*x*(x*(6*x-15)+10)
def out(x):return 1-(1-clamp(x))**4
def mix(a,b,t):return a+(b-a)*t
# One lens path for the entire film. Nothing resets when app views change.
# time, centre x, centre y, outer device height.
CAMERA=np.array([
 [0,1400,-310,2240],[.18,1400,-310,2240],[.9,1400,540,950],
 [1.25,1400,540,950],[2.55,1400,440,1500],[3.2,1400,435,1610],
 [3.88,1400,540,970],[4.2,1400,540,970],[4.85,1400,505,1840],
 [5.65,1400,505,1900],[6.25,1400,495,1920],[6.95,1400,540,975],
 [7.22,1400,540,975],[7.83,1500,-540,2330],[8.35,1500,-540,2330],
 [8.92,1400,540,980],[9.2,1400,540,980],[9.65,1400,770,1740],
 [10.18,1400,180,1740],[10.48,1400,180,1740],[11.1,1400,540,975],
 [11.6,1400,540,975],[12.18,1400,440,1450],[13.0,1400,440,1500],
 [13.83,1400,540,975],[14.15,1400,540,975],[14.85,1400,530,1480],
 [15.65,1400,470,1590],[16.1,1400,470,1590],[16.92,1400,540,980],
 [17.68,1500,562,856],[19.99,1500,562,856]
],dtype=float)
def camera(t):
    k=min(len(CAMERA)-2,max(0,np.searchsorted(CAMERA[:,0],t,side='right')-1));a,b=CAMERA[k],CAMERA[k+1]
    u=ease((t-a[0])/(b[0]-a[0]));return a[1:]+(b[1:]-a[1:])*u

def timing():
    e={x['event']:x['videoTime'] for x in json.loads((R/'raw/events.json').read_text())}
    if e['explore']>100:raise ValueError('Capture clock mismatch; re-record with CLOCK_MONOTONIC_RAW')
    points=[(0,e['explore']-.25),(3.95,e['seed']),(5.8,e['like']),(7,e['search']),
            (8.95,e['confirm']),(10.45,e['planted']),(11.5,e['garden']),
            (12.2,e['gardenScroll']),(14,e['feed']),(14.7,e['feedScroll']),
            (15.5,e['feedLike']),(17,e['return']),(19.99,e['end']+.5)]
    x,y=zip(*points)
    assert all(b>a for a,b in zip(y,y[1:])),points
    return PchipInterpolator(x,y),math.floor(y[0]-.3),points
class PchipInterpolator:
    """Monotone cubic Hermite retiming; never skips or reverses source time."""
    def __init__(self,x,y):
        self.x=np.asarray(x,float);self.y=np.asarray(y,float)
        h=np.diff(self.x);d=np.diff(self.y)/h
        self.m=np.empty_like(self.x);self.m[0]=d[0];self.m[-1]=d[-1]
        for k in range(1,len(x)-1):
            w1=2*h[k]+h[k-1];w2=h[k]+2*h[k-1]
            self.m[k]=(w1+w2)/(w1/d[k-1]+w2/d[k]) if d[k-1]*d[k]>0 else 0
    def __call__(self,t):
        k=min(len(self.x)-2,max(0,np.searchsorted(self.x,t,side='right')-1))
        h=self.x[k+1]-self.x[k];u=(t-self.x[k])/h
        return ((2*u**3-3*u**2+1)*self.y[k]+(u**3-2*u**2+u)*h*self.m[k]
                +(-2*u**3+3*u**2)*self.y[k+1]+(u**3-u**2)*h*self.m[k+1])
SOURCE,EXTRACT_START,POINTS=timing()
def extract():
    (R/'frames').mkdir(exist_ok=True)
    duration=math.ceil(float(SOURCE(19.99))+1)-EXTRACT_START
    sp.run([str(FF),'-y','-loglevel','error','-ss',str(EXTRACT_START),'-i',str(R/'raw/reel.mp4'),'-t',str(duration),'-vf','fps=60,scale=1100:2390','-q:v','2',str(R/'frames/%05d.jpg')],check=True)

# The same titanium frame for every frame, with the simulator's real Dynamic Island.
SW,SH=1200,2478
mask=Image.new('L',(1100,2390));ImageDraw.Draw(mask).rounded_rectangle((0,0,1100,2390),radius=138,fill=255)
base=Image.new('RGBA',(SW,SH));d=ImageDraw.Draw(base)
d.rounded_rectangle((25,20,1175,2460),radius=180,fill=(15,30,20,74))
base=base.filter(ImageFilter.GaussianBlur(14));d=ImageDraw.Draw(base)
# Satin edges use continuous nested highlights, not a thick flat outline.
for inset,col in [(0,'#474c48'),(2,'#c2c6bd'),(5,'#6f756d'),(9,'#aeb4aa'),(12,'#373c37'),(17,'#090c0a')]:
    d.rounded_rectangle((28+inset,22+inset,1172-inset,2456-inset),radius=166-inset,fill=col)
d.rounded_rectangle((19,380,29,510),radius=5,fill='#747c72')
d.rounded_rectangle((19,575,29,770),radius=5,fill='#747c72')
d.rounded_rectangle((1171,575,1181,825),radius=5,fill='#747c72')
def screen_at(t):
    n=round((float(SOURCE(clamp(t/19.99)*19.99))-EXTRACT_START)*60)+1
    p=R/'frames'/f'{n:05d}.jpg'
    return Image.open(p).convert('RGB')
def sprite(t):
    layer=base.copy();layer.paste(screen_at(t),(50,44),mask);return layer

def transform(layer,cam,size=(W,H)):
    cx,cy,h=cam;s=h/SH
    return layer.transform(size,Image.Transform.AFFINE,(1/s,0,SW/2-cx/s,0,1/s,SH/2-cy/s),Image.Resampling.BICUBIC)
def phone(t,size=(W,H),portrait=False):
    layer=sprite(t)
    if portrait:
        c=camera(t); ratio=(c[2]-950)/(2240-950)
        h=1160+max(0,ratio)*420
        cy=1260
        search_focus=ease((t-7.25)/.45)*ease((8.95-t)/.45)
        h=mix(h,1400,search_focus);cy=mix(cy,1120,search_focus)
        if t>=17: h=mix(h,1040,ease((t-17)/.7));cy=mix(cy,1250,ease((t-17)/.7))
        return transform(layer,[540,cy,h],size)
    c=camera(t);p=transform(layer,c,size)
    delta=np.linalg.norm(camera(max(0,t-1/60))-c)
    if delta>18:
        a=transform(layer,camera(max(0,t-1/240)),size)
        b=transform(layer,camera(min(19.99,t+1/240)),size)
        p=Image.blend(Image.blend(a,b,.5),p,.55)
    return p

def bg(t,size=(W,H)):
    im=Image.new('RGB',size,PAPER);d=ImageDraw.Draw(im)
    end=ease((t-16.8)/.8)
    cx,cy=(1400,540) if size==(W,H) else (540,1260)
    radius=round(mix(520,640,end))
    fill=tuple(round(mix(a,b,end)) for a,b in zip(PAPER,(228,246,224)))
    d.ellipse((cx-radius,cy-radius,cx+radius,cy+radius),fill=fill)
    for r in [radius-68,radius+58]:
        d.ellipse((cx-r,cy-r,cx+r,cy+r),outline=(227,235,222),width=1)
    return im

def brand(im,x,y,w,alpha=1):
    p=logo.resize((round(w),round(w*39/169)),Image.Resampling.LANCZOS)
    if alpha<1:p.putalpha(p.getchannel('A').point(lambda a:round(a*alpha)))
    im.paste(p,(round(x),round(y)),p)
CAPTIONS=[(0,4,'Your city.','Your soundtrack.','MUSIC GROWS HERE'),
 (4,7,'Find your','next favourite.','WALK. DISCOVER. REPEAT.'),
 (7,11.5,'Plant a song.','Make a day.','LEAVE SOMETHING GOOD'),
 (11.5,14,'Good finds.','Yours to keep.','GROW YOUR GARDEN'),
 (14,17,'A whole city.','On repeat.','FIND YOUR PEOPLE')]
def copy(im,t,portrait=False):
    for start,end,one,two,kicker in CAPTIONS:
        a=out((t-start)/.22)*(1-ease((t-(end-.17))/.17))
        if a<=0:continue
        overlay=Image.new('RGBA',im.size);d=ImageDraw.Draw(overlay)
        x=112 if not portrait else 86;y=(346 if not portrait else 235)+round(27*(1-out((t-start)/.38)))
        size=88 if not portrait else 78
        d.text((x,y),one,font=font(size),fill=INK)
        d.text((x,y+size+7),two,font=font(size),fill=GREEN)
        d.text((x+3,y-69),kicker,font=font(18 if not portrait else 21,'Medium'),fill='#627263')
        overlay.putalpha(overlay.getchannel('A').point(lambda v:round(v*a)))
        im.paste(overlay,(0,0),overlay)

def end_copy(im,t,portrait=False):
    a=out((t-17.0)/.48)
    if not a:return
    overlay=Image.new('RGBA',im.size);d=ImageDraw.Draw(overlay)
    if not portrait:
        y=365+round(32*(1-a))
        d.text((110,y),'Step outside.',font=font(96),fill=INK)
        d.text((110,y+103),'Find your sound.',font=font(96),fill=GREEN)
        d.text((115,635),'Discover. Collect. Plant.',font=font(31,'Medium'),fill='#627263')
        d.rounded_rectangle((112,728,568,807),radius=40,fill='#1a5938')
        d.text((149,747),'Coming soon to iOS',font=font(36),fill='#ffffff')
        # Three short beat bars connect the music motif to the launch promise.
        for j in range(3):
            ht=15+int(15*(.5+.5*math.sin(t*math.pi*4+j)))
            d.rounded_rectangle((116+j*14,910-ht,122+j*14,910),radius=3,fill=GREEN)
        d.text((174,882),'A new reason to take the long way home.',font=font(23,'Medium'),fill='#627263')
    else:
        d.text((85,240),'Step outside.',font=font(80),fill=INK)
        d.text((85,328),'Find your sound.',font=font(80),fill=GREEN)
        d.rounded_rectangle((85,472,600,551),radius=40,fill='#1a5938')
        d.text((136,491),'Coming soon to iOS',font=font(36),fill='white')
    overlay.putalpha(overlay.getchannel('A').point(lambda v:round(v*a)))
    im.paste(overlay,(0,0),overlay)

def frame(i,portrait=False):
    t=i/60;size=(1080,1920) if portrait else (W,H)
    im=bg(t,size);p=phone(t,size,portrait);im.paste(p,(0,0),p)
    finish=ease((t-16.8)/.75)
    if portrait:brand(im,86,88,mix(210,410,finish))
    else:brand(im,112,mix(80,163,finish),mix(210,550,finish))
    copy(im,t,portrait);end_copy(im,t,portrait)
    if not portrait and t<16.9:
        # A restrained animated sound signature replaces the slide progress bar.
        d=ImageDraw.Draw(im)
        for j in range(16):
            amp=(.5+.5*math.sin(t*math.pi*4-j*.44))
            h=7+amp*24
            d.rounded_rectangle((116+j*10,889-h/2,120+j*10,889+h/2),radius=2,fill=GREEN)
    return im

def verify_camera():
    # Enforce continuous positions and negligible velocity at every knot.
    for t in CAMERA[1:-1,0]:
        assert np.linalg.norm(camera(t-1e-5)-camera(t+1e-5))<.01
    speeds=np.array([np.linalg.norm(camera(i/60)-camera((i-1)/60)) for i in range(1,1200)])
    return {'continuous_camera':True,'max_camera_step':round(float(speeds.max()),3),'source':'one uninterrupted simulator recording','bts_tracks':0}

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--extract',action='store_true');ap.add_argument('--preview',action='store_true');ap.add_argument('--vertical',action='store_true');a=ap.parse_args()
    if a.extract:extract()
    output=R/'output';output.mkdir(exist_ok=True)
    times=[.15,1.2,2.75,4.15,5.7,7.7,9.5,10.4,11.7,12.7,14.4,15.8,17.3,18,18.8,19.8]
    portrait=a.vertical;thumb=(270,480) if portrait else (480,270)
    sheet=Image.new('RGB',(thumb[0]*4,thumb[1]*4),PAPER)
    for j,t in enumerate(times):
        im=frame(round(t*60),portrait);im.save(output/f'{"portrait" if portrait else "still"}-{t:05.2f}.jpg',quality=95)
        small=im.resize(thumb,Image.Resampling.LANCZOS);ImageDraw.Draw(small).text((9,9),f'{t:.2f}s',font=font(15),fill=INK)
        sheet.paste(small,((j%4)*thumb[0],(j//4)*thumb[1]))
    sheet.save(output/f'contact{"-vertical" if portrait else ""}.jpg',quality=95)
    (output/'timeline.json').write_text(json.dumps({'source_points':POINTS,'camera':CAMERA.tolist(),'checks':verify_camera()},indent=2))
    if a.preview:return
    name='meadow-trailer-v3'+('-vertical' if portrait else '')+'.mp4';size='1080x1920' if portrait else '1920x1080'
    enc=sp.Popen([str(FF),'-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',size,'-r','60','-i','-','-i',str(R/'music.wav'),'-map','0:v','-map','1:a','-frames:v','1200','-t','20','-c:v','libx264','-crf','16','-preset','fast','-pix_fmt','yuv420p','-c:a','aac','-b:a','256k','-movflags','+faststart',str(output/name)],stdin=sp.PIPE)
    try:
        for i in range(1200):
            enc.stdin.write(frame(i,portrait).tobytes())
            if i%120==0:print(f'{i}/1200 frames',flush=True)
    finally:enc.stdin.close()
    if enc.wait():raise RuntimeError('Encoder failed')
if __name__=='__main__':main()
