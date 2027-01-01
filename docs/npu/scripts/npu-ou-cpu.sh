#!/bin/bash
#
# npu-ou-cpu.sh
# Roda um comando na NPU se ela estiver pronta e, se não estiver (ou se o
# comando da NPU falhar), roda a versão de CPU. Útil em serviços systemd.
#
# Uso:
#   ./npu-ou-cpu.sh "comando-na-npu" "comando-na-cpu"
#
# Exemplo:
#   ./npu-ou-cpu.sh "python3 detectar.py --backend npu" "python3 detectar.py --backend cpu"
#
set -uo pipefail

if [ "$#" -ne 2 ]; then
    echo "Uso: $0 \"comando-na-npu\" \"comando-na-cpu\"" >&2
    exit 2
fi

DIR_SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if "$DIR_SCRIPT/npu-check.sh" --quiet; then
    echo "[npu-ou-cpu] usando a NPU" >&2
    if bash -c "$1"; then
        exit 0
    fi
    echo "[npu-ou-cpu] a NPU falhou; caindo para a CPU" >&2
else
    echo "[npu-ou-cpu] NPU indisponível; usando a CPU" >&2
fi

exec bash -c "$2"
