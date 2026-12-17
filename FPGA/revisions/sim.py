"""Run Vivado 2025.2 XSim in an isolated build directory. Pass the tabulated test names."""
import argparse,os,sys,subprocess,zipfile,tempfile,shutil
from pathlib import Path
ROOT=Path(__file__).resolve().parent
ARCHIVE=ROOT.parents[1]/"modulator_chain.xpr.zip"
def run(*args):
    cmd=[shutil.which(args[0]+('.bat' if os.name=='nt' else '')) or args[0],*args[1:]]
    p=subprocess.run(cmd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,errors='replace')
    print(p.stdout[-2400:],flush=True)
    p.check_returncode()
    return p.stdout
def sim(name,build):
    os.chdir(build)
    if name=='records':
        from vectors import a_vectors
        a_vectors()
    if name=='cic':
        with zipfile.ZipFile(ARCHIVE) as z:
            path=next(n for n in z.namelist() if n.endswith('/sim/modulator_chain_cic_compiler_0_0.vhd'))
            Path('cic.vhd').write_bytes(z.read(path))
        run('xvhdl','cic.vhd')
    libs=['cic_compiler_v4_0_22']
    files=[ROOT/('tb_'+name+'.sv')]
    if name=='receiver':
        libs+=['dds_compiler_v6_0_28','mult_gen_v12_0_24','fir_compiler_v7_2_26','cordic_v6_0_25']
        with zipfile.ZipFile(ARCHIVE) as z:
            sources=[]
            for member in z.namelist():
                if member.endswith('.mif') or ('/sim/' in member and member.endswith('.vhd')):
                    path=Path(member).name
                    Path(path).write_bytes(z.read(member))
                    if path.endswith('.vhd'): sources.append(path)
            run('xvhdl',*sources)
        files.append(ROOT/'iza_receiver.v')
    if name=='registers':
        files.append(ROOT/'iza_registers.v')
    elif name!='cic':
        files.extend([ROOT/'iza_reload.v',ROOT/'iza_integrity.v'])
    if name in ('receiver','predict'):
        from prepare import cosine
        cosine(build)
        files.append(ROOT/'iza_predict.v')
    if name=='predict':
        from vectors import b_vectors
        b_vectors()
    run('xvlog','-sv',*files)
    run('xelab',*(v for lib in libs for v in ('-L',lib)),'work.tb_'+name,'-s','test_'+name)
    log=run('xsim','test_'+name,'-runall')
    if 'PASS tb_'+name not in log or 'Fatal:' in log: raise RuntimeError(name+' failed')
if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('tests',nargs='+')
    p.add_argument('--work',type=Path)
    a=p.parse_args()
    work=(a.work or Path(tempfile.mkdtemp(prefix='iza_'))).resolve()
    for test in a.tests:
        build=work/test
        build.mkdir(parents=True,exist_ok=True)
        sim(test,build)
