"""Offline text-to-video inference. Run with the project virtual environment."""
import os, sys, gc, time
from pathlib import Path
os.environ.update(HF_HUB_OFFLINE="1", TRANSFORMERS_OFFLINE="1", TOKENIZERS_PARALLELISM="false",
                  HF_HUB_DISABLE_TELEMETRY="1", PYTORCH_ENABLE_MPS_FALLBACK="1")
start = time.monotonic()
def log(msg):
    print(f"{time.monotonic()-start:.1f}s  {msg}", flush=True)

log("Loading runtime")
import torch
from accelerate import init_empty_weights
from safetensors.torch import load_file
from transformers import CLIPTextModel, CLIPTokenizer
from diffusers import AutoencoderKL, EulerDiscreteScheduler, UNetMotionModel
import imageio_ffmpeg as ff

root = Path(__file__).resolve().parent / 'models'
torch.set_num_threads(4)

def network():
    # Construct the merged model without allocating a second copy of the U-Net.
    with init_empty_weights():
        model = UNetMotionModel(sample_size=64, cross_attention_dim=768,
            num_attention_heads=8, motion_num_attention_heads=8,
            motion_max_seq_length=32, use_motion_mid_block=True)
    state = load_file(str(root/'animatediff_lightning_2step_diffusers.safetensors'))
    state.update(load_file(str(root/'unet/diffusion_pytorch_model.fp16.safetensors')))
    model.load_state_dict(state, strict=True, assign=True)
    return model.eval()

def cpu_layers(model):
    # Promote only the active layer for Accelerate-backed float32 operations.
    # After its forward pass, restore the original memory-mapped weights.
    def before(module, args):
        old = dict(module.named_parameters(recurse=False))
        module._mapped = old
        for name, value in old.items():
            setattr(module,name,torch.nn.Parameter(value.float(),requires_grad=False))
    def after(module, args, result):
        for name,value in module._mapped.items():
            setattr(module,name,value)
        del module._mapped
    for layer in model.modules():
        if any(p.dtype == torch.float16 for p in layer.parameters(recurse=False)):
            layer.register_forward_pre_hook(before)
            layer.register_forward_hook(after)
        for name,buf in layer.named_buffers(recurse=False):
            if buf.is_floating_point(): setattr(layer,name,buf.float())


@torch.inference_mode()
def generate(prompt, out, size, frames, seed):
    if size not in (192,256,320,384) or frames not in (4,8,12) or not prompt.strip():
        raise ValueError("Use 192/256/320/384 pixels and 4/8/12 frames with a nonempty prompt")
    if out.exists(): raise FileExistsError(out)
    device = os.environ.get('GROVE_DEVICE','cpu')
    dtype = torch.float32 if device == "cpu" else torch.float16
    log(f"Encoding text · {device} · {size}px · {frames} frames · seed {seed}")
    tok = CLIPTokenizer.from_pretrained(root/'tokenizer',local_files_only=True)
    encoder = CLIPTextModel.from_pretrained(root/'text_encoder',variant='fp16',
        torch_dtype=dtype,local_files_only=True,use_safetensors=True).eval()
    tokens = tok(prompt,return_tensors='pt',padding='max_length',max_length=77,truncation=True)
    context = encoder(tokens.input_ids)[0].repeat_interleave(frames,dim=0).to(device)
    del encoder, tok
    gc.collect()
    log("Loading temporal and spatial weights")
    model = network().to(device)
    if device == "cpu":
        model.conv_in.float()
        cpu_layers(model)
    scheduler = EulerDiscreteScheduler.from_pretrained(root/'scheduler',local_files_only=True,
        timestep_spacing='trailing',beta_schedule='linear')
    scheduler.set_timesteps(3,device=device)
    noise = torch.randn((1,4,frames,size//8,size//8),generator=torch.Generator().manual_seed(seed))
    x = noise.to(device,dtype) * scheduler.init_noise_sigma
    for i,t in enumerate(scheduler.timesteps):
        log(f"Denoising {i+1}/3")
        prediction = model(scheduler.scale_model_input(x,t),t,encoder_hidden_states=context).sample
        x = scheduler.step(prediction,t,x).prev_sample
    del model, prediction, context
    gc.collect()
    if device == 'mps': torch.mps.empty_cache()
    log("Decoding frames")
    vae = AutoencoderKL.from_pretrained(root/'vae',variant='fp16',local_files_only=True,
        use_safetensors=True,torch_dtype=torch.float32).eval()
    temp = out.with_suffix('.partial.mp4')
    stream = ff.write_frames(str(temp),(size,size),fps=6,codec='libx264',quality=8,
        output_params=['-movflags','+faststart'])
    try:
        stream.send(None)
        for frame in x[0].permute(1,0,2,3):
            rgb = vae.decode(frame[None].cpu().float()/vae.config.scaling_factor).sample[0]
            if not torch.isfinite(rgb).all(): raise ValueError("Nonfinite image")
            stream.send(((rgb/2+0.5).clamp(0,1)*255).byte().permute(1,2,0).contiguous().numpy())
        stream.close()
        if ff.count_frames_and_secs(str(temp))[0] != frames: raise ValueError("Incomplete movie")
        temp.replace(out)
    finally:
        stream.close()
        temp.unlink(missing_ok=True)
    log("Saved "+str(out))

if __name__ == '__main__':
    generate(sys.argv[1],Path(sys.argv[2]),*map(int,sys.argv[3:]))
