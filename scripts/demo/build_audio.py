import os, subprocess, sys
from multiprocessing import Pool
import synth
from catalog import *
OUT = sys.argv[1]
specs=[]
for a in ARTISTS:
    for i,_ in enumerate(a[7]):
        key, mode, bpm = STYLE_KEYS[a[2]][i]
        specs.append((f'{a[0]}-{i}', key, synth.MAJ if mode=='maj' else synth.MIN, bpm, PROGS[mode][i], a[2], SECS[i]))
def job(s):
    synth.render(s); n=s[0]
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',f'{n}.wav','-af','highpass=f=30,aecho=0.8:0.7:60:0.15,loudnorm=I=-15:TP=-1.5','-ar','44100','-ac','2','-b:a','96k',f'{OUT}/{n}.mp3'],check=True)
    os.remove(f'{n}.wav')
if __name__=='__main__':
    os.makedirs(OUT, exist_ok=True)
    with Pool() as p: p.map(job, specs)
