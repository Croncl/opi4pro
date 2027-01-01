[← voltar ao índice do opi4pro](../../README.md)

# Migrando o Orange Pi 4 Pro para NVMe

Roteiro para rodar o sistema operacional do Orange Pi 4 Pro em um SSD NVMe, mantendo os arquivos de boot no
cartão SD (exigência do U-Boot da Allwinner).

> Testado no Orange Pi 4 Pro (Allwinner A733) com Debian/Armbian.

---

## Onde executar os comandos

Todos os comandos deste guia rodam **na Orange Pi**, pelo teclado e monitor ligados nela ou por SSH a partir
do seu computador:

```bash
ssh usuario@IP-DA-PLACA
```

Para deixar o SSH só com chave, veja o guia [SSH seguro](../ssh-hardening/README.md).

---

## Objetivo

- **Raiz (`/`)**: rodando no SSD NVMe
- **Boot**: os arquivos continuam no cartão SD (compatibilidade com o U-Boot)
- **Durabilidade**: o SD só é lido no início do boot e sofre menos desgaste
- **Estabilidade**: atualizações de kernel não quebram o boot

---

## Por que é complicado

| Limitação | Detalhe |
| --- | --- |
| **SPI Flash de 16 MB** | `/boot` tem cerca de 80 a 100 MB e não cabe na SPI. O SD é obrigatório para os arquivos de boot. |
| **U-Boot sem NVMe** | O U-Boot da Allwinner para o A733 só procura os arquivos de boot no SD ou eMMC e não inicializa o PCIe antes do kernel. O SD precisa ficar na placa (é lido só nos primeiros segundos do boot). |
| **Initramfs sem drivers NVMe** | A imagem padrão não inclui `nvme`, `nvme_core` e `nvme_pci`. Sem eles o kernel não enxerga o SSD no boot. |
| **`boot.cmd` exige a partição 1** | O script de boot procura a partição 1 (`:1`) do disco. Um NVMe sem tabela de partição quebra o boot. |

---

## Pré-requisitos

- Orange Pi 4 Pro iniciando pelo SD ou eMMC, com acesso root
- SSD NVMe instalado na placa
- Internet na Orange Pi
- **Backup**: a Fase 2 apaga tudo o que estiver no NVMe

---

## Uso rápido (script)

As partes repetitivas (drivers no initramfs e o hook contra futuras atualizações de kernel) estão no script
[`setup-nvme-boot.sh`](scripts/setup-nvme-boot.sh). Na Orange Pi:

```bash
git clone https://github.com/Croncl/opi4pro.git
cd opi4pro/docs/nvme-migration
sudo ./scripts/setup-nvme-boot.sh
```

O script cobre as Fases 4 e 8. As outras fases continuam manuais.

---

## Passo a passo

### Fase 1 — Testar o hardware (opcional)

```bash
sudo apt update
sudo apt install fio parted
```

Teste de **leitura** direto no NVMe. O `--readonly` garante que nada é gravado no disco:

```bash
sudo fio --name=leitura --filename=/dev/nvme0n1 --readonly --rw=read --bs=1M --size=1G --direct=1
```

O teste de escrita fica para o fim da Fase 2, quando o NVMe já tem uma partição montada.

### Fase 2 — Particionar o NVMe

> Apaga tudo o que estiver no NVMe. Confira com `lsblk` que `/dev/nvme0n1` é mesmo o SSD.

```bash
lsblk
sudo umount /dev/nvme0n1p1 2>/dev/null || true   # se estiver montado

sudo parted /dev/nvme0n1 --script mklabel gpt
sudo parted /dev/nvme0n1 --script mkpart primary ext4 0% 100%
sudo mkfs.ext4 /dev/nvme0n1p1
```

Teste de escrita (opcional), já gravando no NVMe e não no SD:

```bash
sudo mkdir -p /mnt/nvme
sudo mount /dev/nvme0n1p1 /mnt/nvme
sudo fio --name=escrita --filename=/mnt/nvme/teste_velocidade --size=1G --bs=1M --rw=write --direct=1
sudo rm /mnt/nvme/teste_velocidade
sudo umount /mnt/nvme
```

### Fase 3 — Instalar o sistema no NVMe

```bash
sudo nand-sata-install
```

No menu da ferramenta:

1. **SPI flash boot** → Yes
2. **USB/SATA/NVMe root install** → Yes
3. **Filesystem type** → 1 (ext4)
4. **Confirmar formatação** → Yes

O `nand-sata-install` formata a partição de novo e copia o sistema para ela. Depois, reinicie:

```bash
sudo reboot
```

> É normal o sistema ainda iniciar pelo SD neste ponto. Isso muda depois da Fase 6.

### Fase 4 — Drivers NVMe no initramfs

Automatizada pelo `setup-nvme-boot.sh`. Manualmente (sem duplicar linhas se rodar duas vezes):

```bash
for mod in nvme nvme_core nvme_pci; do
    grep -qx "$mod" /etc/initramfs-tools/modules || echo "$mod" | sudo tee -a /etc/initramfs-tools/modules
done
sudo update-initramfs -u
```

### Fase 5 — Conferir o fstab do NVMe

Descubra o UUID da partição do NVMe:

```bash
sudo blkid /dev/nvme0n1p1
```

Monte a partição e abra o `fstab` **que está dentro do NVMe**:

```bash
sudo mount /dev/nvme0n1p1 /mnt
sudo nano /mnt/etc/fstab
```

Ele precisa ter uma linha para a raiz com o UUID do NVMe. Se não tiver, adicione:

```text
UUID=UUID-DO-NVME  /  ext4  defaults,noatime,commit=600,errors=remount-ro  0  1
```

Saia do editor e desmonte:

```bash
sudo umount /mnt
```

### Fase 6 — Apontar o boot para o NVMe

No SD, edite o arquivo de ambiente do boot:

```bash
sudo nano /boot/orangepiEnv.txt
```

Adicione ao final (ou troque a linha `rootdev` se já existir):

```text
rootdev=/dev/nvme0n1p1
```

### Fase 7 — Manter os arquivos de boot no SD

Depois que a raiz estiver no NVMe, as atualizações de kernel precisam continuar gravando no SD, que é de onde
o U-Boot lê.

Reinicie e confira se o `nand-sata-install` já deixou isso pronto:

```bash
sudo reboot
# depois de voltar:
findmnt /boot
grep -E 'mmcboot|/boot' /etc/fstab
```

Se `findmnt /boot` mostrar o SD, está pronto. Se não mostrar nada, adicione ao `/etc/fstab` (agora o do
NVMe, que é a raiz) a montagem do SD e o bind do diretório de boot dele. Descubra o UUID do SD com
`sudo blkid /dev/mmcblk1p1` e use:

```text
UUID=UUID-DO-SD      /media/mmcboot  ext4  defaults  0  2
/media/mmcboot/boot  /boot           none  bind      0  0
```

```bash
sudo mkdir -p /media/mmcboot
sudo mount -a
findmnt /boot          # deve mostrar /media/mmcboot/boot
```

> Confira o tipo do sistema de arquivos do SD no `blkid` e troque `ext4` se for outro.

### Fase 8 — Hook para atualizações de kernel

Garante que os drivers NVMe não somem do initramfs depois de um `apt upgrade`. Automatizado pelo
`setup-nvme-boot.sh`.

### Fase 9 — Teste final

```bash
sudo reboot
findmnt /        # deve mostrar /dev/nvme0n1p1
findmnt /boot    # deve mostrar o SD
```

---

## Resumo

| Verificação | Comando | Esperado |
| --- | --- | --- |
| Raiz no NVMe | `findmnt /` | `/dev/nvme0n1p1` |
| Boot no SD | `findmnt /boot` | partição do SD |
| Drivers no initramfs | `lsinitramfs /boot/initrd.img-$(uname -r) \| grep nvme` | módulos `nvme` listados |
| Hook instalado | `ls /etc/initramfs-tools/hooks/nvme-drivers` | arquivo existe |

---

## Problemas comuns

Veja [troubleshooting.md](troubleshooting.md) para tela preta, falha de boot depois de atualização e outros
casos.

## Licença

MIT — veja [LICENSE](../../LICENSE).
