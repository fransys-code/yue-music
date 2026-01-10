#!/bin/bash
# =============================================================================
# YuE Music Generator - Remote Generation Script
# =============================================================================
# Génère de la musique sur le serveur OVH et télécharge le résultat
#
# Usage:
#   ./generate.sh "genre tags" "lyrics" [output_name]
#
# Exemples:
#   ./generate.sh "pop catchy female vocal" "[verse]\nHello world"
#   ./generate.sh "rock guitar male" "[verse]\nRock song" my_rock_song
# =============================================================================

set -e

# Configuration
CONFIG_FILE="$HOME/.ovh/current_instance.json"
OUTPUT_DIR="$HOME/musics"
SSH_USER="ubuntu"

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Vérifier les arguments
if [ -z "$1" ]; then
    echo "Usage: $0 \"genre tags\" \"lyrics\" [output_name]"
    echo ""
    echo "Exemples de genres:"
    echo "  pop catchy female vocal energetic"
    echo "  rock electric guitar male powerful"
    echo "  electronic dance synth upbeat"
    echo ""
    echo "Format des paroles:"
    echo "  [verse]\\nMa première strophe\\n[chorus]\\nMon refrain"
    exit 1
fi

GENRE="$1"
LYRICS="${2:-[verse]\nHello world\n[chorus]\nLa la la}"
OUTPUT_NAME="${3:-$(date +%Y%m%d_%H%M%S)}"

# Récupérer l'IP du serveur
if [ -f "$CONFIG_FILE" ]; then
    SERVER_IP=$(jq -r '.ip' "$CONFIG_FILE")
else
    log_error "Fichier de configuration non trouvé: $CONFIG_FILE"
    log_info "Créez une instance avec: ovh create"
    exit 1
fi

if [ -z "$SERVER_IP" ] || [ "$SERVER_IP" = "null" ]; then
    log_error "IP du serveur non trouvée"
    exit 1
fi

SSH_CMD="ssh -o ConnectTimeout=30 ${SSH_USER}@${SERVER_IP}"

log_info "Serveur: $SERVER_IP"
log_info "Genre: $GENRE"
log_info "Output: $OUTPUT_NAME"

# Vérifier la connexion
log_info "Connexion au serveur..."
if ! $SSH_CMD "echo 'OK'" > /dev/null 2>&1; then
    log_error "Impossible de se connecter au serveur"
    exit 1
fi

# Générer sur le serveur
log_info "Lancement de la génération (peut prendre ~12 minutes)..."
$SSH_CMD << EOF
set -e
source ~/yue-env/bin/activate
cd ~/YuEGP/inference

OUTPUT_DIR=~/YuEGP/output/${OUTPUT_NAME}
mkdir -p "\$OUTPUT_DIR"

echo "$GENRE" > "\$OUTPUT_DIR/genre.txt"
echo -e "$LYRICS" > "\$OUTPUT_DIR/lyrics.txt"

python infer.py \
    --genre_txt "\$OUTPUT_DIR/genre.txt" \
    --lyrics_txt "\$OUTPUT_DIR/lyrics.txt" \
    --output_dir "\$OUTPUT_DIR" \
    --profile 1 \
    --run_n_segments 2 \
    --max_new_tokens 3000 \
    --cuda_idx 0 \
    --sdpa

echo "GENERATION_COMPLETE"
EOF

# Télécharger les résultats
log_info "Téléchargement des fichiers..."
mkdir -p "$OUTPUT_DIR/$OUTPUT_NAME"
scp -r "${SSH_USER}@${SERVER_IP}:~/YuEGP/output/${OUTPUT_NAME}/vocoder/*" "$OUTPUT_DIR/$OUTPUT_NAME/"

log_success "Génération terminée!"
echo ""
echo "Fichiers générés:"
ls -la "$OUTPUT_DIR/$OUTPUT_NAME/"**/*.mp3 2>/dev/null || ls -laR "$OUTPUT_DIR/$OUTPUT_NAME/"
echo ""
echo "Pour écouter:"
echo "  mpv \"$OUTPUT_DIR/$OUTPUT_NAME/mix/\"*.mp3"
