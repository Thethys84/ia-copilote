#!/usr/bin/env bash
# check-before-commit.sh - Vérifications de pré-validation avant commit pour ia-copilote
# Détecte les régressions et erreurs connues avant tout commit.

set -euo pipefail

# Racine du dépôt Git (calculée depuis l'emplacement du script)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_ROOT="$(git -C "$SCRIPT_DIR" rev-parse --show-toplevel 2>/dev/null || (cd "$SCRIPT_DIR/../.." && pwd -P))"
cd "$REPO_ROOT"

echo "=== Vérifications avant commit (ia-copilote) ==="
echo ""

FAILED_CHECKS=()

# -----------------------------------------------------------------------------
# 1. Vérification de syntaxe QML (qmllint)
# -----------------------------------------------------------------------------
echo -n "[1/4] Vérification de la syntaxe QML (qmllint)... "
QML_FILES=()
while IFS= read -r f; do
    [ -n "$f" ] && QML_FILES+=("$f")
done < <(git ls-files -co --exclude-standard '*.qml')

QMLLINT_ERRORS=0
QMLLINT_DETAILS=""

for qml in "${QML_FILES[@]}"; do
    if [ -f "$qml" ]; then
        err_count=$(/usr/lib/qt6/bin/qmllint "$qml" 2>&1 | grep -c "^Error:" || true)
        if [ "$err_count" -gt 0 ]; then
            QMLLINT_ERRORS=$((QMLLINT_ERRORS + err_count))
            QMLLINT_DETAILS+="\n  - $qml : $err_count erreur(s)"
        fi
    fi
done

if [ "$QMLLINT_ERRORS" -eq 0 ]; then
    echo "PASS (${#QML_FILES[@]} fichiers .qml vérifiés, 0 erreur)"
else
    echo "FAIL ($QMLLINT_ERRORS erreur(s) détectée(s))"
    echo -e "$QMLLINT_DETAILS"
    FAILED_CHECKS+=("1. Syntaxe QML (qmllint)")
fi

# -----------------------------------------------------------------------------
# 2. Références interdites (fichiers suivis par Git)
# -----------------------------------------------------------------------------
echo -n "[2/4] Recherche de références interdites (IrisAiChatService, ~/.config/quickshell, /home/thethys)... "

P1="IrisAiChatService"
P2="~/\.config/quickshell"
P3="/home/thethys"
FORBIDDEN_PATTERN="${P1}|${P2}|${P3}"

FORBIDDEN_MATCHES=$(git grep -n -E "$FORBIDDEN_PATTERN" -- ":(exclude)scripts/dev/check-before-commit.sh" 2>/dev/null || true)

if [ -z "$FORBIDDEN_MATCHES" ]; then
    echo "PASS (aucune référence interdite trouvée dans les fichiers suivis)"
else
    echo "FAIL (référence(s) interdite(s) trouvée(s)) :"
    while IFS= read -r line; do
        echo "  $line"
    done <<< "$FORBIDDEN_MATCHES"
    FAILED_CHECKS+=("2. Références interdites")
fi

# -----------------------------------------------------------------------------
# 3. Propriétés QML connues comme inexistantes (textInteraction)
# -----------------------------------------------------------------------------
echo -n "[3/4] Recherche de propriétés QML inexistantes (textInteraction)... "
BAD_PROPS=$(git grep -n "textInteraction" -- "*.qml" 2>/dev/null || true)

if [ -z "$BAD_PROPS" ]; then
    echo "PASS (aucune propriété 'textInteraction' dans les fichiers .qml)"
else
    echo "FAIL ('textInteraction' détecté dans un ou plusieurs fichiers .qml) :"
    while IFS= read -r line; do
        echo "  $line"
    done <<< "$BAD_PROPS"
    FAILED_CHECKS+=("3. Propriété QML inexistante (textInteraction)")
fi

# -----------------------------------------------------------------------------
# 4. Fichiers résiduels (__pycache__, *.bak, *.orig)
# -----------------------------------------------------------------------------
echo -n "[4/4] Recherche de fichiers résiduels (__pycache__, *.bak, *.orig)... "
RESIDUAL_FILES=$(git status --porcelain | grep -E "__pycache__|\.bak$|\.orig$" || true)

if [ -z "$RESIDUAL_FILES" ]; then
    echo "PASS (aucun fichier résiduel détecté)"
else
    echo "FAIL (fichier(s) résiduel(s) détecté(s)) :"
    while IFS= read -r line; do
        echo "  $line"
    done <<< "$RESIDUAL_FILES"
    FAILED_CHECKS+=("4. Fichiers résiduels")
fi

# -----------------------------------------------------------------------------
# 5. Résumé final
# -----------------------------------------------------------------------------
echo ""
echo "=== Résumé final ==="
if [ ${#FAILED_CHECKS[@]} -eq 0 ]; then
    echo "OK"
    exit 0
else
    echo "ÉCHEC - Vérification(s) échouée(s) :"
    for failed in "${FAILED_CHECKS[@]}"; do
        echo "  - $failed"
    done
    exit 1
fi
