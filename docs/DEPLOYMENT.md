# Deployment Guide

Complete guide for deploying YuE on OVH Cloud GPU instances.

## Prerequisites

- OVH Cloud account with Public Cloud project
- SSH key pair configured
- Local machine with bash and SSH client

## Step 1: Create OVH Instance

### Via OVH Manager (Web Interface)

1. Go to [OVH Manager](https://www.ovhcloud.com/manager/)
2. Navigate to **Public Cloud** → **Your Project** → **Instances**
3. Click **Create an instance**
4. Configure:
   - **Region**: `GRA9` (Gravelines, France - has GPU availability)
   - **Image**: `Ubuntu 24.04`
   - **Flavor**: `a10-45` (NVIDIA A10, 24GB VRAM)
   - **SSH Key**: Select or add your public SSH key
   - **Name**: `yue-gpu` (or your preferred name)
5. Click **Create**
6. Wait for status to become "Active"
7. Note the **public IP address**

### Via OVH API (Optional)

If you have OVH API credentials configured:

```bash
# Install OVH CLI tool
pip install ovh

# Create instance
python ovh_gpu.py create
```

## Step 2: Deploy YuE

Run the deployment script with your instance IP:

```bash
./scripts/deploy-yue-ovh.sh <YOUR_INSTANCE_IP>
```

Example:
```bash
./scripts/deploy-yue-ovh.sh <YOUR_INSTANCE_IP>
```

### What the Script Does

1. **Verifies SSH connection**
2. **Installs NVIDIA drivers** (nvidia-driver-550)
3. **Reboots if needed** to activate drivers
4. **Creates Python virtual environment** (~/yue-env)
5. **Installs PyTorch** with CUDA 12.4
6. **Downloads YuEGP** from GitHub
7. **Installs dependencies** (transformers, mmgp, etc.)
8. **Downloads xcodec model** from HuggingFace
9. **Applies compatibility patches** for PyTorch 2.6
10. **Creates generation script** (~/generate.sh)

Total time: ~15-20 minutes

## Step 3: Verify Installation

Connect to your instance:

```bash
ssh ubuntu@<YOUR_INSTANCE_IP>
```

Check GPU:
```bash
nvidia-smi
```

Expected output:
```
+-----------------------------------------------------------------------------+
| NVIDIA-SMI 550.xxx       Driver Version: 550.xxx       CUDA Version: 12.x   |
|-------------------------------+----------------------+----------------------+
| GPU  Name        Persistence-M| Bus-Id        Disp.A | Volatile Uncorr. ECC |
|   0  NVIDIA A10          Off  | 00000000:00:05.0 Off |                    0 |
+-------------------------------+----------------------+----------------------+
```

Check YuE installation:
```bash
source ~/yue-env/bin/activate
python -c "import torch; print(f'CUDA: {torch.cuda.is_available()}')"
ls ~/YuEGP/inference/
```

## Step 4: Generate Music

See [GENERATION.md](GENERATION.md) for detailed usage.

Quick test:
```bash
./generate.sh "pop catchy female vocal" "[verse]\nTest song\n[chorus]\nLa la la"
```

## Manual Deployment

If the automated script fails, follow these steps manually:

### Install NVIDIA Drivers

```bash
sudo apt-get update
sudo apt-get install -y build-essential linux-headers-$(uname -r)
sudo apt-get install -y nvidia-driver-550 nvidia-utils-550
sudo reboot
```

### Create Python Environment

```bash
sudo apt-get install -y python3-pip python3-venv python3-dev
python3 -m venv ~/yue-env
source ~/yue-env/bin/activate
pip install --upgrade pip
```

### Install PyTorch

```bash
pip install torch==2.6.0 torchaudio --index-url https://download.pytorch.org/whl/cu124
```

### Download YuEGP

```bash
cd ~
wget https://github.com/deepbeepmeep/YuEGP/archive/refs/heads/main.zip -O yuegp.zip
unzip yuegp.zip
mv YuEGP-main YuEGP
rm yuegp.zip
```

### Install Dependencies

```bash
pip install 'transformers==4.38.2'
pip install omegaconf tensorboard matplotlib librosa soundfile einops
pip install descript-audiotools descript-audio-codec
pip install gradio mmgp huggingface_hub
```

### Download xcodec Model

```bash
python << 'EOF'
from huggingface_hub import snapshot_download
snapshot_download(
    repo_id="m-a-p/xcodec_mini_infer",
    local_dir="/home/ubuntu/YuEGP/inference/xcodec_mini_infer",
    local_dir_use_symlinks=False
)
EOF
```

### Apply Patches

```bash
# Add --sdpa argument
sed -i 's/parser.add_argument("--icl", action="store_true")/parser.add_argument("--icl", action="store_true")\nparser.add_argument("--sdpa", action="store_true", help="Use SDPA attention")/' ~/YuEGP/inference/infer.py

# Fix torch.load for PyTorch 2.6
sed -i "s/torch.load(args.resume_path, map_location='cpu')/torch.load(args.resume_path, map_location='cpu', weights_only=False)/g" ~/YuEGP/inference/infer.py
```

## Cleanup

When done, delete the instance to stop billing:

### Via OVH Manager
1. Go to **Instances**
2. Click **...** next to your instance
3. Select **Delete**

### Via API
```bash
python ovh_gpu.py delete <instance-id>
```

## Cost Management

| Action | Cost |
|--------|------|
| A10 instance running | ~1.00€/hour |
| Instance stopped | Storage only (~0.05€/day) |
| Instance deleted | 0€ |

**Tip**: Delete the instance when not in use. Deployment only takes 15-20 minutes.
