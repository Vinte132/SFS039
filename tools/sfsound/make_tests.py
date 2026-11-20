import numpy as np, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sfsynth_analyze import write_wav
sr = 44100; rng = np.random.default_rng(1)
# Karplus-Strong pluck 196 Hz
N = int(1.5*sr); p = int(sr/196); buf = rng.uniform(-1,1,p); out = np.zeros(N)
for i in range(N):
    out[i] = buf[i % p]; buf[i % p] = 0.996*0.5*(buf[i % p] + buf[(i+1) % p])
write_wav("pluck.wav", out/np.abs(out).max()*0.8, sr)
# kick: pitch sweep + click
t = np.arange(int(0.6*sr))/sr; f = 50 + 150*np.exp(-t*30); ph = 2*np.pi*np.cumsum(f)/sr
k = np.sin(ph)*np.exp(-t*7) + rng.uniform(-1,1,len(t))*np.exp(-t*120)*0.5
write_wav("kick.wav", k/np.abs(k).max()*0.8, sr)
# bell: inharmonic partials
t = np.arange(int(2.5*sr))/sr; b = np.zeros_like(t)
for r,a,d in [(1,1,1.2),(2.76,0.6,2),(5.4,0.4,3),(8.93,0.25,4.5),(13.34,0.2,6),(0.56,0.3,0.8)]:
    b += a*np.sin(2*np.pi*440*r*t)*np.exp(-t*d)
write_wav("bell.wav", b/np.abs(b).max()*0.8, sr)
# laser zap: fast down chirp square-ish
t = np.arange(int(0.5*sr))/sr; f = 3000*np.exp(-t*8)+200; ph = 2*np.pi*np.cumsum(f)/sr
z = (np.sin(ph)+0.3*np.sin(3*ph))*np.exp(-t*4)
write_wav("laser.wav", z/np.abs(z).max()*0.8, sr)
