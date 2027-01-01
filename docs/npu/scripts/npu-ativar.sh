#!/bin/bash
#
# npu-ativar.sh
# Carrega o módulo da NPU, deixa ele subir no boot e grava o caminho da
# biblioteca VIPLite. Não instala driver: usa o que a imagem já traz.
#
# Uso (na Orange Pi):
#   sudo ./npu-ativar.sh [pasta-da-libVIPlite]
#
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Execute como root: sudo $0 [pasta-da-libVIPlite]" >&2
    exit 1
fi

DIR_SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

MODULO=""
for m in galcore vipcore; do
    if modinfo "$m" >/dev/null 2>&1; then MODULO="$m"; break; fi
done

if [ -z "$MODULO" ] && [ ! -e /dev/vipcore ]; then
    echo "Nenhum módulo galcore/vipcore nesta imagem." >&2
    echo "Use uma imagem oficial com kernel 5.15 (Debian 12 ou Ubuntu 22.04), que traz a NPU." >&2
    exit 1
fi

if [ -n "$MODULO" ]; then
    echo "==> Carregando o módulo $MODULO"
    modprobe "$MODULO"
    echo "$MODULO" > /etc/modules-load.d/npu.conf
    echo "    - vai subir sozinho no boot (/etc/modules-load.d/npu.conf)"
fi

if [ -n "${1:-}" ]; then
    echo "==> Gravando o caminho da biblioteca: $1"
    echo "$1" > /etc/ld.so.conf.d/viplite.conf
    ldconfig
    printf 'export NPU_LIB_DIR=%q\n' "$1" > /etc/profile.d/npu.sh
fi

echo "==> Conferindo"
"$DIR_SCRIPT/npu-check.sh"
