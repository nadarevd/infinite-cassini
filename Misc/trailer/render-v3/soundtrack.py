#!/usr/bin/env python3
"""Original 120 BPM electronic cue. Deterministic synthesis, no samples."""
import numpy as np, wave, pathlib
R=pathlib.Path(__file__).resolve().parent; SR=48000; N=SR*20
out=np.zeros((N,2),dtype=np.float64); rng=np.random.default_rng(1717)
def hz(m):return 440*2**((m-69)/12)
def add(s,start,amp=1,pan=0):
    i=round(start*SR); n=min(len(s),N-i)
    if n<=0:return
    out[i:i+n,0]+=s[:n]*amp*np.sqrt((1-pan)/2)
    out[i:i+n,1]+=s[:n]*amp*np.sqrt((1+pan)/2)
def pluck(m,start,amp=.14,pan=0,dec=.16):
    t=np.arange(int(SR*.9))/SR; f=hz(m)
    s=np.sin(2*np.pi*f*t+1.8*np.exp(-t/.045)*np.sin(2*np.pi*2*f*t))
    s+=.18*np.sin(2*np.pi*f*2*t)
    s*=np.minimum(t/.003,1)*np.exp(-t/dec)
    add(s,start,amp,pan);add(s,start+.1875,amp*.16,-pan);add(s,start+.375,amp*.08,pan)
def kick(start,amp=.6):
    t=np.arange(int(SR*.34))/SR
    phase=2*np.pi*(48*t+100*.027*(1-np.exp(-t/.027)))
    s=np.sin(phase)*np.exp(-t/.092)+rng.normal(0,.16,len(t))*np.exp(-t/.003)
    add(s,start,amp)
def hat(start,amp=.075,opened=False):
    t=np.arange(int(SR*(.15 if opened else .055)))/SR
    noise=rng.normal(0,1,len(t)); noise=np.r_[0,np.diff(noise)]
    add(noise*np.exp(-t/(.04 if opened else .011)),start,amp,(-.3 if opened else .25))
def clap(start):
    t=np.arange(int(SR*.16))/SR; noise=rng.normal(0,1,len(t))
    env=sum(np.where(t>=d,np.exp(-np.maximum(t-d,0)/.013),0) for d in [0,.009,.017])
    add(noise*env,start,.10)
def bass(m,start):
    t=np.arange(int(SR*.32))/SR;f=hz(m)
    s=(np.sin(2*np.pi*f*t)+.28*np.sin(2*np.pi*2*f*t)+.12*np.sin(2*np.pi*3*f*t))
    add(s*np.minimum(t/.012,1)*np.exp(-t/.14),start,.26)
# Ten two-second bars; syncopated pentatonic hook in A major.
roots=[45,45,42,42,38,38,40,40,45,45]
hook=[76,81,78,85,83,78,81,76]
for b in range(10):
    root=roots[b]; base=b*2
    for beat in range(4):
        t=base+beat*.5
        if t<18.5:kick(t,.5 if b==0 else .6)
        if beat%2 and t<18.5:clap(t)
        if t<18.5:
            bass(root,t+.25);hat(t+.25,.06,True);hat(t,.037)
            if b>0:hat(t+.375,.023)
    for k in range(8):
        if k in [0,2,3,5,6]:pluck(hook[(k+b%3)%8],base+k*.25,.12,(-.35 if k%2 else .35),.12)
    chord=[root+24,root+28,root+31,root+35]
    for m in chord:pluck(m,base+.5,.042,0,.28)
# Short, original air swishes follow camera accelerations.
for at in [1,3.5,6.75,10.5,13.75,16.75]:
    t=np.arange(int(SR*.22))/SR
    noise=rng.normal(0,1,len(t));noise=np.convolve(noise,np.ones(6)/6,mode='same')
    add(noise*np.sin(np.pi*t/.22)**2,at,.13,-.3)
    add(noise*np.sin(np.pi*t/.22)**2,at+.035,.1,.5)
# Final resolve, then a short musical tail rather than an abrupt stop.
for k,m in enumerate([57,64,69,73,76,81]):pluck(m,17.0+k*.032,.14,k/6-.5,.65)
t=np.arange(N)/SR
fade=np.minimum(t/.015,1)*np.clip((20-t)/.5,0,1)
out=np.tanh(out*1.3)*fade[:,None]
out/=max(1,np.max(np.abs(out))/.86)
with wave.open(str(R/'original-raw.wav'),'wb') as w:
    w.setnchannels(2);w.setsampwidth(2);w.setframerate(SR);w.writeframes((out*32767).astype('<i2').tobytes())
