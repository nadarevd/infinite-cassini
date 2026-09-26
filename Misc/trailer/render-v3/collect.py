import sys, pathlib, time, math
sys.path.insert(0,str(pathlib.Path(__file__).parent))
from capture import sim,D,B
import subprocess as sp,os
sp.run(['/Applications/Xcode.app/Contents/Developer/usr/bin/simctl','terminate',D,B],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
sim('launch',D,B,env={**os.environ,'SIMCTL_CHILD_MEADOW_AUTOPILOT':'explore'})
time.sleep(4)
for east,north in [(140,-60),(110,130),(180,10),(-20,220),(220,-110),(-190,150)]:
    lat=43.6474+north/111111;lon=-79.4135+east/(111111*math.cos(math.radians(43.6474)))
    sim('location',D,'set',f'{lat},{lon}');time.sleep(3)
sim('location',D,'set','43.6474,-79.4135')
