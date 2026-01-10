#!/bin/bash
# =============================================================================
# Script d'installation YuEGP (GPU Poor version)
# Compatible avec GPU 6GB+ VRAM
#
# Usage: bash install_yuegp.sh
# =============================================================================

set -e  # Arrêter en cas d'erreur

echo "=========================================="
echo "  Installation de YuEGP"
echo "  Générateur de musique IA"
echo "=========================================="
echo ""

# Répertoire d'installation
INSTALL_DIR="${1:-$(pwd)/YuEGP}"
CONDA_DIR="$HOME/miniconda3"

# Couleurs pour les messages
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_step() {
    echo -e "${GREEN}[✓]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[!]${NC} $1"
}

# =============================================================================
# 1. Vérifier les prérequis
# =============================================================================
echo "1/7 - Vérification des prérequis..."

# Vérifier NVIDIA GPU
if ! nvidia-smi &>/dev/null; then
    echo "ERREUR: GPU NVIDIA non détecté. nvidia-smi non disponible."
    exit 1
fi

GPU_NAME=$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null | head -1)
GPU_MEM=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | head -1)
log_step "GPU détecté: $GPU_NAME ($GPU_MEM MB)"

# =============================================================================
# 2. Installer Miniconda si nécessaire
# =============================================================================
echo ""
echo "2/7 - Installation de Miniconda..."

if [ ! -d "$CONDA_DIR" ]; then
    curl -sLo /tmp/miniconda.sh https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh
    bash /tmp/miniconda.sh -b -p "$CONDA_DIR"
    rm /tmp/miniconda.sh
    log_step "Miniconda installé"
else
    log_step "Miniconda déjà installé"
fi

# Initialiser conda
source "$CONDA_DIR/etc/profile.d/conda.sh"

# Accepter les termes de service conda
conda tos accept --override-channels --channel https://repo.anaconda.com/pkgs/main 2>/dev/null || true
conda tos accept --override-channels --channel https://repo.anaconda.com/pkgs/r 2>/dev/null || true

# =============================================================================
# 3. Installer git-lfs
# =============================================================================
echo ""
echo "3/7 - Installation de git-lfs..."

if ! command -v git-lfs &>/dev/null; then
    sudo apt-get update -qq && sudo apt-get install -y git-lfs
fi
git lfs install
log_step "git-lfs installé"

# =============================================================================
# 4. Créer l'environnement conda
# =============================================================================
echo ""
echo "4/7 - Création de l'environnement conda 'yue'..."

if ! conda env list | grep -q "^yue "; then
    conda create -n yue python=3.10 -y
    log_step "Environnement 'yue' créé"
else
    log_step "Environnement 'yue' existe déjà"
fi

conda activate yue

# =============================================================================
# 5. Cloner YuEGP et télécharger les modèles
# =============================================================================
echo ""
echo "5/7 - Clonage de YuEGP..."

if [ ! -d "$INSTALL_DIR" ]; then
    git clone https://github.com/deepbeepmeep/YuEGP.git "$INSTALL_DIR"
    log_step "YuEGP cloné"
else
    log_step "YuEGP déjà présent"
fi

cd "$INSTALL_DIR/inference"

if [ ! -d "xcodec_mini_infer" ]; then
    echo "    Téléchargement du tokenizer xcodec (1.75 GB)..."
    git clone https://huggingface.co/m-a-p/xcodec_mini_infer
    log_step "Tokenizer xcodec téléchargé"
else
    log_step "Tokenizer xcodec déjà présent"
fi

# =============================================================================
# 6. Installer les dépendances Python
# =============================================================================
echo ""
echo "6/7 - Installation des dépendances Python..."

# PyTorch avec CUDA 12.4
pip install -q torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu124

# Dépendances YuEGP
pip install -q transformers==4.48.1 scipy==1.10.1 "mmgp==3.1.4-post15" gradio
pip install -q omegaconf einops sentencepiece tqdm tensorboard accelerate
pip install -q "descript-audiotools>=0.7.2" descript-audio-codec

# Installer CUDA toolkit pour FlashAttention
conda install -c nvidia cuda-toolkit -y -q

# FlashAttention 2
export CUDA_HOME=$CONDA_PREFIX
pip install -q flash-attn --no-build-isolation

log_step "Dépendances installées"

# Appliquer le patch transformers
cd "$INSTALL_DIR"
cp -r transformers/ "$CONDA_PREFIX/lib/python3.10/site-packages/"
log_step "Patch transformers appliqué"

# =============================================================================
# 7. Créer les scripts de lancement
# =============================================================================
echo ""
echo "7/7 - Création des scripts de lancement..."

mkdir -p "$INSTALL_DIR/output"

# Script de lancement interface Gradio
cat > "$INSTALL_DIR/run_gradio.sh" << 'EOF'
#!/bin/bash
source "$HOME/miniconda3/etc/profile.d/conda.sh"
conda activate yue
export CUDA_HOME=$CONDA_PREFIX
export PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True
cd "$(dirname "$0")/inference"
echo "Interface Gradio: http://localhost:7860"
python gradio_server.py --profile 5 --compile
EOF
chmod +x "$INSTALL_DIR/run_gradio.sh"

log_step "Scripts créés"

# =============================================================================
# Terminé
# =============================================================================
echo ""
echo "=========================================="
echo -e "${GREEN}  Installation terminée !${NC}"
echo "=========================================="
echo ""
echo "Pour lancer l'interface Gradio:"
echo "  cd $INSTALL_DIR && ./run_gradio.sh"
echo ""
echo "Ou pour générer depuis un prompt:"
echo "  cd $INSTALL_DIR && python generate_music.py \"ton prompt ici\""
echo ""
