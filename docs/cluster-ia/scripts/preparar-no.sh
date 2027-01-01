#!/bin/bash
#
# preparar-no.sh
# Deixa uma Orange Pi pronta para ser nó do cluster: nome, modo sem tela
# (headless), pacotes de compilação e firewall aberto só para a rede do cluster.
#
# Uso (na placa, como root):
#   sudo ./preparar-no.sh <nome> <rede-do-cluster>
#   sudo ./preparar-no.sh opad-w1 10.10.0.0/24
#
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Execute como root: sudo $0 <nome> <rede-do-cluster>" >&2
    exit 1
fi

NOME="${1:-}"
REDE="${2:-}"
if [ -z "$NOME" ] || [ -z "$REDE" ]; then
    echo "Uso: sudo $0 <nome> <rede-do-cluster>   (ex.: opad-w1 10.10.0.0/24)" >&2
    exit 1
fi

echo "==> Nome do nó: $NOME"
hostnamectl set-hostname "$NOME"

echo "==> Modo sem tela (o desktop deixa de subir no boot)"
systemctl set-default multi-user.target

echo "==> Pacotes"
apt-get update
apt-get install -y git cmake build-essential curl ufw

echo "==> Firewall: SSH e portas de IA só a partir de $REDE"
ufw default deny incoming
ufw default allow outgoing
ufw allow from "$REDE" to any port 22 proto tcp
ufw allow from "$REDE" to any port 8080:8089 proto tcp    # llama-server
ufw allow from "$REDE" to any port 50052 proto tcp        # rpc-server do llama.cpp
ufw --force enable

echo ""
echo "Pronto. Próximos passos:"
echo "  1. SSH só com chave: docs/ssh-hardening"
echo "  2. llama.cpp e serviço: docs/ia-na-placa"
echo "  3. Reinicie para entrar no modo sem tela: sudo reboot"
