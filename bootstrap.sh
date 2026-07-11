#!/usr/bin/env bash
#
# Cree un virtualenv Python local (.venv) avec ansible-core, pour ne rien
# installer au niveau systeme.
#
# Usage: ./bootstrap.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="${SCRIPT_DIR}/.venv"

if [ ! -x "${VENV_DIR}/bin/python3" ]; then
    echo "==> Creation du virtualenv dans ${VENV_DIR}"
    if ! python3 -m venv "$VENV_DIR" 2>/tmp/bootstrap-venv-err.$$; then
        cat /tmp/bootstrap-venv-err.$$ >&2
        rm -f /tmp/bootstrap-venv-err.$$
        rm -rf "$VENV_DIR"
        echo >&2
        echo "Le module venv de Python n'est pas installe. Sur Debian/Ubuntu:" >&2
        echo "  sudo apt install -y python3-venv" >&2
        exit 1
    fi
    rm -f /tmp/bootstrap-venv-err.$$
else
    echo "==> Virtualenv deja present: ${VENV_DIR}"
fi

echo "==> Mise a jour de pip"
"${VENV_DIR}/bin/pip" install --upgrade pip --quiet

echo "==> Installation des paquets Python (ansible-core)"
"${VENV_DIR}/bin/pip" install --quiet -r "${SCRIPT_DIR}/requirements.txt"

cat <<EOF

==> Environnement pret.

Active-le dans ton shell avec:
  source ${VENV_DIR}/bin/activate

Puis lance par exemple:
  cd ansible && ansible-playbook site.yml
EOF
