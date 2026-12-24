import math, random, struct, wave, sys
from multiprocessing import Pool
SR = 22050
NOTES = {'C':0,'C#':1,'D':2,'D#':3,'E':4,'F':5,'F#':6,'G':7,'G#':8,'A':9,'A#':10,'B':11}
MAJ = [0,2,4,5,7,9,11]; MIN = [0,2,3,5,7,8,10]
def f(m): return 440*2**((m-69)/12)

# (name, root, scale, bpm, progression degrees, style, seconds)
TRACKS = [
 ('t01','A',MIN,96,[0,5,2,6],'synth',42),
 ('t02','E',MIN,84,[0,3,5,4],'indie',40),
 ('t03','D',MAJ,72,[0,4,5,3],'lofi',44),
 ('t04','F',MAJ,100,[0,5,3,4],'dream',40),
 ('t05','C',MIN,118,[0,6,5,6],'electro',40),
 ('t06','G',MAJ,92,[0,4,5,3],'cumbia',40),
 ('t07','B',MIN,80,[0,5,3,4],'lofi',44),
 ('t08','C',MAJ,110,[0,3,4,4],'indie',38),
 ('t09','F#',MIN,124,[0,5,6,4],'electro',40),
 ('t10','D',MIN,88,[0,6,3,4],'synth',42),
 ('t11','A',MAJ,76,[0,2,3,4],'dream',44),
 ('t12','E',MAJ,96,[0,4,3,4],'cumbia',40),
]

def chord(root, scale, deg):
    out=[]
    for k in (0,2,4,6 if random.random()<0.5 else 4):
        idx=deg+k; o=idx//7
        out.append(root+scale[idx%7]+12*o)
    return out

def render(spec):
    name, key, scale, bpm, prog, style, secs = spec
    random.seed(name)
    n = SR*secs
    L=[0.0]*n
    beat=60/bpm; bar=4*beat
    root=48+NOTES[key]
    nbars=int(secs/bar)+1
    def add(start, dur, freq, amp, kind, a=0.01, r=0.2):
        s0=int(start*SR); s1=min(n,int((start+dur+r)*SR))
        w=2*math.pi*freq/SR; ph=0.0
        for i in range(s0,s1):
            t=(i-s0)/SR
            env = min(1,t/a) if t<a else (1.0 if t<dur else max(0,1-(t-dur)/r))
            if kind=='pad':
                v=math.sin(ph)+0.5*math.sin(2*ph+0.3)+0.25*math.sin(3*ph)+0.6*math.sin(ph*1.004)
                v*=0.4
            elif kind=='pluck':
                env*=math.exp(-t*5)
                v=math.sin(ph)+0.3*math.sin(2*ph)+0.15*math.sin(3*ph)
            elif kind=='bass':
                v=math.sin(ph)+0.2*math.sin(2*ph)
            elif kind=='lead':
                v=math.sin(ph+0.8*math.sin(2*ph))*(1+0.1*math.sin(t*30))
            else: v=math.sin(ph)
            L[i]+=v*env*amp
            ph+=w
    def kick(start, amp=0.9):
        s0=int(start*SR)
        for i in range(s0,min(n,s0+int(0.3*SR))):
            t=(i-s0)/SR
            L[i]+=math.sin(2*math.pi*(50*t+90*(1-math.exp(-t*30))/30))*math.exp(-t*12)*amp
    def noise(start, dur, amp, dec):
        s0=int(start*SR); prev=0
        for i in range(s0,min(n,s0+int(dur*SR))):
            t=(i-s0)/SR; x=random.uniform(-1,1)
            hp=x-prev; prev=x
            L[i]+=hp*math.exp(-t*dec)*amp
    melody_scale=[root+24+scale[i%7]+12*(i//7) for i in range(10)]
    for b in range(nbars):
        t0=b*bar
        if t0>=secs: break
        c=chord(root+12, scale, prog[b%len(prog)])
        padamp = {'dream':0.11,'lofi':0.08,'synth':0.09}.get(style,0.06)
        for m in c: add(t0, bar*0.95, f(m), padamp, 'pad', a=0.4 if style in('dream','lofi') else 0.05, r=0.5)
        bassn=root-12+scale[prog[b%len(prog)]%7]
        if style=='cumbia':
            for k in range(4):
                add(t0+k*beat, beat*0.4, f(bassn+(7 if k%2 else 0)), 0.32,'bass',r=0.05)
        elif style=='electro':
            for k in range(8):
                add(t0+k*beat/2+beat/4, beat*0.2, f(bassn), 0.3,'bass',r=0.03)
        else:
            add(t0, beat*1.8, f(bassn), 0.34,'bass'); add(t0+2*beat, beat*1.6, f(bassn), 0.3,'bass')
        # arpeggio
        steps = 8 if style in ('synth','electro','dream') else 4
        if b>=1:
            for k in range(steps*2 if style=='synth' else steps):
                st=steps*2 if style=='synth' else steps
                add(t0+k*bar/st, bar/st*0.5, f(c[k%len(c)]+12), 0.09,'pluck',r=0.15)
        # melody in middle section
        if nbars//4 <= b < nbars-1 and style!='lofi' or (style=='lofi' and b%2==1):
            pos=0.0
            while pos<4:
                d=random.choice([0.5,0.5,1,1,1.5,2]) if style!='electro' else random.choice([0.25,0.5,0.5])
                if random.random()<0.8:
                    add(t0+pos*beat, d*beat*0.8, f(random.choice(melody_scale[:8])), 0.12,'lead',a=0.02,r=0.15)
                pos+=d
        # drums
        if b==0 and style in('dream','lofi'): continue
        for k in range(4):
            bt=t0+k*beat
            if style=='cumbia':
                kick(bt,0.6); noise(bt+beat/2, 0.08,0.25,40); noise(bt+beat*0.75,0.05,0.18,60)
                if k%2: noise(bt,0.15,0.3,20)
            elif style=='electro':
                kick(bt); noise(bt+beat/2,0.05,0.25,60)
                if k%2: noise(bt,0.2,0.35,18)
            else:
                if k in (0,2) or (style=='indie' and k==3 and b%2): kick(bt,0.75 if style!='lofi' else 0.55)
                if k in (1,3): noise(bt,0.2,0.3 if style!='lofi' else 0.18,18)
                noise(bt,0.04,0.12,80); noise(bt+beat/2,0.04,0.1,80)
    # lowpass (lofi/dream warmer) + fades + normalize
    alpha={'lofi':0.35,'dream':0.5}.get(style,0.75)
    y=0.0
    for i in range(n):
        y+=alpha*(L[i]-y); L[i]=y
    fade=int(2*SR)
    for i in range(fade):
        L[i]*=i/fade; L[n-1-i]*=i/fade
    pk=max(abs(v) for v in L) or 1
    g=0.89/pk
    with wave.open(f'{name}.wav','wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h',int(math.tanh(v*g*1.2)/math.tanh(1.2)*32000)) for v in L))
    return name
if __name__=='__main__':
    with Pool() as p: print(p.map(render, TRACKS))
