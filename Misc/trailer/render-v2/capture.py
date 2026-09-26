#!/usr/bin/env python3
"""Record real simulator scenes. Uses only simctl, no UI stand-ins."""
import subprocess as sp, os, time, signal, pathlib, json, math
ROOT=pathlib.Path(__file__).resolve().parent
SIM='/Applications/Xcode.app/Contents/Developer/usr/bin/simctl'
D=os.environ.get('MEADOW_SIMULATOR','8DB07BE9-4738-4F8B-9DCE-43C4D36E5792')
B='com.dnadarevic.Meadow'
def sim(*args,**kw): return sp.run([SIM,*args],check=True,**kw)
def launch(scene):
    sp.run([SIM,'terminate',D,B],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
    sim('launch',D,B,env={**os.environ,'SIMCTL_CHILD_MEADOW_AUTOPILOT':scene})
if __name__=='__main__':
    import argparse
    a=argparse.ArgumentParser(); a.add_argument('--setup',action='store_true'); a.add_argument('--walk',action='store_true'); a.add_argument('--scene'); opt=a.parse_args()
    (ROOT/'raw').mkdir(exist_ok=True)
    if opt.setup:
        sim('install',D,str(ROOT.parents[2]/'build/trailer-dd/Build/Products/Debug-iphonesimulator/Meadow.app'))
        settings=json.dumps(dict(hasOnboarded=True,usesMeadowServer=False,analyticsEnabled=False,mapLook='meadow')).encode().hex()
        sim('spawn',D,'defaults','write',B,'meadow.settings','-data',settings)
        sim('privacy',D,'grant','location-always',B)
        sim('location',D,'set','43.6474,-79.4135')
        sim('status_bar',D,'override','--time','9:41','--batteryState','charged','--batteryLevel','100','--cellularBars','4','--wifiBars','3')
        launch('explore')
    if opt.walk:
        launch('explore'); time.sleep(8)
        for east,north in [(60,45),(-90,20),(-40,-120),(-150,-30),(-70,90),(30,170)]:
            lat=43.6474+north/111111; lon=-79.4135+east/(111111*math.cos(math.radians(43.6474)))
            sim('location',D,'set',f'{lat},{lon}'); time.sleep(5)
        sim('location',D,'set','43.6474,-79.4135')
    if opt.scene:
        scene=opt.scene
        sp.run([SIM,'terminate',D,B],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
        rec=sp.Popen([SIM,'io',D,'recordVideo','--codec','h264','--force',str(ROOT/'raw'/f'{scene}.mp4')])
        try:
            time.sleep(1); launch(scene); time.sleep(17)
        finally:
            rec.send_signal(signal.SIGINT); rec.wait(timeout=20)
        sim('io',D,'screenshot',str(ROOT/'raw'/f'{scene}.png'))
