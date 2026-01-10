# yue-music - AI Music Generator on OVH GPU

Generate complete songs (vocals + instrumentals) from text prompts using [YuE](https://github.com/multimodal-art-projection/YuE), deployed on OVH Cloud GPU instances.

**Similar to Suno, but open-source and commercially usable.**

## Features

- **Open Source**: Based on [YuEGP](https://github.com/deepbeepmeep/YuEGP) (Apache 2.0 license)
- **Commercial Use**: Generated music can be used on YouTube, Spotify, etc.
- **Cloud GPU**: No need for expensive local hardware
- **Automated**: One-command deployment and generation
- **Cost Effective**: ~0.20€ per song on OVH Cloud

## Quick Start

### 1. Create an OVH GPU Instance

Via [OVH Manager](https://www.ovhcloud.com/manager/):

1. **Public Cloud** → **Instances** → **Create**
2. **Region**: `GRA9` (GPU available)
3. **Flavor**: `a10-45` (NVIDIA A10, 24GB VRAM, ~1€/h)
4. **Image**: `Ubuntu 24.04`
5. **SSH Key**: Add your public key
6. Note the **public IP** once created

### 2. Deploy YuE

```bash
git clone https://github.com/YOUR_USERNAME/yue-music.git
cd yue-music

# Deploy to your OVH instance
./scripts/deploy-yue-ovh.sh <YOUR_INSTANCE_IP>
```

### 3. Generate Music

```bash
# Connect to server
ssh ubuntu@<IP>

# Generate a song
./generate.sh "pop catchy female vocal energetic" "[verse]
Hello world
This is my song
[chorus]
La la la la"
```

### 4. Download Results

```bash
scp -r ubuntu@<IP>:~/YuEGP/output/* ~/my-music/
```

## Project Structure

```
yue-music/
├── README.md                 # This file
├── config.yaml               # Configuration reference
├── scripts/
│   ├── ovh-instance.sh       # OVH instance management (create/delete)
│   ├── deploy-yue-ovh.sh     # Automated deployment script
│   ├── generate.sh           # Remote generation script
│   ├── assemble-coding-music.sh  # Concatenate tracks
│   └── install_yuegp.sh      # Local installation (optional)
├── examples/
│   ├── genres.txt            # Example genre prompts
│   └── lyrics.txt            # Example lyrics format
└── docs/
    ├── DEPLOYMENT.md         # Detailed deployment guide
    ├── GENERATION.md         # Music generation guide
    └── TROUBLESHOOTING.md    # Common issues & fixes
```

## Scripts

### `ovh-instance.sh`

Manage OVH GPU instances:

```bash
# Create a new GPU instance
./scripts/ovh-instance.sh create

# Delete instance (saves money!)
./scripts/ovh-instance.sh delete

# List all instances
./scripts/ovh-instance.sh list

# SSH to current instance
./scripts/ovh-instance.sh ssh

# Show current instance status
./scripts/ovh-instance.sh status
```

### `deploy-yue-ovh.sh`

Fully automated deployment script. Installs:
- NVIDIA drivers
- Python environment
- PyTorch with CUDA
- YuEGP and all dependencies
- Pre-configured generation scripts

```bash
./scripts/deploy-yue-ovh.sh <YOUR_INSTANCE_IP>
```

### `generate.sh`

Generate music remotely and download results:

```bash
./scripts/generate.sh "lofi chill piano" "[verse]\nMy lyrics..."
```

### `assemble-coding-music.sh`

Create long playlists from short generated tracks:

```bash
./scripts/assemble-coding-music.sh 15  # Creates 15-minute compilation
```

## Genre Prompts

| Style | Prompt Example |
|-------|----------------|
| Pop | `pop catchy female vocal energetic bright synth` |
| Rock | `rock electric guitar drums powerful male vocal` |
| Electronic | `electronic dance bass synth upbeat female vocal` |
| Lofi | `lofi chill ambient piano soft focus beats relaxing` |
| Jazz | `jazz smooth piano saxophone relaxed warm` |
| Metal | `metal heavy aggressive guitar fast drums` |

## Lyrics Format

```
[verse]
First verse lyrics here
Continue the story...

[chorus]
Catchy chorus here
Repeat this part...

[bridge]
Transition section
Building to the end...

[outro]
Closing lyrics
Fade out...
```

For **instrumental** music, use minimal vocals:
```
[verse]
La la la la
Mmm mmm mmm

[chorus]
Doo doo doo
Hmm hmm hmm
```

## GPU Instances

| Instance | GPU | VRAM | Price/h | Notes |
|----------|-----|------|---------|-------|
| `a10-45` | NVIDIA A10 | 24 GB | ~1.00€ | **Recommended** |
| `l4-1-gpu` | NVIDIA L4 | 24 GB | ~0.91€ | Good value |
| `ai1-le-1-GPU` | V100S | 32 GB | ~1.01€ | Startup Program eligible* |

*V100/V100S are eligible for OVH Startup Program credits.

## Generation Profiles

| Profile | VRAM | Time (2 segments) | GPU |
|---------|------|-------------------|-----|
| 1 | 16GB+ | ~12 min | A10, A100 |
| 3 | 12GB | ~45 min | A10 (quantized) |
| 4 | 10GB | ~60 min | RTX 3080 |
| 5 | 6GB | ~90 min | RTX 3060 |

## Cost Estimation

- **A10 instance**: ~1.00€/hour
- **Generation time**: ~45 min per track (profile 3)
- **Cost per song**: ~0.75€

With OVH Startup Program: up to 10,000€ free credits.

## Configuration

See [`config.yaml`](config.yaml) for all configuration options:

```yaml
ovh:
  region: "GRA9"
  flavor: "a10-45"
  image: "Ubuntu 24.04"

generation:
  profile: 3
  run_n_segments: 3
  use_sdpa: true
```

## Troubleshooting

### CUDA Out of Memory

```bash
# Use lower profile
python infer.py ... --profile 3

# Or reduce segments
python infer.py ... --run_n_segments 2
```

### FlashAttention Not Available

```bash
# Use SDPA instead (built into PyTorch)
python infer.py ... --sdpa
```

### transformers KeyError

```bash
# Downgrade to compatible version
pip install 'transformers==4.38.2'
```

See [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) for more.

## License

- **YuE Model**: Apache 2.0 (commercial use allowed)
- **This Repository**: MIT
- **Credit Required**: "Generated with YuE by HKUST/M-A-P"

## Links

- [YuEGP](https://github.com/deepbeepmeep/YuEGP) - GPU-optimized version
- [YuE Original](https://github.com/multimodal-art-projection/YuE) - Official repository
- [HuggingFace Models](https://huggingface.co/m-a-p) - Pre-trained models
- [OVH Public Cloud](https://www.ovhcloud.com/fr/public-cloud/) - GPU instances

## Contributing

Contributions welcome! Please open an issue or PR.
