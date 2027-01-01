[← voltar ao índice do opi4pro](../../README.md)

# Formas de usar o Orange Pi 4 Pro em projetos

Ideias de uso, do mais simples ao cluster, com o recurso da placa que cada uma aproveita.

```mermaid
mindmap
  root((Orange Pi 4 Pro))
    IA local
      LLM pequeno na CPU
      RAG com documentos
      Embeddings
    Visão na NPU
      Câmeras e detecção
      Contagem e presença
    Voz
      Transcrição com Whisper
      Comandos por voz
    Servidor caseiro
      Home Assistant
      Fotos e arquivos
      Monitoramento
    Cluster
      Um modelo por nó
      Fila de trabalhos
    IoT
      Gateway de ESP32
      Painel de sensores
```

## Nos seus projetos

| Projeto | Como a placa entra | Recurso |
|---|---|---|
| SYSOP-AI | Já roda no `opad-master`; o cluster pode dar um nó só para o LLM do nó Plan | CPU, cluster |
| IN-JÚR-IA | Cada jurado de IA num nó diferente do cluster, com o `distribuir.py` mandando o caso para todos | cluster (forma A) |
| LegIA0ff e PrevidIA | RAG local: busca na CPU e um modelo de 1,5 a 2 B para responder, sem enviar dados para fora | CPU |
| cognoia | Um nó dedicado a gerar embeddings (BGE-M3) para os outros projetos | CPU, cluster |
| voice2actio e voice2prompt | Transcrição com Whisper pequeno na CPU; a placa vira o "ouvido" da casa | CPU |
| audio_lab | Pré-processamento de áudio (redução de ruído) antes do Whisper, rodando na placa | CPU, NPU (U-Net) |
| iot-sensor-testbench | A placa recebe os dados dos ESP32 (MQTT), guarda e mostra num painel | servidor |
| strata-llm-base | O notebook com GPU entra no cluster como o nó dos modelos grandes | cluster |

## Ideias gerais

| Uso | O que roda | Recurso principal |
|---|---|---|
| Câmera inteligente | Detecção de pessoas e objetos com YOLO; há um port do Frigate para essa NPU (`frigate_npu_vivante`) | NPU |
| Contagem e presença | YOLOv5n na NPU contando pessoas ou carros em tempo real | NPU |
| Assistente offline | `llama-server` com modelo de 2 B, acessado pela API da OpenAI | CPU |
| Classificador de e-mails ou chamados | Modelo de 0,8 B classificando e extraindo campos em lote | CPU |
| Casa conectada | Home Assistant com automações e voz local | servidor |
| Fotos e arquivos | Immich e Nextcloud (o review da placa rodou os dois juntos, com folga) | servidor |
| Monitoramento | Prometheus e Grafana vigiando os nós do cluster | servidor |
| Runner de CI | Executor do GitHub Actions para testar código em ARM64 | CPU |
| Laboratório de segurança | Alvo e sensor para testes de rede, como no SYSOP-AI | servidor |
| Ensino | Cluster barato para aulas de sistemas distribuídos e Kubernetes | cluster |

## Como escolher

| Se o projeto precisa de... | Comece por |
|---|---|
| texto (responder, resumir, classificar) | [IA na placa](../ia-na-placa/README.md) |
| imagem ou vídeo | [NPU](../npu/README.md) |
| vários modelos ou muitos trabalhos | [Cluster de IA](../cluster-ia/README.md) |
| guardar os dados no SSD | [Migrando para NVMe](../nvme-migration/README.md) |
| acesso remoto seguro | [SSH seguro](../ssh-hardening/README.md) |
