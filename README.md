# Grove Motion

Grove Motion generates short text-to-video clips on an 8 GB Apple Silicon Mac. A SwiftUI interface runs a local Python inference process. The Landscapes tab also renders procedural loops without model weights.

![Three frames from the sailboat test](preview.png)

[Download the sample MP4](sample.mp4) · 320 × 320 · 8 frames · 6 fps · 153 seconds of CPU generation on an M2 MacBook Air

## AI video

Open GroveMotion.code-workspace in VS Code and press Command Shift B. Choose AI video, enter one short description and click Generate AI clip. Use one subject and one action. Start at 320 pixels, 8 frames and seed 17. Randomize changes the initial noise. At 6 frames per second the available lengths are about 0.67, 1.33 and 2 seconds. Choose 192 pixels and 4 frames if memory is tight. Only run one job at a time.

Alternatively run bash Generate.command in the project terminal. It prompts for text, generates a silent MP4 and opens it. Both routes save to ~/Movies/Grove Motion. The player supports replay. Cancel stops the Python process. An interrupted encode can leave a partial file.

### Installation

On a fresh checkout with Apple command line tools and Python 3.9 on Apple Silicon, run bash setup.sh once with internet access, then bash build.sh run. This downloads packages from PyPI and pinned model files from Hugging Face, verifying SHA-256 hashes for the weights. The repository omits weights and dependencies. Rebuild after moving the folder. No cloud inference or API key.

### Architecture

SwiftUI starts generate.py with the prompt as a process argument. The script enables offline mode and uses a CLIP text encoder, a U-Net stored in half precision with temporal attention, a three-step Euler scheduler and a VAE decoder. The CPU is the default. The implementation memory-maps the spatial and temporal weights into one model, promotes only the active layer to full precision on CPU, releases the text encoder before denoising, and decodes frames individually. FFmpeg encodes H.264 and the script verifies the frame count. Logs record timing and settings. The app does not apply a content filter. Review generated clips before sharing.

The pretrained [AnimateDiff-Lightning adapter](https://huggingface.co/ByteDance/AnimateDiff-Lightning) and [DreamShaper 8](https://huggingface.co/Lykon/dreamshaper-8) have their own usage terms. This is an inference integration. Short clips may flicker, drift or miss details. The Landscapes tab uses the original procedural renderer independently.

## Landscapes


Open GroveMotion.code-workspace in VS Code and press Command Shift B. Alternatively run bash build.sh run from this folder. The first compilation can take a minute. The build creates Grove Motion.app beside the source folder. This is an ad hoc signed local build.

Choose a preset or type a description. Try “midnight mountains with fast snow” or “desert dunes stars”. Auto selects a style. Override Style to keep the palette while changing the generated terrain. Pause freezes only the preview. Export always renders a full loop.

Files go to Movies/Grove Motion inside your user folder. Show file reveals the newest export. Start with 540p at 24 fps for 5 seconds. QuickTime MOV stores one JPEG per frame and uses more space than H.264. Try MP4 first requests H.264 and falls back to MOV if encoding fails.

## How it works

Scene.swift estimates multinomial naive Bayes probabilities from 15 example phrases. Each recognized word contributes a log probability to each style. With no recognized terms it defaults to Sunset bay. Text also seeds the landscape. The words fast, left, stars and snow trigger specific effects. Arbitrary objects and actions are unsupported.

Core Graphics draws each frame from the scene and a periodic time value. Each layer moves at its own amplitude. The renderer skips the duplicate endpoint so the clip can repeat. The classifier chooses a style. The renderer generates the pixels procedurally. No diffusion or language model is included.

Movie.swift uses AVAssetWriter. Portable.swift implements a QuickTime container with a sample size and byte offset per frame. Run bash build.sh test to check three style predictions and produce a temporary five-second movie that AVFoundation inspects. These sanity checks do not measure classifier accuracy.

## Development status

MOV export verified at 960 × 540, 24 fps. H.264 was unavailable in the build environment. Manual GUI testing remains outstanding.

## AI test run

On this M2 Air the CPU run took 153 seconds for eight frames at 320 × 320, seed 17. The prompt was “A red sailboat on a blue lake, mountains in the background, clear sky, watercolor painting”. Movement is subtle and the hull is partly cropped. This single run is not a general performance guarantee. Verify any eight-frame export with .venv/bin/python verify.py path/to/clip.mp4 8. The test checks frame count, variation and uniqueness. Check prompt adherence visually.


## Development

Developed with OpenAI Codex, which implemented the code and ran local generation tests. This project integrates pretrained models. No model weights were trained from scratch.
