import math, random, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
from catalog import *
OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True)
S=600
BOLD='/usr/share/fonts/liberation/LiberationSans-Bold.ttf'
def hexc(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16) for i in (0,2,4))
def mix(a,b,t): return tuple(int(a[i]+(b[i]-a[i])*t) for i in range(3))
def grad(c1,c2,angle=90):
    im=Image.new('RGB',(S,S)); px=im.load()
    ca,sa=math.cos(math.radians(angle)),math.sin(math.radians(angle))
    for y in range(S):
        for x in range(S):
            t=((x-S/2)*ca+(y-S/2)*sa)/(S*0.71)*0.5+0.5
            px[x,y]=mix(c1,c2,min(1,max(0,t)))
    return im
def grain(im,amt=14,seed=0):
    r=random.Random(seed); n=Image.effect_noise((S,S),amt).convert('RGB')
    return ImageChops.add(ImageChops.subtract(im,Image.new('RGB',(S,S),(amt//2,)*3)),n.point(lambda v:v//6))
def blobs(im,cols,n,seed,blur=60,rmin=80,rmax=220):
    r=random.Random(seed); lay=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(lay)
    for i in range(n):
        x,y,rr=r.randint(0,S),r.randint(0,S),r.randint(rmin,rmax)
        d.ellipse((x-rr,y-rr,x+rr,y+rr),fill=cols[i%len(cols)]+(200,))
    lay=lay.filter(ImageFilter.GaussianBlur(blur))
    im.paste(lay,(0,0),lay); return im
def text(im,t,size=64,pos='bl',color=(255,255,255),sub=None):
    d=ImageDraw.Draw(im); f=ImageFont.truetype(BOLD,size)
    words=t.split(); lines=[]; cur=''
    for w in words:
        if d.textlength((cur+' '+w).strip(),font=f)>S-80: lines.append(cur); cur=w
        else: cur=(cur+' '+w).strip()
    lines.append(cur)
    y=S-50-len(lines)*size*1.05 - (40 if sub else 0)
    for l in lines:
        d.text((40,y),l,font=f,fill=color); y+=size*1.05
    if sub: d.text((42,y+8),sub,font=ImageFont.truetype(BOLD,26),fill=color+(0,) if False else mix(color,(0,0,0),0.15))
    return im

def synth_cover(c1,c2,seed):
    im=grad(c2,(10,0,25),90); d=ImageDraw.Draw(im)
    # sol a rayas
    cx,cy,R=S//2,int(S*0.48),170
    sun=Image.new('RGBA',(S,S)); sd=ImageDraw.Draw(sun)
    for y in range(cy-R,cy+R):
        t=(y-(cy-R))/(2*R); col=mix(hexc('#ffd166'),c1,t)
        w=int(math.sqrt(max(0,R*R-(y-cy)**2)))
        if t>0.5 and int((y-cy)/10)%2==0 and (y-cy)%10<int(2+t*8): continue
        sd.line((cx-w,y,cx+w,y),fill=col+(255,))
    im.paste(sun,(0,0),sun)
    hz=int(S*0.62); d.rectangle((0,hz,S,S),fill=(12,2,30))
    for i in range(14):
        y=hz+int((i/14)**2*(S-hz)); d.line((0,y,S,y),fill=c1,width=2)
    for k in range(-10,11):
        d.line((S/2+k*20,hz,S/2+k*90,S),fill=c1,width=2)
    return im
def indie_cover(c1,c2,seed):
    im=grad(c1,c2,100); d=ImageDraw.Draw(im); r=random.Random(seed)
    hz=int(S*0.66); d.rectangle((0,hz,S,S),fill=mix(c2,(0,0,0),0.4))
    # faro
    x=int(S*0.68); d.polygon([(x-28,hz),(x+28,hz),(x+14,hz-230),(x-14,hz-230)],fill=(245,240,230))
    for k in range(3): d.rectangle((x-30+k*3,hz-60-k*70,x+30-k*3,hz-40-k*70),fill=(200,60,50))
    d.rectangle((x-20,hz-262,x+20,hz-230),fill=(255,230,150))
    beam=Image.new('RGBA',(S,S)); bd=ImageDraw.Draw(beam)
    bd.polygon([(x,hz-246),(0,hz-330),(0,hz-170)],fill=(255,240,180,90)); beam=beam.filter(ImageFilter.GaussianBlur(6))
    im.paste(beam,(0,0),beam)
    for i in range(8): d.line((0,hz+12+i*22,S,hz+12+i*22),fill=mix(c1,c2,0.6),width=2)
    return grain(im,30,seed)
def lofi_cover(c1,c2,seed):
    im=grad(c2,mix(c2,c1,0.5),80); d=ImageDraw.Draw(im)
    # ventana con lluvia
    d.rounded_rectangle((120,90,480,430),radius=18,fill=mix(c2,(0,0,0),0.3),outline=c1,width=10)
    d.line((300,90,300,430),fill=c1,width=8); d.line((120,260,480,260),fill=c1,width=8)
    r=random.Random(seed)
    for i in range(70):
        x=r.randint(130,470); y=r.randint(100,420); d.line((x,y,x-4,y+16),fill=mix(c1,(255,255,255),0.3),width=2)
    d.ellipse((400,130,450,180),fill=(255,235,190))
    # taza
    d.rounded_rectangle((70,440,190,540),radius=14,fill=c1); d.ellipse((180,465,225,515),outline=c1,width=10)
    d.rectangle((0,535,S,S),fill=mix(c2,(0,0,0),0.5))
    return grain(blobs(im,[c1],0,seed),26,seed).filter(ImageFilter.GaussianBlur(0.6))
def dream_cover(c1,c2,seed):
    im=grad(c1,c2,135)
    im=blobs(im,[hexc('#ffd6e0'),hexc('#c3bef0'),hexc('#ffe5b4'),c1],9,seed,blur=55)
    d=ImageDraw.Draw(im); r=random.Random(seed)
    for i in range(40):
        x,y=r.randint(0,S),r.randint(0,S); rr=r.choice([1,2,2,3]); d.ellipse((x-rr,y-rr,x+rr,y+rr),fill=(255,255,255))
    return grain(im,18,seed)
def electro_cover(c1,c2,seed):
    im=grad((2,4,30),c2,90); d=ImageDraw.Draw(im)
    for k in range(18,0,-1):
        rr=k*18; col=mix(c2,c1,1-k/18)
        d.ellipse((S/2-rr,S/2-rr,S/2+rr,S/2+rr),outline=col,width=3)
    pts=[(x, S/2+math.sin(x/22)*70*math.exp(-((x-S/2)/170)**2)) for x in range(0,S,3)]
    glow=Image.new('RGBA',(S,S)); gd=ImageDraw.Draw(glow); gd.line(pts,fill=c1+(255,),width=14)
    im.paste(glow.filter(ImageFilter.GaussianBlur(10)),(0,0),glow.filter(ImageFilter.GaussianBlur(10)))
    d.line(pts,fill=(230,255,255),width=4)
    return im
def cumbia_cover(c1,c2,seed):
    im=grad(c1,c2,90); d=ImageDraw.Draw(im)
    d.ellipse((S/2-130,140,S/2+130,400),fill=(255,244,214))
    hz=330
    for i in range(9):
        y=hz+i*32; amp=8+i*2
        pts=[(x,y+math.sin(x/30+i)*amp) for x in range(0,S+10,6)]+[(S,S),(0,S)]
        d.polygon(pts,fill=mix(hexc('#118ab2'),hexc('#073b4c'),i/9))
    # palmera
    x0,y0=110,470
    d.line([(x0,y0),(x0+20,y0-160),(x0+50,y0-280)],fill=(30,20,40),width=16)
    for ang in range(0,360,45):
        a=math.radians(ang+10); d.line([(x0+50,y0-280),(x0+50+math.cos(a)*110,y0-280+math.sin(a)*60+30)],fill=(30,20,40),width=12)
    return grain(im,20,seed)
STYLE={'synth':synth_cover,'indie':indie_cover,'lofi':lofi_cover,'dream':dream_cover,'electro':electro_cover,'cumbia':cumbia_cover}

def save(im,name,q=86): im.save(f'{OUT}/{name}.jpg',quality=q,optimize=True,progressive=True)
for i,a in enumerate(ARTISTS):
    aid,name,style=a[0],a[1],a[2]; c1,c2=hexc(a[8]),hexc(a[9])
    save(STYLE[style](c1,c2,i),a[4])
    # retrato abstracto del artista
    im=grad(c2,c1,60); im=blobs(im,[c1,mix(c1,(255,255,255),0.4),c2],6,i+50,blur=40)
    d=ImageDraw.Draw(im); f=ImageFont.truetype(BOLD,200)
    ini=''.join(w[0] for w in name.split() if w[0].isupper())[:2]
    w=d.textlength(ini,font=f); d.text(((S-w)/2,S/2-120),ini,font=f,fill=(255,255,255))
    save(grain(im,16,i),aid)
for j,(pid,title,desc,_,c1,c2) in enumerate(PLAYLISTS+MIXES):
    im=grad(hexc(c1),hexc(c2),45+j*25); im=blobs(im,[hexc(c1),hexc(c2)],5,j+100,blur=70)
    save(text(grain(im,16,j),title,70),pid)
for j,(pid,title,desc,style) in enumerate(ESSENTIALS):
    a=[x for x in ARTISTS if x[2]==style][0]
    im=STYLE[style](hexc(a[8]),hexc(a[9]),j+300)
    ov=Image.new('RGBA',(S,S)); od=ImageDraw.Draw(ov); od.rectangle((0,S-200,S,S),fill=(0,0,0,130)); ov=ov.filter(ImageFilter.GaussianBlur(20))
    im.paste(ov,(0,0),ov)
    save(text(im,title.replace('Esencial: ',''),72,sub='ESENCIAL'),pid)
# portada de "Me gusta"
im=grad(hexc('#5b2bd8'),hexc('#c4e0e5'),135); d=ImageDraw.Draw(im)
cx,cy,s=S/2,S/2,7
pts=[(cx+s*16*math.sin(t)**3, cy-s*(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))) for t in [k/100*2*math.pi for k in range(100)]]
d.polygon(pts,fill=(255,255,255)); save(im,'LM')
print(len(os.listdir(OUT)))
