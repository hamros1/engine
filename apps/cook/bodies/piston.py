"""The hiss of a machine body's step, ours: python3 apps/cook/bodies/piston.py data/free/files/piston.wav"""
import random, struct, wave, math, sys
r=random.Random(7); n=int(48000*.15); y=0; last=0; out=[]
for i in range(n):
    t=i/48000; w=r.uniform(-1,1)
    y+=.45*(w-y); h=y-last; last=y            # between 3 and 10 kHz
    out.append(h*min(1,t/.004)*math.exp(-t/.036)+.28*math.sin(2*math.pi*74*t)*math.exp(-t/.02))
k=32768*10**(-4/20)/max(map(abs,out))
f=wave.open(sys.argv[1],'wb'); f.setnchannels(1); f.setsampwidth(2); f.setframerate(48000)
f.writeframes(b''.join(struct.pack('<h',round(v*k)) for v in out)); f.close()
