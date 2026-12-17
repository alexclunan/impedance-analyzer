"""Generate fixed-point test stimuli from saved post-CORDIC recordings."""
import zipfile
from pathlib import Path
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from functools import partial

ROOT=Path(__file__).resolve().parent
SOURCE=ROOT.parents[2]/'Data'/'20261209 (2).zip'
SCALE=2**46/1.646760258
def channel(path):
    return int(path.split('/')[-3].split('_')[0][1:]),int(path[-7])
def decode(path,archive=SOURCE):
    run,ch=channel(path)
    with zipfile.ZipFile(archive) as z, z.open(path) as f:
        n=0; values=[]
        while buf:=f.read(56*100000):
            x=np.frombuffer(buf,'>f8').reshape(-1,7)
            assert np.isfinite(x[:,:4]).all()
            values.append(x[::100,1:3].astype(float))
            n+=len(x)
    v=np.concatenate(values)
    # Estimated exponent for these two historical filter groups ONLY.
    g=18 if run<=4 else 23
    y=v*2.**(22-g)
    assert np.max(np.abs(y))<1
    return (run,ch,n,g,float(np.median(np.linalg.norm(v,axis=1))),v)
def a_vectors(archive=SOURCE):
    with zipfile.ZipFile(archive) as z:
        files=sorted([n for n in z.namelist() if n.endswith('.ziBin')],key=channel)
    with ThreadPoolExecutor(4) as pool:
        rows=list(pool.map(partial(decode,archive=archive),files))
    assert len(rows)==26 and sum(r[2] for r in rows)==193010567
    m={(r,c):value for r,c,n,g,value,v in rows}
    step=m[5,1]/m[4,1]
    print('500 kHz t5/t4 before and after assumed exponent correction:',step,step/32,flush=True)
    assert abs(step/32-1)<.025
    with open('a.txt','w') as out:
        for r,c,n,g,value,v in rows:
            x=v[np.linspace(0,len(v)-1,512,dtype=int)]
            q=np.rint(x*SCALE).astype(np.int64)
            expected=np.sign(q)*np.floor(abs(q)*2.**(22-g)+.5).astype(np.int64)
            for (i,j),(u,w) in zip(q,expected):
                print(g,i,j,u,w,file=out)

def basis(step):
    pos=np.arange(0,10000,step)
    lut=np.rint(32767*np.cos(2*np.pi*np.arange(10000)/10000)).astype('int64')
    theta=3*np.repeat(np.arange(1,11),2)[:,None]*pos
    theta[1::2]-=2500
    return 32767-lut[pos],lut[theta%10000]

def model(x,step=4,h=8,freeze=False,trim=0,phase_ticks=None):
    """Integer sample model. Inputs are signed FIR I and Q after normalization."""
    w,ref=basis(step)
    n=len(w)
    blocks=x.reshape(-1,n,2)
    dynamic=trim or phase_ticks is not None
    if dynamic:
        # Constant signed mHz offset. The RTL retains a signed remainder.
        j=np.arange(len(x),dtype=np.int64)
        phase=(j*step*3+np.sign(trim)*(j*step*abs(trim)//20000)
               if phase_ticks is None else phase_ticks)
        lut=np.rint(32767*np.cos(2*np.pi*np.arange(10000)/10000)).astype('int64')
        theta=np.repeat(np.arange(1,11),2)[:,None]*phase
        theta[1::2]-=2500
        ref=lut[theta%10000].reshape(20,-1,n).transpose(1,0,2)
    # Python ints for the MAC where the worst-case sum needs more than 64 bits.
    weighted=(((blocks>>10)-(blocks[:,:1]>>10))*w[None,:,None])>>16
    limit=int(abs(weighted).max())*32767*n
    sums=ref@(weighted.astype(object) if limit>=2**63 else weighted)
    coef=(((sums>>(25-(step.bit_length()-1)))*107374)>>18).astype('int64')
    out=blocks.copy()
    if len(blocks)>5:
        hist=np.lib.stride_tricks.sliding_window_view(coef[:-1],5,axis=0)
        middle=np.partition(hist,2,axis=-1)[...,2]
        if freeze: middle[:]=middle[0]
        waves=ref[5:,:2*h].transpose(0,2,1) if dynamic else ref[:2*h].T
        pred=waves@middle[:,:2*h]
        out[5:]=np.clip(blocks[5:]-(pred>>5),-2**47,2**47-1)
    return out.reshape(-1,2)

def b_vectors():
    # t12 F1, continuous section containing visible pulses. At 50 kS/s the
    # predictor advances by 4 grid steps regardless of the original source CIC.
    with zipfile.ZipFile(SOURCE) as z:
        name=next(n for n in z.namelist() if '/t12_' in n and n.endswith('Freq1.ziBin'))
        with z.open(name) as f:
            a=np.frombuffer(f.read(56*20000),'>f8').reshape(-1,7)
            assert np.max(np.diff(a[:,0]))<4e-5
            raw=np.rint(a[:,1:3]*SCALE/2).astype('int64')
    with open('b.txt','w') as f:
        for step,h,frozen,trim in [(4,8,0,0),(4,10,1,0),(8,10,0,0),(2,8,0,0),
                                   (1,10,0,0),(4,8,0,-133),(8,10,0,107)]:
            if step==4: x=raw
            else:
                t=np.arange(60000//step)*step/200000
                x=np.c_[2e11+2e9*np.sin(2*np.pi*60*t)+1e8*np.cos(2*np.pi*600*t),
                         -3e11+3e8*np.cos(2*np.pi*120*t)]
                x=np.rint(x).astype('int64')
            y=model(x,step,h,frozen,trim)
            print(step*1000,h,frozen,len(x),trim,file=f)
            np.savetxt(f,np.c_[x,y,np.full(len(x),trim)],fmt='%d')
        # Change sign during learning, and again after warmup. Include a
        # retained fractional tick at each update, without resetting the NCO.
        trim=np.repeat([0,299,-167,99,-240,0,15,-2],2500)
        phase=[]
        base=residual=0
        for correction in trim:
            phase.append(base)
            residual+=4*int(correction)
            carry=int(residual/20000)
            residual-=carry*20000
            base=(base+12+carry)%10000
        y=model(raw,phase_ticks=np.array(phase))
        print(4000,8,0,len(raw),0,file=f)
        np.savetxt(f,np.c_[raw,y,trim],fmt='%d')
