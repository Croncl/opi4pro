[← voltar ao índice do opi4pro](../../README.md)

# IA na placa: LLMs mais rápidos no Orange Pi 4 Pro

Como tirar o máximo da CPU do A733 com o `llama.cpp`. Para visão e áudio na NPU, veja o guia da
[NPU](../npu/README.md).

## O que limita a velocidade

A geração de texto depende quase só da **banda de memória** (cerca de 10 a 12 GB/s neste SoC). Cada token
lê o modelo inteiro da RAM, então um modelo com metade do tamanho gera quase o dobro de tokens por segundo.

```mermaid
flowchart LR
    A[Modelo menor<br/>ou mais quantizado] --> B[Menos bytes por token]
    B --> C[Mais tokens/s]
    D[2 núcleos A76<br/>fixados] --> C
    E[Sem throttling<br/>dissipador + ventoinha] --> C
```

## As 7 regras

| # | Regra | Por quê |
|---|---|---|
| 1 | Fixe o `llama.cpp` nos **2 núcleos A76** com `-t 2` | Com os 8 núcleos ficou ~7% mais lento; só nos A55, ~28% mais lento (medido no A733 da Radxa) |
| 2 | Use **Q4_K_M** (ou Q4_0) | Metade do tamanho do Q8 com pouca perda |
| 3 | Prefira modelos de **0,5 a 2 B** | 0,8 B ≈ 12 tok/s, 2 B ≈ 6 tok/s, 4 B ≈ 2,7 tok/s |
| 4 | Deixe o servidor **sempre carregado** | Carregar o modelo é lento; rode o `llama-server` como serviço |
| 5 | Modelos no **NVMe** | Carrega mais rápido que do SD (veja o [guia de NVMe](../nvme-migration/README.md)) |
| 6 | **Dissipador e ventoinha** | O SoC chega a 90 °C e reduz o clock sob carga contínua |
| 7 | Pouca RAM? Use `--no-repack` | Evita duas cópias dos pesos na memória |

Os núcleos A76 deixam os 6 A55 livres para o resto do sistema (coletor de logs, banco, outros serviços).

## Passo a passo

### 1. Descobrir os núcleos grandes

```bash
cd opi4pro/docs/ia-na-placa
./scripts/nucleos-grandes.sh     # no A733 costuma mostrar 6,7
```

### 2. Compilar o llama.cpp

```bash
sudo apt install -y git cmake build-essential
sudo git clone https://github.com/ggml-org/llama.cpp /opt/llama.cpp
cd /opt/llama.cpp
sudo cmake -B build -DGGML_RPC=ON
sudo cmake --build build --config Release -j 6
```

O `-DGGML_RPC=ON` já deixa pronto para o [cluster](../cluster-ia/README.md).

### 3. Medir antes de escolher o modelo

```bash
taskset -c 6,7 /opt/llama.cpp/build/bin/llama-bench -m /srv/models/modelo.gguf -t 2
```

### 4. Rodar como serviço

```bash
sudo useradd --system --no-create-home llama
sudo cp scripts/llama-server@.service /etc/systemd/system/
sudo mkdir -p /etc/llama
sudo cp scripts/exemplo.env /etc/llama/qwen.env     # ajuste MODELO, HOST e CPUS
sudo systemctl daemon-reload
sudo systemctl enable --now llama-server@qwen
curl http://10.10.0.11:8080/health
```

O `llama-server` fala a mesma API da OpenAI, então qualquer projeto que use essa API consegue usá-lo.

## O que esperar

| Modelo (Q4_K_M) | Tokens/s na geração | Uso típico |
|---|---|---|
| ~0,5 a 0,8 B | 12 a 18 | classificar, extrair campos, resumir curto |
| ~1,5 a 2 B | 5 a 6 | assistente, RAG com trechos curtos |
| ~3 a 4 B | 2,5 a 4 | só em lote, sem pressa |

Números de outras placas com o mesmo SoC; meça a sua com o `llama-bench`.

## Fontes

- InsiderLLM, "Radxa Cubie A7A for Local LLMs: Use Two Cores, Not Eight" (mesmo SoC A733)
- `petayyyy/a733_npu_driver` no GitHub (números de CPU)
- Boiling Steam, review do Orange Pi 4 Pro (temperatura e consumo)
