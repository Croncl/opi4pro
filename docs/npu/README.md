[← voltar ao índice do opi4pro](../../README.md)

# NPU do Orange Pi 4 Pro (Allwinner A733)

Como ligar a NPU de 3 TOPS, deixar isso automático e cair para a CPU quando ela não estiver disponível.

> A NPU funciona nas imagens oficiais com kernel 5.15 (Debian 11, Debian 12 e Ubuntu 22.04), segundo o
> manual da placa. Os comandos deste guia ainda precisam ser conferidos numa placa real: os nomes de módulo
> e de biblioteca mudam entre versões de imagem.

## Para que a NPU serve (e para que não serve)

```mermaid
flowchart LR
    M[Modelo] --> Q{Que tipo?}
    Q -->|Visão e áudio<br/>YOLO, MobileNet, rosto, CLIP| N[NPU<br/>rápida e fria]
    Q -->|LLM de texto<br/>Qwen, Gemma, Llama| C[CPU<br/>llama.cpp nos 2 núcleos A76]
    N -. falhou ou sem driver .-> C
```

| Bom na NPU | Ruim na NPU |
|---|---|
| Detecção de objetos (YOLOv5n/s) | LLMs de texto: sem KV-cache e só janelas curtas |
| Classificação de imagens (MobileNet) | Modelos com formato de entrada que muda a cada chamada |
| Encoder de visão de um VLM (CLIP, SigLIP) | Modelos grandes (acima de ~0,5 B parâmetros) |
| Detecção e malha de rosto | |

O que outros projetos já mediram no A733:

| Modelo | Onde | Resultado | Fonte |
|---|---|---|---|
| YOLOv5n 640 | NPU | ~9,5 ms por quadro | TrapCompute |
| YOLOv5s 640 | NPU | ~18,4 ms por quadro | TrapCompute |
| MobileCLIP-S0 (visão) | NPU | 22,6 ms por quadro | a733_npu_driver |
| SmolLM2-135M int16 | NPU | 20,7 tokens/s, janela de 32 tokens | a733_npu_driver |
| Qwen2.5-0.5B | NPU | falhou em todas as quantizações | a733_npu_driver |
| Qwen2.5-0.5B Q8_0 | CPU (2×A76) | 18 tokens/s | a733_npu_driver |

**Resumo:** use a NPU para visão e áudio, e a CPU para LLMs. Veja [IA na placa](../ia-na-placa/README.md) para
deixar os LLMs mais rápidos na CPU.

## Como a NPU aparece no sistema

| Peça | O que é |
|---|---|
| `galcore` ou `vipcore` | módulo do kernel (o nome depende da imagem) |
| `/dev/vipcore` | dispositivo que os programas abrem |
| VIPLite (`libVIPlite`) | biblioteca que carrega e roda os modelos `.nb` |
| `network_binary.nb` | modelo já compilado para esta NPU (formato NBG) |

> **Cuidado com versões:** o driver do kernel e o SDK precisam ser da mesma versão. Há relato de uma imagem
> com `galcore` 6.4.18 e SDK 6.4.15 em que os tensores não eram criados; a correção foi usar o driver da mesma
> versão do SDK. O `npu-check.sh` mostra a versão do driver para você comparar.

## Passo a passo

### 1. Conferir

```bash
git clone https://github.com/Croncl/opi4pro.git
cd opi4pro/docs/npu
./scripts/npu-check.sh
```

Se tudo aparecer como `[ok]`, pule para o passo 3.

### 2. Ativar (e deixar automático no boot)

```bash
sudo ./scripts/npu-ativar.sh /caminho/da/libVIPlite
```

O script carrega o módulo, grava `/etc/modules-load.d/npu.conf` para ele subir sozinho, registra o caminho da
biblioteca e roda o `npu-check.sh` no fim. Ele não baixa driver: usa o que a imagem já tem.

### 3. Converter um modelo (no PC, não na placa)

A conversão usa o ACUITY Toolkit num container Docker em um PC x86. Com o exemplo `ai-sdk`:

```bash
git clone https://github.com/ZIFENG278/ai-sdk.git
cd ai-sdk/models
source env.sh v3            # v3 = A733
cp ../scripts/* .

./pegasus_import.sh MeuModelo/
# edite MeuModelo_inputmeta.yml com a média e a escala de entrada do modelo
./pegasus_quantize.sh MeuModelo int16 10
./pegasus_inference.sh MeuModelo/ int16     # compare com: ./pegasus_inference.sh MeuModelo/ float
./pegasus_export_ovx.sh MeuModelo int16
```

O arquivo para a placa fica em `wksp/MeuModelo_int16_nbg_unify/network_binary.nb`.

| Quantização | Quando usar |
|---|---|
| `int16` | padrão seguro: quase a mesma precisão do float |
| `pcq` (int8 por canal) | mais rápida; teste a precisão |
| `uint8` | a mais rápida, mas perdeu precisão nos testes publicados |
| `bf16` | quando as outras perdem demais |

### 4. Rodar na placa

```bash
cd ai-sdk/examples/vpm_run
make AI_SDK_PLATFORM=a733
make install AI_SDK_PLATFORM=a733 INSTALL_PREFIX=./
./vpm_run -s sample.txt -l 10
```

A saída esperada tem `vip lite init OK.` e termina em `vpm run ret=0`.

### 5. Fallback para a CPU

Para um serviço que deve funcionar com ou sem NPU:

```bash
./scripts/npu-ou-cpu.sh \
  "python3 detectar.py --backend npu" \
  "python3 detectar.py --backend cpu"
```

Ele usa a NPU se o `npu-check.sh` passar e, se o comando da NPU falhar, roda o da CPU.

## Deixando a NPU mais eficiente

- **Exporte em NBG** (`_nbg_unify`): o modelo já vem compilado e inicia mais rápido que o projeto OpenVX.
- **Entrada de tamanho fixo:** a NPU trabalha com formatos estáticos; redimensione as imagens antes.
- **Comece por `int16`** e só desça para `pcq` ou `uint8` se o ganho de velocidade compensar a precisão.
- **Pré e pós-processamento na CPU** (redimensionar, NMS do YOLO) e só a rede na NPU.
- **Carregue o modelo uma vez** e deixe o processo rodando; criar a rede custa dezenas de milissegundos.
- **Dissipador e ventoinha:** o SoC chega a 90 °C sob carga contínua e reduz o clock.

## Fontes

- Manual do Orange Pi 4 Pro (seção 3.34, uso da NPU)
- Radxa Cubie A7A, documentação da NPU (ACUITY e `vpm_run`), mesmo SoC A733
- `petayyyy/a733_npu_driver` no GitHub: limites de LLM na NPU e números de CPU
- `jerem-six/TrapCompute` no GitHub: tempos de YOLO na NPU
- `orangepi-xunlong/orangepi-build`, issue 302: incompatibilidade de versão entre driver e SDK
