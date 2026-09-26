#!/usr/bin/env python3
"""One continuous real-app take; edits are timed from the app's own event log."""
import subprocess as sp, pathlib, os, time, signal, json, shutil
R=pathlib.Path(__file__).resolve().parent
SIM='/Applications/Xcode.app/Contents/Developer/usr/bin/simctl'
D=os.environ.get('MEADOW_SIMULATOR','8DB07BE9-4738-4F8B-9DCE-43C4D36E5792'); B='com.dnadarevic.Meadow'
def sim(*args,**kw): return sp.run([SIM,*args],check=True,**kw)
if __name__=='__main__':
    (R/'raw').mkdir(exist_ok=True)
    sim('ui',D,'appearance','dark')
    sim('location',D,'set','43.6474,-79.4135')
    sim('status_bar',D,'override','--time','9:41','--batteryState','charged','--batteryLevel','100','--cellularBars','4','--wifiBars','3')
    sp.run([SIM,'terminate',D,B],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
    container=pathlib.Path(sp.check_output([SIM,'get_app_container',D,B,'data'],text=True).strip())
    eventfile=container/'tmp/trailer-events.jsonl'
    before=eventfile.stat().st_size if eventfile.exists() else 0
    record=sp.Popen([SIM,'io',D,'recordVideo','--codec','h264','--force',str(R/'raw/reel.mp4')],stderr=sp.PIPE,text=True)
    try:
        while True:
            line=record.stderr.readline(); print(line.strip(),flush=True)
            if 'Recording started' in line: break
            if record.poll() is not None: raise RuntimeError('Recording failed')
        epoch=time.clock_gettime(time.CLOCK_MONOTONIC_RAW)
        time.sleep(.7)
        sim('launch',D,B,env={**os.environ,'SIMCTL_CHILD_MEADOW_AUTOPILOT':'reel'})
        for i in range(43):
            time.sleep(1)
            if i%10==0: print(f'Capturing continuous walkthrough: {i}s',flush=True)
            if eventfile.exists():
                with eventfile.open('rb') as f:
                    f.seek(before)
                    latest = f.read().splitlines()
                if latest and json.loads(latest[-1])['event'] == 'end':
                    time.sleep(1.2)
                    break
    finally:
        record.send_signal(signal.SIGINT)
        _,err=record.communicate(timeout=20); print(err)
    events=[]
    with eventfile.open('rb') as f:
        f.seek(before)
        for line in f:
            e=json.loads(line); e['videoTime']=e['uptime']-epoch; events.append(e)
    (R/'raw/events.json').write_text(json.dumps(events,indent=2))
    sim('io',D,'screenshot',str(R/'raw/end.png'))
    print(json.dumps(events,indent=2))
