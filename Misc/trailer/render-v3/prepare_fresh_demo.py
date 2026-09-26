"""Preserve the used mock world, then prepare a fresh local recording world."""
import pathlib,subprocess as sp,os,time,math,shutil,json
from capture import SIM,D,B,sim,R
sp.run([SIM,'terminate',D,B],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
container=pathlib.Path(sp.check_output([SIM,'get_app_container',D,B,'data'],text=True).strip())
world=container/'Library/Application Support/meadow-mock.json'
backup=R/'raw/demo-before-fresh.json'
if backup.exists():raise SystemExit('Backup already exists; refusing to overwrite it.')
shutil.copy2(world,backup)
world.rename(world.with_name(f'meadow-mock-before-trailer-{int(time.time())}.json'))
sim('location',D,'set','43.6474,-79.4135')
sim('launch',D,B,env={**os.environ,'SIMCTL_CHILD_MEADOW_AUTOPILOT':'explore'})
time.sleep(10)
for east,north in [(60,45),(-90,20),(140,-60),(-40,-120),(110,130),(-150,-30),(30,170),(-70,90),(180,10),(-20,220),(220,-110),(-190,150)]:
    lat=43.6474+north/111111;lon=-79.4135+east/(111111*math.cos(math.radians(43.6474)))
    sim('location',D,'set',f'{lat},{lon}');time.sleep(3)
sim('location',D,'set','43.6474,-79.4135')
print('Fresh demo world prepared; original preserved at',backup,flush=True)
