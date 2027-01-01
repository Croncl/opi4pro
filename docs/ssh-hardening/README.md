[← voltar ao índice do opi4pro](../../README.md)

# SSH seguro no Orange Pi 4 Pro

Deixa o acesso por SSH só com chave: sem login por senha e sem entrar direto como root.

> Testado no Orange Pi 4 Pro (Allwinner A733) com Debian/Armbian.

## Por quê

A imagem da Orange Pi vem com usuários e senhas padrão conhecidos. Com o login por senha ligado, qualquer
máquina da rede pode tentar adivinhar a senha (força bruta). Com chave, não há senha para adivinhar.

## Pré-requisitos

- Acesso à placa (teclado e monitor ou um SSH que já funcione)
- Um usuário comum na placa, com `sudo`
- Um par de chaves no seu computador (`ssh-keygen -t ed25519` se ainda não tiver)

## Passo a passo

### 1. Copie a sua chave para a placa

No **seu computador**:

```bash
ssh-copy-id usuario@IP-DA-PLACA
ssh usuario@IP-DA-PLACA        # deve entrar sem pedir a senha da conta
```

### 2. Rode o script na placa

Na **Orange Pi**:

```bash
git clone https://github.com/Croncl/opi4pro.git
cd opi4pro/docs/ssh-hardening
sudo ./scripts/setup-ssh.sh usuario
```

O script para sem mudar nada se o usuário não tiver chave em `~/.ssh/authorized_keys`.

### 3. Teste antes de fechar a sessão

Abra **outro** terminal e entre de novo. Só feche a sessão antiga depois que a nova funcionar:

```bash
ssh usuario@IP-DA-PLACA
ssh -o PubkeyAuthentication=no usuario@IP-DA-PLACA   # deve ser recusado
```

### 4. Troque as senhas padrão

O SSH já não aceita senha, mas o console local aceita. Troque as senhas padrão da imagem:

```bash
sudo passwd root
sudo passwd orangepi     # se a conta existir
```

## Resumo

| Item | Valor |
|---|---|
| Arquivo de configuração | `/etc/ssh/sshd_config.d/99-opi4pro.conf` |
| Login por senha | desligado |
| Login direto do root | desligado |
| Quem pode entrar | só o usuário passado ao script |

## Se você rodou a versão antiga deste script

A versão anterior (na pasta `nvme-migration`) liberava o root por senha e definia uma senha fixa. Rodar o
script novo desativa aquela configuração (`99-custom-access.conf`). Troque também a senha do root, como no
passo 4.
