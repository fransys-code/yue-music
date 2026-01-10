#!/bin/bash
# =============================================================================
# YuE Music Generator - Deployment Script for OVH GPU Instance
# =============================================================================
# Ce script déploie automatiquement YuE sur une instance GPU OVH
#
# Usage:
#   ./deploy-yue-ovh.sh <IP_ADDRESS>
#
# Exemple:
#   ./deploy-yue-ovh.sh 79.137.26.45
# =============================================================================

set -e

# Couleurs pour l'affichage
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SSH_USER="ubuntu"
VENV_DIR="/home/ubuntu/yue-env"
YUE_DIR="/home/ubuntu/YuEGP"

# Fonctions utilitaires
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Vérifier les arguments
if [ -z "$1" ]; then
    echo "Usage: $0 <IP_ADDRESS>"
    echo "Exemple: $0 79.137.26.45"
    exit 1
fi

SERVER_IP="$1"
SSH_CMD="ssh -o StrictHostKeyChecking=no -o ConnectTimeout=30 ${SSH_USER}@${SERVER_IP}"

log_info "Déploiement de YuE sur ${SERVER_IP}..."

# =============================================================================
# Étape 1: Vérifier la connexion SSH
# =============================================================================
log_info "Vérification de la connexion SSH..."
if ! $SSH_CMD "echo 'SSH OK'" > /dev/null 2>&1; then
    log_error "Impossible de se connecter à ${SERVER_IP}"
    log_info "Vérifiez que:"
    log_info "  1. L'instance est démarrée"
    log_info "  2. Votre clé SSH est configurée"
    log_info "  3. L'IP est correcte"
    exit 1
fi
log_success "Connexion SSH établie"

# =============================================================================
# Étape 2: Installer les drivers NVIDIA
# =============================================================================
log_info "Installation des drivers NVIDIA..."
$SSH_CMD << 'EOF'
set -e

# Vérifier si les drivers sont déjà installés
if command -v nvidia-smi &> /dev/null; then
    echo "Drivers NVIDIA déjà installés:"
    nvidia-smi --query-gpu=name,memory.total --format=csv,noheader
    exit 0
fi

# Mise à jour du système
sudo apt-get update -qq
sudo apt-get install -y -qq build-essential linux-headers-$(uname -r)

# Installer les drivers NVIDIA
sudo apt-get install -y -qq nvidia-driver-550 nvidia-utils-550

echo "Drivers NVIDIA installés. Un redémarrage peut être nécessaire."
EOF
log_success "Drivers NVIDIA configurés"

# Vérifier si un redémarrage est nécessaire
log_info "Vérification du GPU..."
GPU_CHECK=$($SSH_CMD "nvidia-smi --query-gpu=name,memory.total --format=csv,noheader 2>/dev/null || echo 'REBOOT_NEEDED'")
if [[ "$GPU_CHECK" == "REBOOT_NEEDED" ]]; then
    log_warning "Redémarrage nécessaire pour activer les drivers GPU"
    log_info "Redémarrage du serveur..."
    $SSH_CMD "sudo reboot" || true
    log_info "Attente du redémarrage (60s)..."
    sleep 60

    # Attendre que le serveur soit de nouveau accessible
    for i in {1..10}; do
        if $SSH_CMD "echo 'OK'" > /dev/null 2>&1; then
            break
        fi
        log_info "Attente... ($i/10)"
        sleep 10
    done

    GPU_CHECK=$($SSH_CMD "nvidia-smi --query-gpu=name,memory.total --format=csv,noheader")
fi
log_success "GPU détecté: $GPU_CHECK"

# =============================================================================
# Étape 3: Installer Python et créer l'environnement virtuel
# =============================================================================
log_info "Configuration de Python..."
$SSH_CMD << 'EOF'
set -e

# Installer Python et pip
sudo apt-get install -y -qq python3-pip python3-venv python3-dev

# Créer l'environnement virtuel
if [ ! -d "/home/ubuntu/yue-env" ]; then
    python3 -m venv /home/ubuntu/yue-env
    echo "Environnement virtuel créé"
else
    echo "Environnement virtuel existe déjà"
fi

# Activer et mettre à jour pip
source /home/ubuntu/yue-env/bin/activate
pip install --upgrade pip -q
EOF
log_success "Python configuré"

# =============================================================================
# Étape 4: Télécharger YuEGP
# =============================================================================
log_info "Téléchargement de YuEGP..."
$SSH_CMD << 'EOF'
set -e

if [ -d "/home/ubuntu/YuEGP" ]; then
    echo "YuEGP déjà téléchargé"
    exit 0
fi

cd /home/ubuntu

# Télécharger comme ZIP (évite les problèmes d'authentification git)
wget -q https://github.com/deepbeepmeep/YuEGP/archive/refs/heads/main.zip -O yuegp.zip
unzip -q yuegp.zip
mv YuEGP-main YuEGP
rm yuegp.zip

echo "YuEGP téléchargé"
EOF
log_success "YuEGP téléchargé"

# =============================================================================
# Étape 5: Installer PyTorch avec CUDA
# =============================================================================
log_info "Installation de PyTorch (peut prendre plusieurs minutes)..."
$SSH_CMD << 'EOF'
set -e
source /home/ubuntu/yue-env/bin/activate

# Vérifier si PyTorch est déjà installé
if python -c "import torch; print(torch.cuda.is_available())" 2>/dev/null | grep -q "True"; then
    echo "PyTorch avec CUDA déjà installé"
    exit 0
fi

# Installer PyTorch avec CUDA 12.4
pip install torch==2.6.0 torchaudio --index-url https://download.pytorch.org/whl/cu124 -q

python -c "import torch; print(f'PyTorch {torch.__version__} - CUDA: {torch.cuda.is_available()}')"
EOF
log_success "PyTorch installé"

# =============================================================================
# Étape 6: Installer les dépendances Python
# =============================================================================
log_info "Installation des dépendances Python..."
$SSH_CMD << 'EOF'
set -e
source /home/ubuntu/yue-env/bin/activate

# Installer transformers (version compatible)
pip install 'transformers==4.38.2' -q

# Installer les autres dépendances
pip install omegaconf tensorboard matplotlib librosa soundfile einops -q
pip install descript-audiotools descript-audio-codec -q
pip install gradio mmgp -q

echo "Dépendances installées"
EOF
log_success "Dépendances installées"

# =============================================================================
# Étape 7: Télécharger le modèle xcodec
# =============================================================================
log_info "Téléchargement du modèle xcodec (peut prendre quelques minutes)..."
$SSH_CMD << 'EOF'
set -e
source /home/ubuntu/yue-env/bin/activate

XCODEC_DIR="/home/ubuntu/YuEGP/inference/xcodec_mini_infer"

if [ -d "$XCODEC_DIR/final_ckpt" ] && [ -d "$XCODEC_DIR/decoders" ]; then
    echo "Modèle xcodec déjà téléchargé"
    exit 0
fi

pip install huggingface_hub -q

python << 'PYTHON'
from huggingface_hub import snapshot_download
import os

target_dir = "/home/ubuntu/YuEGP/inference/xcodec_mini_infer"
os.makedirs(target_dir, exist_ok=True)

print("Téléchargement de m-a-p/xcodec_mini_infer...")
snapshot_download(
    repo_id="m-a-p/xcodec_mini_infer",
    local_dir=target_dir,
    local_dir_use_symlinks=False
)
print("Téléchargement terminé")
PYTHON
EOF
log_success "Modèle xcodec téléchargé"

# =============================================================================
# Étape 8: Appliquer les patches pour PyTorch 2.6
# =============================================================================
log_info "Application des patches de compatibilité..."
$SSH_CMD << 'EOF'
set -e

INFER_PY="/home/ubuntu/YuEGP/inference/infer.py"

# Patch 1: Ajouter l'argument --sdpa s'il n'existe pas
if ! grep -q 'add_argument("--sdpa"' "$INFER_PY"; then
    sed -i 's/parser.add_argument("--icl", action="store_true")/parser.add_argument("--icl", action="store_true")\nparser.add_argument("--sdpa", action="store_true", help="Use SDPA attention instead of FlashAttention")/' "$INFER_PY"
    echo "Patch --sdpa appliqué"
fi

# Patch 2: Corriger torch.load pour PyTorch 2.6
if ! grep -q "weights_only=False" "$INFER_PY"; then
    sed -i "s/torch.load(args.resume_path, map_location='cpu')/torch.load(args.resume_path, map_location='cpu', weights_only=False)/g" "$INFER_PY"
    echo "Patch torch.load appliqué"
fi

echo "Patches appliqués"
EOF
log_success "Patches appliqués"

# =============================================================================
# Étape 9: Créer le script de génération
# =============================================================================
log_info "Création du script de génération..."
$SSH_CMD << 'EOF'
cat > /home/ubuntu/generate.sh << 'SCRIPT'
#!/bin/bash
# Usage: ./generate.sh "genre tags" "lyrics"
# Exemple: ./generate.sh "pop catchy female vocal" "[verse]\nMy lyrics..."

GENRE="${1:-pop catchy female vocal energetic}"
LYRICS="${2:-[verse]\nHello world\n[chorus]\nLa la la}"

OUTPUT_DIR=~/YuEGP/output/$(date +%Y%m%d_%H%M%S)
mkdir -p "$OUTPUT_DIR"

echo "$GENRE" > "$OUTPUT_DIR/genre.txt"
echo -e "$LYRICS" > "$OUTPUT_DIR/lyrics.txt"

echo "Génération en cours..."
echo "Genre: $GENRE"
echo "Output: $OUTPUT_DIR"

cd ~/YuEGP/inference
source ~/yue-env/bin/activate

python infer.py \
    --genre_txt "$OUTPUT_DIR/genre.txt" \
    --lyrics_txt "$OUTPUT_DIR/lyrics.txt" \
    --output_dir "$OUTPUT_DIR" \
    --profile 1 \
    --run_n_segments 2 \
    --max_new_tokens 3000 \
    --cuda_idx 0 \
    --sdpa

echo ""
echo "Génération terminée!"
echo "Fichiers générés dans: $OUTPUT_DIR/vocoder/"
ls -la "$OUTPUT_DIR/vocoder/mix/" 2>/dev/null || ls -la "$OUTPUT_DIR/vocoder/"
SCRIPT

chmod +x /home/ubuntu/generate.sh
echo "Script de génération créé: ~/generate.sh"
EOF
log_success "Script de génération créé"

# =============================================================================
# Terminé!
# =============================================================================
echo ""
echo "=============================================="
log_success "Déploiement terminé avec succès!"
echo "=============================================="
echo ""
echo "Pour vous connecter:"
echo "  ssh ${SSH_USER}@${SERVER_IP}"
echo ""
echo "Pour générer de la musique:"
echo "  ./generate.sh \"pop catchy female vocal\" \"[verse]\\nMy lyrics...\""
echo ""
echo "Pour récupérer les fichiers générés:"
echo "  scp -r ${SSH_USER}@${SERVER_IP}:~/YuEGP/output/* ./musiques/"
echo ""
