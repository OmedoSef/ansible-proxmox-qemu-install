#!/usr/bin/env bash
#
# Creates a local Python virtualenv (.venv) with ansible-core, so nothing
# needs to be installed system-wide.
#
# Usage: ./bootstrap.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VENV_DIR="${SCRIPT_DIR}/.venv"

if [ ! -x "${VENV_DIR}/bin/python3" ]; then
    echo "==> Creating virtualenv in ${VENV_DIR}"
    if ! python3 -m venv "$VENV_DIR" 2>/tmp/bootstrap-venv-err.$$; then
        cat /tmp/bootstrap-venv-err.$$ >&2
        rm -f /tmp/bootstrap-venv-err.$$
        rm -rf "$VENV_DIR"
        echo >&2
        echo "Python's venv module is not installed. On Debian/Ubuntu:" >&2
        echo "  sudo apt install -y python3-venv" >&2
        exit 1
    fi
    rm -f /tmp/bootstrap-venv-err.$$
else
    echo "==> Virtualenv already present: ${VENV_DIR}"
fi

echo "==> Upgrading pip"
"${VENV_DIR}/bin/pip" install --upgrade pip --quiet

echo "==> Installing Python packages (ansible-core)"
"${VENV_DIR}/bin/pip" install --quiet -r "${SCRIPT_DIR}/requirements.txt"

cat <<EOF

==> Environment ready.

Activate it in your shell with:
  source ${VENV_DIR}/bin/activate

Then run, for example:
  cd ansible && ansible-playbook site.yml
EOF
