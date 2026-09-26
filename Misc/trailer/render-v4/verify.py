from render import *
import re,json
report={}
for suffix,res in [('', '1920x1080'),('-vertical','1080x1920')]:
    path=R/'output'/f'meadow-trailer-v4{suffix}.mp4'
    log=sp.run([str(FF),'-hide_banner','-i',str(path),'-map','0:v','-f','null','-'],capture_output=True,text=True,check=True).stderr
    count=max(map(int,re.findall(r'frame=\s*(\d+)',log)))
    assert count==1200 and 'Duration: 00:00:20.00' in log and res in log and '60 fps' in log and 'Video: h264' in log and 'Audio: aac' in log
    report[suffix or 'landscape']={'frames':count,'seconds':20,'resolution':res,'fps':60,'bytes':path.stat().st_size}
    sp.run([str(FF),'-y','-loglevel','error','-ss','18.5','-i',str(path),'-frames:v','1',str(R/'output'/f'encoded-end{suffix}.jpg')],check=True)
(R/'output/verification.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
