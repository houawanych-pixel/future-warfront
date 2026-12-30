# Makes the sounds that weren't in the library: glass, doors, engines, the hook, the sniper. python3 tools/sfx.py
import numpy as np, subprocess, scipy.signal as S, scipy.io.wavfile as W
R=44100; r=np.random.default_rng(3)
t=lambda s: np.arange(int(R*s))/R
def bp(x,a,b,o=2): return S.sosfilt(S.butter(o,[a,b],'band',fs=R,output='sos'),x)
def lp(x,a,o=2): return S.sosfilt(S.butter(o,a,'low',fs=R,output='sos'),x)
def noise(s): return r.standard_normal(int(R*s))
def room(x,secs=0.5,k=0.25):
    n=noise(secs)*np.exp(-t(secs)*7/secs); return x+k*S.fftconvolve(x,lp(n,5000))[:len(x)]/12
def out(n,x,loop=False):
    x=x/np.abs(x).max()*0.9
    if not loop: x[-400:]*=np.linspace(1,0,400)
    W.write('/tmp/x.wav',R,(x*32767).astype(np.int16))
    subprocess.run(['ffmpeg','-y','-loglevel','error','-i','/tmp/x.wav','-ac','1','-b:a','96k','assets/audio/%s.mp3'%n],check=True); print(n,len(x)/R)
# glass: a sharp crack, then dozens of small ringing pieces landing over a second
T=t(1.7); x=bp(noise(1.7),1800,9000)*np.exp(-T*38)*1.6
for i in range(95):
    at=min(1.55,abs(r.normal(0,0.28))+ (r.random()*0.9 if i%3==0 else 0)); n=int(at*R); q=T[:len(T)-n]
    f=r.uniform(1900,8800); d=r.uniform(18,70); a=r.uniform(.1,.5)*np.exp(-at*1.6)
    x[n:]+=a*np.exp(-q*d)*(np.sin(2*np.pi*f*q)+.6*np.sin(2*np.pi*f*1.51*q+1)+.35*np.sin(2*np.pi*f*2.27*q))
out('glass_break',room(x))
# a powered door: latch, air, motor, soft stop
T=t(.75); x=bp(noise(.75),500,3500)*np.exp(-((T-.2)/.16)**2)*.6+bp(noise(.75),1200,6000)*np.exp(-T*90)*1.5
x+=np.sin(2*np.pi*np.cumsum(150+90*np.sin(np.pi*T/.75))/R)*np.exp(-((T-.25)/.2)**2)*.35
n=int(.45*R); x[n:]+=lp(noise(.75)[:len(x)-n],300)*np.exp(-T[:len(x)-n]*30)*5
out('door_open',room(x))
# engines: loops that join end to end
def loop(n,f,harm,rough,hiss):
    s=2.0; T=t(s); f=round(f*s)/s; x=np.zeros(len(T))
    for k,a in harm: x+=a*np.sin(2*np.pi*f*k*T+k*k*.7)
    x*=1+rough*np.sin(2*np.pi*round(f*.5*s)/s*T)
    h=np.fft.irfft(np.fft.rfft(noise(s))*np.interp(np.fft.rfftfreq(len(T),1/R),hiss[0],hiss[1]),len(T)); x+=h/h.std()*hiss[2]
    out(n,np.tanh(x*1.2),True)
loop('engine_car',46,[(1,.5),(2,.8),(3,.45),(4,.4),(6,.2),(9,.1)],.35,([0,80,900,4000,22000],[0,1,.5,.05,0],.12))
loop('engine_bike',92,[(1,.6),(2,.7),(3,.5),(5,.3),(7,.2),(11,.1)],.5,([0,200,2000,6000,22000],[0,1,.6,.08,0],.12))
loop('engine_hover',118,[(1,.4),(1.5,.3),(2,.3),(4,.12),(8.5,.07)],.12,([0,300,1500,7000,22000],[0,.5,1,.3,0],.3))
# the hook: a gas pop with the line running out, and the bite
T=t(.5); x=bp(noise(.5),300,5000)*np.exp(-T*26)*1.4+bp(noise(.5),2500,9000)*np.exp(-T*7)*.4*(1+np.sign(np.sin(2*np.pi*70*T)))
out('hook_fire',x)
T=t(.45); x=bp(noise(.45),800,6000)*np.exp(-T*70)
for f,d in ((620,14),(1370,18),(2210,24),(3870,30)): x+=.4*np.sin(2*np.pi*f*T)*np.exp(-T*d)
out('hook_hit',room(x,.4))
# sniper: crack, body, long tail rolling back off the buildings
T=t(2.4); x=noise(2.4)*np.exp(-T*160)*2+lp(noise(2.4),900)*np.exp(-T*13)*6+np.sin(2*np.pi*np.cumsum(55+130*np.exp(-T*30))/R)*np.exp(-T*11)*1.6
for a,k in ((.17,.35),(.31,.3),(.52,.22),(.83,.14)):
    n=int(a*R); x[n:]+=lp(noise(2.4)[:len(x)-n],1400)*np.exp(-T[:len(x)-n]*7)*k*3
out('sniper_shot',np.tanh(x*.9))
