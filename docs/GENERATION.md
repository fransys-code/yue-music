# Music Generation Guide

How to generate music with YuE on your OVH GPU instance.

## Quick Start

```bash
# Connect to your instance
ssh ubuntu@<YOUR_IP>

# Generate a song
./generate.sh "pop catchy female vocal" "[verse]
Hello world
My first song
[chorus]
La la la la"
```

## Generation Parameters

### Genre Tags

The genre prompt describes the musical style. Use descriptive tags:

```
<genre> <instruments> <mood> <vocal_type> <vocal_gender> <additional>
```

Examples:
```
pop catchy synth energetic female vocal bright
rock electric guitar drums powerful male vocal
lofi chill ambient piano soft focus beats
```

See [examples/genres.txt](../examples/genres.txt) for more.

### Lyrics Format

Structure your lyrics with section markers:

```
[verse]
First verse lyrics here
Continue your story

[chorus]
Catchy hook here
Repeat the theme

[bridge]
Change of pace
New perspective

[outro]
Closing lines
Fade out
```

### Available Sections

| Section | Purpose |
|---------|---------|
| `[intro]` | Instrumental opening |
| `[verse]` | Story/narrative sections |
| `[pre-chorus]` | Build-up before chorus |
| `[chorus]` | Main hook, most memorable |
| `[bridge]` | Contrast section |
| `[outro]` | Closing section |

## Command Line Options

Full command structure:

```bash
python infer.py \
    --genre_txt genre.txt \
    --lyrics_txt lyrics.txt \
    --output_dir ./output \
    --profile 3 \
    --run_n_segments 3 \
    --max_new_tokens 3000 \
    --cuda_idx 0 \
    --sdpa
```

### Options Explained

| Option | Description | Default |
|--------|-------------|---------|
| `--genre_txt` | Path to genre tags file | Required |
| `--lyrics_txt` | Path to lyrics file | Required |
| `--output_dir` | Output directory | `./output` |
| `--profile` | VRAM profile (1-5) | 3 |
| `--run_n_segments` | Number of segments | 2 |
| `--max_new_tokens` | Tokens per segment | 3000 |
| `--cuda_idx` | GPU index | 0 |
| `--sdpa` | Use SDPA attention | false |

### Profiles

| Profile | VRAM | Speed | Use Case |
|---------|------|-------|----------|
| 1 | 16GB+ | Fast | A100, RTX 4090 |
| 3 | 12GB | Medium | A10, RTX 3080 |
| 4 | 10GB | Slow | RTX 3070 |
| 5 | 6GB | Very slow | RTX 3060 |

**For A10 (24GB)**: Use profile 3 with `--sdpa` for stability.

## Output Files

Generated files are saved to the output directory:

```
output/
├── genre.txt           # Your genre input
├── lyrics.txt          # Your lyrics input
├── stage1/             # Intermediate tokens
├── stage2/             # Refined tokens
└── vocoder/
    ├── stems/
    │   ├── vtrack.mp3  # Vocal track only
    │   └── itrack.mp3  # Instrumental only
    └── mix/
        └── *_mixed.mp3 # Final mixed track
```

## Generation Time

Approximate times for 3 segments (~36 seconds of music):

| Profile | Stage 1 | Stage 2 | Total |
|---------|---------|---------|-------|
| 1 | ~6 min | ~6 min | ~12 min |
| 3 | ~22 min | ~22 min | ~45 min |
| 5 | ~45 min | ~45 min | ~90 min |

## Instrumental Music

For instrumental/focus music, use minimal "lyrics":

```
[verse]
La la la la
Mmm mmm mmm
Doo doo doo

[chorus]
Ooh ooh ooh
Hmm hmm hmm

[outro]
La la la
```

This produces music with minimal vocal presence.

## Batch Generation

Generate multiple tracks sequentially:

```bash
#!/bin/bash
for i in 01 02 03 04 05; do
    OUTPUT_DIR=~/output/track_$i
    mkdir -p $OUTPUT_DIR

    # Create genre and lyrics files...

    python infer.py \
        --genre_txt $OUTPUT_DIR/genre.txt \
        --lyrics_txt $OUTPUT_DIR/lyrics.txt \
        --output_dir $OUTPUT_DIR \
        --profile 3 --sdpa
done
```

## Creating Long Playlists

Use the assembly script to create long compilations:

```bash
# On local machine, after downloading tracks
./scripts/assemble-coding-music.sh 15 ~/music/playlist_15min.mp3
```

This concatenates tracks with crossfades to the target duration.

## Tips for Better Results

1. **Be specific with genres**: More tags = more control
2. **Match vocal gender to genre**: "female vocal" or "male vocal"
3. **Keep lyrics simple**: Avoid complex words
4. **Use proper structure**: [verse], [chorus] markers matter
5. **Start small**: Test with 2 segments before longer generations
6. **Use profile 3**: More stable than profile 1 on A10

## Downloading Results

From your local machine:

```bash
# Download specific output
scp -r ubuntu@<IP>:~/YuEGP/output/my_song/vocoder/mix/*.mp3 ./

# Download all outputs
scp -r ubuntu@<IP>:~/YuEGP/output/* ~/my-music/
```

## Audio Quality

- **Sample Rate**: 44.1 kHz
- **Format**: MP3 (generated)
- **Duration**: ~12 seconds per segment
- **Channels**: Stereo

For higher quality, convert to WAV or FLAC after generation.
