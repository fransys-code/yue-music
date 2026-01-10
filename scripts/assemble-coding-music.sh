#!/bin/bash
# =============================================================================
# Assemble Coding Music - Crée une compilation de 15 minutes
# =============================================================================
# Prend plusieurs pistes courtes et les assemble avec des fondus
#
# Usage: ./assemble-coding-music.sh [duration_minutes] [output_file]
# Exemple: ./assemble-coding-music.sh 15 ~/musics/coding_15min.mp3
# =============================================================================

set -e

DURATION_MIN="${1:-15}"
OUTPUT="${2:-$HOME/musics/coding_${DURATION_MIN}min.mp3}"
INPUT_DIR="$HOME/musics/coding"

# Vérifier ffmpeg
if ! command -v ffmpeg &> /dev/null; then
    echo "Erreur: ffmpeg non installé. Installer avec: sudo apt install ffmpeg"
    exit 1
fi

# Trouver les pistes disponibles
TRACKS=($(ls "$INPUT_DIR"/*.mp3 2>/dev/null | sort))

if [ ${#TRACKS[@]} -eq 0 ]; then
    echo "Erreur: Aucune piste trouvée dans $INPUT_DIR"
    exit 1
fi

echo "Pistes trouvées: ${#TRACKS[@]}"
for t in "${TRACKS[@]}"; do
    echo "  - $(basename $t)"
done

# Calculer la durée totale des pistes
TOTAL_DURATION=0
for track in "${TRACKS[@]}"; do
    DUR=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$track" 2>/dev/null)
    TOTAL_DURATION=$(echo "$TOTAL_DURATION + $DUR" | bc)
done

echo "Durée totale des pistes: ${TOTAL_DURATION}s"
TARGET_SECONDS=$((DURATION_MIN * 60))
echo "Durée cible: ${TARGET_SECONDS}s (${DURATION_MIN} min)"

# Créer un fichier de concaténation temporaire
CONCAT_FILE=$(mktemp)
TEMP_DIR=$(mktemp -d)

# Calculer combien de fois répéter les pistes
REPEATS=$(echo "scale=0; ($TARGET_SECONDS / $TOTAL_DURATION) + 1" | bc)
echo "Répétitions nécessaires: $REPEATS"

# Créer les entrées pour ffmpeg
echo "Préparation des pistes..."
COUNT=0
for ((r=0; r<REPEATS; r++)); do
    for track in "${TRACKS[@]}"; do
        echo "file '$track'" >> "$CONCAT_FILE"
        COUNT=$((COUNT + 1))
    done
done

echo "Assemblage de $COUNT segments..."

# Assembler avec ffmpeg
ffmpeg -y -f concat -safe 0 -i "$CONCAT_FILE" \
    -t $TARGET_SECONDS \
    -af "afade=t=in:st=0:d=3,afade=t=out:st=$((TARGET_SECONDS-5)):d=5" \
    -b:a 192k \
    "$OUTPUT" 2>/dev/null

# Nettoyer
rm -f "$CONCAT_FILE"
rm -rf "$TEMP_DIR"

# Vérifier le résultat
FINAL_DUR=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$OUTPUT" 2>/dev/null)
FINAL_MIN=$(echo "scale=1; $FINAL_DUR / 60" | bc)

echo ""
echo "Compilation créée: $OUTPUT"
echo "Durée finale: ${FINAL_MIN} minutes"
echo ""
echo "Pour écouter: mpv \"$OUTPUT\""
