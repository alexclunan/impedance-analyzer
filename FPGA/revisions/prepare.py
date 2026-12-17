"""Generate Vivado IP recreation Tcl from the checked-in block design. No board access."""
from pathlib import Path
import json,zipfile,sys
ROOT=Path(__file__).resolve().parent
def cosine(dest):
    import math
    (dest/'iza_cos.mem').write_text(''.join(
        f'{round(32767*math.cos(2*math.pi*i/10000)) & 65535:04x}\n' for i in range(10000)))
def prepare(dest):
    dest.mkdir(exist_ok=True,parents=True)
    cosine(dest)
    with zipfile.ZipFile(ROOT.parents[1]/'modulator_chain.xpr.zip') as z:
        bd=json.loads(z.read(next(n for n in z.namelist() if n.endswith('/modulator_chain.bd'))))['design']
        coe='fir_300Hz_R1000.coe'
        (dest/coe).write_bytes(z.read(next(n for n in z.namelist() if n.endswith('/'+coe))))
    lines=['set here [file normalize [file dirname [info script]]]']
    for ident in ('modulator','mixer_I','CIC_Filter_I','FIR_Filter','mag_phase_calc'):
        c=bd['components'][ident]
        name=c['xci_path'].replace(chr(92),'/').split('/')[-1][:-4]
        lines.append(f'create_ip -vlnv {c["vlnv"]} -module_name {name}')
        opts=[]
        for key,field in c['parameters'].items():
            val='{'+field['value']+'}' if key!='Coefficient_File' else '[file join $here '+coe+']'
            opts.append('CONFIG.'+key+' '+val)
        lines.append('set_property -dict [list '+' '.join(opts)+'] [get_ips '+name+']')
        lines.append('set_property generate_synth_checkpoint false [get_files *'+name+'.xci]')
        lines.append('generate_target all [get_ips '+name+']')
    lines.append('set rxdir {'+ROOT.as_posix()+'}')
    lines.append('add_files -norecurse [glob -directory $rxdir iza_*.v]')
    lines.append('add_files -norecurse [file join $here iza_cos.mem]')
    lines.append('update_compile_order -fileset sources_1')
    (dest/'ip.tcl').write_text('\n'.join(lines)+'\n')
if __name__=='__main__': prepare(Path(sys.argv[1]).resolve())
