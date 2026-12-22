import json, hashlib, subprocess, pathlib, concurrent.futures
root=pathlib.Path(__file__).resolve().parent/'models'
def fetch(job):
    repo, rev, name, digest = job
    out=root/name
    out.parent.mkdir(parents=True,exist_ok=True)
    def valid(p):
        if not p.exists(): return False
        if not digest: return p.stat().st_size>0
        h=hashlib.sha256()
        with p.open('rb') as f:
            for chunk in iter(lambda:f.read(1048576),b''): h.update(chunk)
        return h.hexdigest()==digest
    if valid(out): return
    temp=out.with_suffix(out.suffix+'.part')
    print(name,flush=True)
    subprocess.run(['curl','-fsSL','--retry','3','-o',str(temp),f'https://huggingface.co/{repo}/resolve/{rev}/{name}'],check=True)
    if not valid(temp): raise ValueError('Invalid file '+name)
    temp.replace(out)
jobs=[]
for repo,rev,names in [
('ByteDance/AnimateDiff-Lightning','027c893eec01df7330f5d4b733bc9485ee02e8b2',['animatediff_lightning_2step_diffusers.safetensors']),
('Lykon/dreamshaper-8','a7e52b98680b1ba8ff7bce97c7f9f2e2e5337917',['unet/diffusion_pytorch_model.fp16.safetensors','vae/diffusion_pytorch_model.fp16.safetensors','text_encoder/model.fp16.safetensors','text_encoder/config.json','vae/config.json','unet/config.json','scheduler/scheduler_config.json','tokenizer/merges.txt','tokenizer/vocab.json','tokenizer/tokenizer_config.json','tokenizer/special_tokens_map.json'])]:
    meta=json.loads(subprocess.check_output(['curl','-fsSL',f'https://huggingface.co/api/models/{repo}/revision/{rev}?blobs=true']))
    files={i['rfilename']:i for i in meta['siblings']}
    for n in names: jobs.append((repo,rev,n,files[n]['lfs']['sha256'] if n.endswith('safetensors') else None))
with concurrent.futures.ThreadPoolExecutor(3) as pool: list(pool.map(fetch,jobs))
