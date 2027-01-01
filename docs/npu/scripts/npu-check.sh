#!/bin/bash
#
# npu-check.sh
# Diz se a NPU do Allwinner A733 está pronta para uso.
#
# Uso:
#   ./npu-check.sh          # mostra o diagnóstico
#   ./npu-check.sh --quiet  # só o código de saída
#
# Saída: 0 = NPU pronta, 1 = não está pronta (use a CPU).
#
set -euo pipefail

QUIET=0
[ "${1:-}" = "--quiet" ] && QUIET=1

ok=1
msg() { [ "$QUIET" -eq 1 ] || echo "$@"; }

# 1. Módulo do kernel (galcore ou vipcore, conforme a imagem)
if grep -qE '^(galcore|vipcore) ' /proc/modules 2>/dev/null; then
    msg "[ok]    módulo da NPU carregado: $(grep -oE '^(galcore|vipcore)' /proc/modules | tr '\n' ' ')"
elif [ -e /dev/vipcore ]; then
    msg "[ok]    módulo embutido no kernel (/dev/vipcore existe)"
else
    msg "[falta] módulo galcore/vipcore não carregado"
    ok=0
fi

# 2. Dispositivo
if [ -e /dev/vipcore ]; then
    msg "[ok]    /dev/vipcore existe"
    if [ ! -r /dev/vipcore ] || [ ! -w /dev/vipcore ]; then
        msg "[aviso] seu usuário não lê/escreve /dev/vipcore; rode com sudo ou ajuste a regra udev"
    fi
else
    msg "[falta] /dev/vipcore não existe"
    ok=0
fi

# 3. Biblioteca VIPLite (o caminho pode vir de NPU_LIB_DIR)
LIB_DIR="${NPU_LIB_DIR:-}"
if [ -z "$LIB_DIR" ]; then
    for d in /usr/lib /usr/lib/aarch64-linux-gnu /usr/local/lib \
             "$HOME"/ai-sdk/viplite-tina/lib/aarch64-none-linux-gnu/v2.0; do
        if ls "$d"/libVIPlite* >/dev/null 2>&1 || ls "$d"/libviplite* >/dev/null 2>&1; then
            LIB_DIR="$d"; break
        fi
    done
fi
if [ -n "$LIB_DIR" ]; then
    msg "[ok]    biblioteca VIPLite em $LIB_DIR"
else
    msg "[falta] biblioteca VIPLite não encontrada (defina NPU_LIB_DIR)"
    ok=0
fi

# 4. Versão do driver no log do kernel (ajuda a achar incompatibilidade com o SDK)
if command -v dmesg >/dev/null 2>&1; then
    ver="$(dmesg 2>/dev/null | grep -ioE '(galcore|vipcore).{0,60}version[^ ]* [0-9.]+' | tail -1 || true)"
    [ -n "$ver" ] && msg "[info]  $ver"
fi

if [ "$ok" -eq 1 ]; then
    msg "NPU pronta."
    exit 0
fi
msg "NPU não está pronta. Use a CPU (veja o fallback no README)."
exit 1
