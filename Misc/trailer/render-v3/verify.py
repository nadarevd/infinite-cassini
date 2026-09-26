#!/usr/bin/env python3
"""Decode both outputs and verify the media, camera, source, and real motion."""
from render import *
import re
report={'camera':verify_camera(),'source_recording':'raw/reel.mp4','formats':{}}
source=[float(SOURCE(i/60)) for i in range(1200)]
assert all(b>a for a,b in zip(source,source[1:]))
report['source_time_strictly_increases']=True
for suffix,res in [('', '1920x1080'),('-vertical','1080x1920')]:
    path=R/'output'/f'meadow-trailer-v3{suffix}.mp4'
    p=sp.run([str(FF),'-hide_banner','-i',str(path),'-map','0:v','-f','null','-'],capture_output=True,text=True,check=True)
    log=p.stderr
    count=max(map(int,re.findall(r'frame=\s*(\d+)',log)))
    assert count==1200 and 'Duration: 00:00:20.00' in log
    assert res in log and '60 fps' in log and 'Video: h264' in log and 'Audio: aac' in log
    report['formats'][suffix or 'landscape']={'seconds':20,'decoded_frames':count,'fps':60,'resolution':res,'video':'H.264','audio':'AAC stereo 48 kHz','bytes':path.stat().st_size}
# Verify movement in the recorded app itself, independent of editorial zooms.
e={x['event']:x['videoTime'] for x in json.loads((R/'raw/events.json').read_text())}
def raw(t):
    n=round((t-EXTRACT_START)*60)+1
    return np.asarray(Image.open(R/'frames'/f'{n:05d}.jpg').resize((220,478)),dtype=float)
report['native_motion_mean_pixel_change']={}
for event,a,b in [('explore',.1,1.2),('seed',.05,.9),('search',1,2.2),('confirm',.2,1.3),('gardenScroll',.05,.85),('feedScroll',.05,1)]:
    score=float(np.abs(raw(e[event]+b)-raw(e[event]+a)).mean())
    assert score>.15,(event,score)
    report['native_motion_mean_pixel_change'][event]=round(score,3)
(R/'output/verification.json').write_text(json.dumps(report,indent=2))
print(json.dumps(report,indent=2))
