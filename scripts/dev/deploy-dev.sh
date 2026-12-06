#!/usr/bin/env bash
# deploy-dev.sh - Déploiement sécurisé du widget ia-copilote en environnement DEV
# Mode par défaut : dry-run (simulation).
# Appliquer avec : ./deploy-dev.sh --apply

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
cd "$REPO_ROOT"

# 1. Vérification de propreté de l'arbre Git
if [[ -n "$(git status --porcelain)" ]]; then
    echo "ERREUR: L'arbre de travail Git contient des modifications non validées." >&2
    echo "Veuillez commiter ou remiser vos modifications avant de déployer." >&2
    git status --short >&2
    exit 1
fi

# 2. Détermination de la version
VERSION="$(git describe --tags --always 2>/dev/null || echo "0.1.0")"
echo "=== Déploiement de ia-copilote ($VERSION) ==="

# 3. Analyse des options CLI
APPLY=false
for arg in "$@"; do
    case "$arg" in
        --apply)
            APPLY=true
            ;;
        -h|--help)
            echo "Usage: $0 [--apply]"
            echo "  Par défaut : mode dry-run (affiche ce qui serait copié sans rien modifier)."
            echo "  --apply    : exécute la sauvegarde, la copie et la vérification des empreintes SHA256."
            exit 0
            ;;
        *)
            echo "ERREUR: Option inconnue '$arg'. Utilisez --apply pour déployer." >&2
            exit 1
            ;;
    esac
done

# 4. Définition et vérifications strictes du chemin cible
TARGET_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/inir/widgets/ia-copilote-dev"

# Interdictions formelles
if [[ "$TARGET_DIR" == *"/widgets/ai-agent"* ]]; then
    echo "ERREUR FATALE DE SÉCURITÉ: La cible ne peut pas être 'ai-agent'." >&2
    exit 1
fi

if [[ "$TARGET_DIR" =~ \.bak_ ]]; then
    echo "ERREUR FATALE DE SÉCURITÉ: La cible ne peut pas être un dossier de sauvegarde (*.bak_*)." >&2
    exit 1
fi

if [[ "$TARGET_DIR" == "$HOME/inir"* && "$TARGET_DIR" != "$HOME/.config/inir"* ]]; then
    echo "ERREUR FATALE DE SÉCURITÉ: Écriture interdite dans '$HOME/inir'." >&2
    exit 1
fi

if [[ "$TARGET_DIR" != "$HOME/.config/inir/widgets/ia-copilote-dev" ]]; then
    echo "ERREUR FATALE: La cible doit être strictement '$HOME/.config/inir/widgets/ia-copilote-dev'." >&2
    exit 1
fi

# Résolution des chemins réels et contrôles de sécurité
REAL_REPO_ROOT="$(realpath -e "$REPO_ROOT")"

if [[ -L "$TARGET_DIR" ]]; then
    echo "ERREUR: La cible existante '$TARGET_DIR' est un lien symbolique. Déploiement refusé." >&2
    exit 1
fi

if [[ -e "$TARGET_DIR" ]]; then
    REAL_TARGET_DIR="$(realpath -e "$TARGET_DIR")"
else
    REAL_PARENT="$(realpath -m "$(dirname "$TARGET_DIR")")"
    REAL_TARGET_DIR="$REAL_PARENT/$(basename "$TARGET_DIR")"
fi

if [[ "$REAL_TARGET_DIR" == "$REAL_REPO_ROOT" || "$REAL_TARGET_DIR" == "$REAL_REPO_ROOT/"* ]]; then
    echo "ERREUR: La cible résolue ('$REAL_TARGET_DIR') est égale ou située dans le dépôt source ('$REAL_REPO_ROOT'). Déploiement refusé." >&2
    exit 1
fi

# 5. Liste des fichiers du widget à déployer
DEPLOY_FILES=(
    "widget.json"
    "AiAgentWidget.qml"
    "CopilotService.qml"
    "NeuralField.qml"
    "KeyboardBridge.qml"
    "PromptField.qml"
    "IconButton.qml"
    "AnswerText.qml"
    "MarkdownBlock.qml"
    "ConfirmCard.qml"
    "CommandNotices.qml"
    "WaitingLabel.qml"
    "Badge.qml"
    "Beam.qml"
    "Caps.qml"
    "SendKey.qml"
    "SettingsPanel.qml"
    "ModelSelector.qml"
    "BackendEditor.qml"
    "QuickPromptEditor.qml"
    "styles/BubblesStyle.qml"
    "styles/ConsoleStyle.qml"
    "styles/OrbStyle.qml"
    "styles/SpotlightStyle.qml"
    "styles/JournalStyle.qml"
    "styles/InstrumentStyle.qml"
    "faces/IrisFace.qml"
    "faces/PrismFace.qml"
    "faces/NihilFace.qml"
    "translations/fr_FR.json"
    "translations/es_419.json"
    "scripts/ai/iris-ai-runner.py"
)

BACKUP_ROOT="${XDG_CONFIG_HOME:-$HOME/.config}/inir/backups"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_DIR="$BACKUP_ROOT/ia-copilote-dev-backup-$TIMESTAMP"

if [[ "$APPLY" == false ]]; then
    echo "[MODE DRY-RUN] Aucune modification ne sera effectuée."
    echo ""
    echo "1. Cible de déploiement :"
    echo "   -> $TARGET_DIR"
    echo ""
    if [[ -e "$TARGET_DIR" ]]; then
        echo "2. Sauvegarde prévue de la cible existante :"
        echo "   -> $TARGET_DIR sera sauvegardé dans $BACKUP_DIR"
    else
        echo "2. Aucune cible existante à sauvegarder."
    fi
    echo ""
    echo "3. Fichiers qui seraient déployés :"
    for f in "${DEPLOY_FILES[@]}"; do
        echo "   • $f -> $TARGET_DIR/$f"
    done
    echo "   • VERSION ($VERSION) -> $TARGET_DIR/VERSION"
    echo ""
    echo "4. Contrôle d'intégrité :"
    echo "   -> Les empreintes SHA256 source et cible seraient comparées après copie."
    echo ""
    echo "Pour appliquer réellement ce déploiement, lancez :"
    echo "  $0 --apply"
    exit 0
fi

# 6. Mode APPLICATION (--apply)
echo "[APPLICATION DU DÉPLOIEMENT]"

# Sauvegarde préalable de la cible existante
if [[ -e "$TARGET_DIR" ]]; then
    mkdir -p "$BACKUP_ROOT"
    echo "Sauvegarde de la cible existante vers $BACKUP_DIR..."
    cp -r "$TARGET_DIR" "$BACKUP_DIR"
fi

mkdir -p "$TARGET_DIR/scripts/ai"

# Copie des fichiers
echo "Copie des fichiers vers $TARGET_DIR..."
for f in "${DEPLOY_FILES[@]}"; do
    mkdir -p "$(dirname "$TARGET_DIR/$f")"
    cp -p "$REPO_ROOT/$f" "$TARGET_DIR/$f"
done

# Écriture du fichier VERSION
echo "$VERSION" > "$TARGET_DIR/VERSION"
echo "Fichier VERSION créé avec : $VERSION"

# Permissions
chmod +x "$TARGET_DIR/scripts/ai/iris-ai-runner.py"

# 7. Vérification des empreintes SHA256
echo ""
echo "Vérification des empreintes SHA256 source/cible :"
ALL_MATCH=true
for f in "${DEPLOY_FILES[@]}"; do
    SRC_SHA="$(sha256sum "$REPO_ROOT/$f" | awk '{print $1}')"
    DST_SHA="$(sha256sum "$TARGET_DIR/$f" | awk '{print $1}')"
    if [[ "$SRC_SHA" == "$DST_SHA" ]]; then
        echo "  ✓ $f [MATCH: ${SRC_SHA:0:12}...]"
    else
        echo "  ✗ $f [MISMATCH!] Source: $SRC_SHA Cible: $DST_SHA" >&2
        ALL_MATCH=false
    fi
done

if [[ "$ALL_MATCH" != true ]]; then
    echo "ERREUR: Échec de vérification des empreintes SHA256 !" >&2
    exit 1
fi

# Rafraîchissement du scan si disponible
ACCEL_BIN="$HOME/.local/share/inir/accel/current/inir-accel"
if [[ -x "$ACCEL_BIN" ]]; then
    "$ACCEL_BIN" scan-widgets "${XDG_CONFIG_HOME:-$HOME/.config}/inir/widgets" 0 >/dev/null 2>&1 || true
fi

echo ""
echo "✓ Déploiement DEV terminé avec succès ($VERSION)."
