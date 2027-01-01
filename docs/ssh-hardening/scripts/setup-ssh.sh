#!/bin/bash
#
# setup-ssh.sh
# Instala o servidor SSH e deixa o acesso só por chave: sem senha e sem
# login direto do root.
#
# Uso (na Orange Pi, como root):
#   sudo ./setup-ssh.sh <usuario>
#
# <usuario> é a conta que vai entrar por SSH. Ela precisa ter pelo menos uma
# chave pública em ~/.ssh/authorized_keys; sem isso o script para, para não
# trancar você fora da placa.
#
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Execute como root: sudo $0 <usuario>" >&2
    exit 1
fi

USUARIO="${1:-}"
if [ -z "$USUARIO" ]; then
    echo "Uso: sudo $0 <usuario>" >&2
    exit 1
fi

if ! id "$USUARIO" >/dev/null 2>&1; then
    echo "Erro: o usuário '$USUARIO' não existe." >&2
    exit 1
fi

HOME_USUARIO="$(getent passwd "$USUARIO" | cut -d: -f6)"
CHAVES="${HOME_USUARIO}/.ssh/authorized_keys"

if [ ! -s "$CHAVES" ]; then
    echo "Erro: ${CHAVES} não existe ou está vazio." >&2
    echo "Copie sua chave antes, a partir do seu computador:" >&2
    echo "  ssh-copy-id ${USUARIO}@IP-DA-PLACA" >&2
    exit 1
fi

echo "==> Instalando o servidor SSH"
apt-get update
apt-get install -y openssh-server

echo "==> Gravando a configuração em /etc/ssh/sshd_config.d/99-opi4pro.conf"
mkdir -p /etc/ssh/sshd_config.d
cat > /etc/ssh/sshd_config.d/99-opi4pro.conf <<CONF
# Gerado por opi4pro/docs/ssh-hardening/scripts/setup-ssh.sh
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
AllowUsers ${USUARIO}
CONF

# Versões antigas deste script gravavam 99-custom-access.conf liberando o root
# por senha. Se ele existir, sai do caminho.
if [ -f /etc/ssh/sshd_config.d/99-custom-access.conf ]; then
    mv /etc/ssh/sshd_config.d/99-custom-access.conf \
       /etc/ssh/sshd_config.d/99-custom-access.conf.desativado
    echo "    - 99-custom-access.conf antigo desativado"
fi

echo "==> Validando a configuração"
sshd -t

systemctl enable ssh
systemctl reload ssh

echo ""
echo "Concluído. Antes de fechar esta sessão, abra outro terminal e teste:"
echo "  ssh ${USUARIO}@IP-DA-PLACA"
