"""December regression. Uses archived board time and the original candidate times.
Run from any directory. This reads the ZIP and writes only the requested JSON."""
import argparse,csv,json,zipfile
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from vectors import ROOT,SOURCE,channel,model,SCALE
FS=50000
def calc(z):
    p=np.angle(z/z.mean(axis=1,keepdims=True),deg=True)
    hann=np.hanning(FS)
    return np.c_[p.std(1),np.abs(np.fft.rfft(p*hann)[:,60])*2/hann.sum()]
def run(path):
    r,c=channel(path)
    tag=f't{r}_{c}'
    gain=16 if r<=4 else 0.5
    with zipfile.ZipFile(SOURCE) as f:
        a=np.frombuffer(f.read(path),'>f8').reshape(-1,7)
        t=a[:,0].astype(float)
        u=a[:,1]+1j*a[:,2]
        del a
    # Split on timestamp gaps. Independently mark all whole seconds on
    # the board timebase so the same events are scored in both modes.
    idx=[];sec=[]
    for s in range(int(np.ceil(t[0])),int(t[-1])):
        i=t.searchsorted(s)
        q=t[i:i+FS]
        if len(q)==FS and q[0]-s<=.000021 and np.max(np.diff(q))<=40e-6 and abs(q[-1]-q[0]-.99998)<=1e-7:
            sec.append(s);idx.append(i)
    idx=np.array(idx);sec=np.array(sec)
    metrics={0:[],8:[],10:[]};amps={8:[],10:[]};diff={8:[],10:[]}
    for g in np.split(np.arange(len(idx)),1+np.flatnonzero(np.diff(idx)!=FS)):
        if len(g)<2:continue
        for b in np.array_split(g,int(np.ceil(len(g)/25))):
            if len(b)<2:continue
            z=u[idx[b[0]]:idx[b[0]]+FS*len(b)]
            x=np.rint(np.c_[z.real,z.imag]*(SCALE*gain)).astype(np.int64)
            assert np.max(abs(x))<2**47
            metrics[0].append(calc(z.reshape(-1,FS)[1:]))
            for h in (8,10):
                y=model(x,4,h)
                assert np.array_equal(x[:12500],y[:12500])
                assert np.max(abs(y))<2**47-1
                out=(y[:,0]+1j*y[:,1]).reshape(-1,FS)[1:]
                metrics[h].append(calc(out))
                avg=out.reshape(-1,1000,50).mean(2)
                for j,s in enumerate(sec[b[1:]]):
                    for ev in events.get((r,s),[]):
                        ip=int(float(ev['peak_ms']));iq=int(float(ev['trough_ms']))
                        p,q=avg[j,ip],avg[j,iq]
                        amp=100*(abs(p)-abs(q))/abs(out[j]).mean()
                        amps[h].append(amp/float(ev[f'ch{c}_mag_pp_pct']))
                        diff[h].append(np.angle(q/p,deg=True)-float(ev[f'ch{c}_phase_diff_deg']))
    row={'seconds':sum(len(a) for a in metrics[0]),'candidates':len(amps[8])}
    for h in (0,8,10):
        sd,line=np.median(np.concatenate(metrics[h]),axis=0)
        row[str(h)]={'sd_deg':sd,'line60_deg':line}
        if h and amps[h]:
            row[str(h)].update(median_mag_ratio=np.median(amps[h]),median_abs_phase_delta_deg=np.median(abs(np.array(diff[h]))))
    print(tag,row['seconds'],[round(row[k]['sd_deg'],6) for k in ['0','8','10']],flush=True)
    return tag,row
if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('out')
    a=p.parse_args()
    events={}
    with open(ROOT.parents[2]/'Analysis'/'20261209'/'candidates.csv') as f:
        for v in csv.DictReader(f):
            events.setdefault((int(v['run']),int(v['board_second'])),[]).append(v)
    with zipfile.ZipFile(SOURCE) as z: paths=[n for n in z.namelist() if n.endswith('.ziBin')]
    with ThreadPoolExecutor(3) as pool: results=dict(pool.map(run,paths))
    assert len(results)==26
    assert results['t12_1']['8']['sd_deg']<.005
    assert abs(results['t12_1']['8']['median_mag_ratio']-1)<.01
    with open(a.out,'w') as f: json.dump(results,f,indent=2,allow_nan=False)
