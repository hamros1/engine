"""A hammer on hot iron on an anvil, ours: python3 apps/cook/bodies/clang.py data/free/files/clang.wav"""
import random, struct, wave, math, sys
r=random.Random(11); n=int(48000*.9); y=0; out=[]
# How high each partial of the anvil is, how loud, and how fast it fades. They are no multiples of each other, as in any thick block of steel
ring=((742,.55,9),(1187,.42,8),(2093,.50,5.5),(3341,.34,7),(4789,.22,11),(6620,.13,16))
for i in range(n):
    t=i/48000; w=r.uniform(-1,1); y+=.35*(w-y)
    v=sum(a*math.exp(-t*d)*math.sin(2*math.pi*f*t) for f,a,d in ring)
    v+=.9*(w-y)*math.exp(-t/.006)+.8*math.sin(2*math.pi*(96+60*math.exp(-t/.02))*t)*math.exp(-t/.05)     # the blow itself, and its weight
    out.append(v*min(1,t/.0006)*min(1,(n-i)/2400))
k=32768*10**(-4/20)/max(map(abs,out))
f=wave.open(sys.argv[1],'wb'); f.setnchannels(1); f.setsampwidth(2); f.setframerate(48000)
f.writeframes(b''.join(struct.pack('<h',round(v*k)) for v in out)); f.close()
