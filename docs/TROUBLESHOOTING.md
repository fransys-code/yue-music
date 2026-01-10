# Troubleshooting Guide

Common issues and solutions when using YuE on OVH GPU.

## CUDA / GPU Issues

### CUDA Out of Memory

**Error:**
```
torch.OutOfMemoryError: CUDA out of memory. Tried to allocate X MiB.
```

**Solutions:**

1. Use a lower profile:
```bash
python infer.py ... --profile 3  # Instead of profile 1
```

2. Reduce segments:
```bash
python infer.py ... --run_n_segments 2  # Instead of 3+
```

3. Set memory allocation config:
```bash
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True
python infer.py ...
```

4. Clear GPU memory:
```bash
# Kill any running Python processes
pkill -f 'python infer.py'

# Check GPU memory
nvidia-smi
```

### nvidia-smi Not Found

**Error:**
```
nvidia-smi: command not found
```

**Solution:**
```bash
# Install NVIDIA drivers
sudo apt-get update
sudo apt-get install -y nvidia-driver-550 nvidia-utils-550
sudo reboot
```

### CUDA Not Available

**Error:**
```python
>>> torch.cuda.is_available()
False
```

**Solutions:**

1. Check if drivers are loaded:
```bash
nvidia-smi
```

2. Reinstall PyTorch with CUDA:
```bash
pip uninstall torch torchaudio
pip install torch==2.6.0 torchaudio --index-url https://download.pytorch.org/whl/cu124
```

3. Verify CUDA version:
```bash
nvcc --version  # Should show CUDA 12.x
```

## Python / Dependencies

### FlashAttention Not Available

**Error:**
```
ImportError: FlashAttention2 has been toggled on, but it cannot be used
```

**Solution:**
Use SDPA attention instead:
```bash
python infer.py ... --sdpa
```

### transformers KeyError

**Error:**
```
KeyError: 'unconditional_logits'
```

**Solution:**
Downgrade transformers:
```bash
pip install 'transformers==4.38.2'
```

### Unrecognized Arguments --sdpa

**Error:**
```
infer.py: error: unrecognized arguments: --sdpa
```

**Solution:**
Apply the patch manually:
```bash
sed -i 's/parser.add_argument("--icl", action="store_true")/parser.add_argument("--icl", action="store_true")\nparser.add_argument("--sdpa", action="store_true", help="Use SDPA")/' ~/YuEGP/inference/infer.py
```

### torch.load Pickle Error

**Error:**
```
_pickle.UnpicklingError: Weights only load failed
```

**Solution:**
```bash
sed -i "s/torch.load(args.resume_path, map_location='cpu')/torch.load(args.resume_path, map_location='cpu', weights_only=False)/g" ~/YuEGP/inference/infer.py
```

### Module Not Found

**Error:**
```
ModuleNotFoundError: No module named 'X'
```

**Solution:**
```bash
source ~/yue-env/bin/activate
pip install <missing_module>
```

Common missing modules:
```bash
pip install omegaconf tensorboard matplotlib librosa soundfile einops
pip install descript-audiotools descript-audio-codec
pip install gradio mmgp huggingface_hub
```

## SSH / Connection Issues

### Connection Refused

**Error:**
```
ssh: connect to host X port 22: Connection refused
```

**Solutions:**

1. Wait for instance to fully boot (1-2 minutes after creation)
2. Check instance status in OVH Manager
3. Verify IP address is correct
4. Check security group allows SSH (port 22)

### Permission Denied

**Error:**
```
Permission denied (publickey)
```

**Solutions:**

1. Verify SSH key is added to OVH:
```bash
ssh-add -l  # Should show your key
```

2. Use correct username:
```bash
ssh ubuntu@<IP>  # Not root
```

3. Specify key file:
```bash
ssh -i ~/.ssh/id_rsa ubuntu@<IP>
```

### Host Key Changed

**Error:**
```
WARNING: REMOTE HOST IDENTIFICATION HAS CHANGED!
```

**Solution:**
```bash
ssh-keygen -R <IP>
```

## Generation Issues

### Empty Output / No Audio

**Causes:**
- Lyrics format incorrect
- Genre tags too vague
- Generation crashed silently

**Solutions:**

1. Check logs:
```bash
cat ~/YuEGP/output/*/generation.log
```

2. Verify lyrics format:
```
[verse]
Actual lyrics here

[chorus]
More lyrics
```

3. Run interactively to see errors:
```bash
python infer.py ... 2>&1 | tee generation.log
```

### Generation Stuck

**Symptoms:**
- Progress bar frozen
- No GPU activity

**Solutions:**

1. Check if process is running:
```bash
ps aux | grep python
nvidia-smi  # Check GPU utilization
```

2. Kill and restart:
```bash
pkill -f 'python infer.py'
```

3. Check disk space:
```bash
df -h  # Need space for model downloads
```

### Poor Quality Audio

**Causes:**
- Too few segments
- Mismatched genre/lyrics
- Profile too low

**Solutions:**

1. Increase segments:
```bash
--run_n_segments 4  # More = longer, better
```

2. Use higher profile if memory allows:
```bash
--profile 1  # Best quality
```

3. Be more specific with genre tags

## OVH Specific

### Quota Exceeded

**Error:**
```
Quota exceeded for cores
```

**Solutions:**

1. Delete unused instances
2. Use a different project
3. Request quota increase from OVH

### Region Has No GPU

**Error:**
```
No GPU flavors available
```

**Solution:**
Use a region with GPU:
- `GRA9` - Gravelines (A10 available)
- `BHS5` - Beauharnois
- `SBG5` - Strasbourg

### Instance Won't Delete

**Solution:**
1. Via OVH Manager: Force delete
2. Via API: Wait and retry
3. Contact OVH support if stuck

## Getting Help

1. Check logs carefully for specific errors
2. Search [YuEGP Issues](https://github.com/deepbeepmeep/YuEGP/issues)
3. Search [YuE Issues](https://github.com/multimodal-art-projection/YuE/issues)
4. Open an issue in this repository with:
   - Full error message
   - Commands you ran
   - Instance specs (GPU, region)
