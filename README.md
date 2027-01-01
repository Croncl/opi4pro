# opi4pro

Coleção de guias, tutoriais e scripts para o **Orange Pi 4 Pro** (Allwinner A733) — migração de sistema, configuração de hardware, otimizações e outros usos práticos.

## 📚 Guias disponíveis

| Guia | Descrição |
|---|---|
| [Migrando para NVMe](docs/nvme-migration/README.md) | Roteiro completo para rodar o SO no SSD NVMe mantendo `/boot` no SD card |
| [SSH seguro](docs/ssh-hardening/README.md) | Acesso por SSH só com chave, sem senha e sem login direto do root |
| [IA na placa](docs/ia-na-placa/README.md) | LLMs mais rápidos na CPU: núcleos A76, quantização e serviço |
| [NPU](docs/npu/README.md) | Ativar a NPU de 3 TOPS com verificação automática e fallback para a CPU |
| [Cluster de IA](docs/cluster-ia/README.md) | Várias placas sem tela, cada uma com uma IA, e um distribuidor de trabalhos |
| [Formas de usar](docs/usos/README.md) | Ideias de uso em projetos, do servidor caseiro ao cluster |

> Novos guias serão adicionados conforme o projeto cresce. Veja [CONTRIBUTING.md](CONTRIBUTING.md) se quiser propor um.

## 📁 Estrutura do repositório

```
opi4pro/
├── docs/
│   └── <tema>/
│       ├── README.md          ← guia principal do tema
│       ├── troubleshooting.md ← problemas comuns (se aplicável)
│       └── scripts/           ← scripts de apoio do tema
├── LICENSE
└── CONTRIBUTING.md
```

Cada guia vive em sua própria pasta dentro de `docs/`, com scripts próprios em `scripts/` quando fizer sentido automatizar algum passo.

## 🔧 Sobre o hardware

| Item | Especificação |
|---|---|
| Placa | Orange Pi 4 Pro |
| SoC | Allwinner A733 |
| CPU | 2× Cortex-A76 até 2,0 GHz + 6× Cortex-A55 até 1,79 GHz |
| NPU | até 3 TOPS (Vivante VIP9000) |
| RAM | até 16 GB LPDDR5 |
| Armazenamento | M.2 NVMe (PCIe 3.0), microSD, eMMC opcional |
| Rede | 1× Gigabit Ethernet (PoE opcional), Wi-Fi 6 |
| Energia | 5 V / 3 A por USB-C |
| SO testado | Debian / Armbian |

## Licença

MIT — veja [LICENSE](LICENSE).
