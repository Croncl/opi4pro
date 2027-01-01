[← voltar ao índice do opi4pro](../../README.md)

# Cluster de IA com várias Orange Pi (e outras máquinas)

Como juntar várias placas com Debian sem tela (headless), cada uma rodando uma IA diferente, e distribuir
trabalhos entre elas. Outras máquinas, como um notebook com GPU, entram no mesmo cluster.

## Três formas de montar

| Forma | Como funciona | Quando usar |
|---|---|---|
| **A. Um modelo por nó** (recomendada) | Cada nó roda seu `llama-server` com um modelo e um papel; um distribuidor manda cada trabalho para o nó certo | Muitos trabalhos pequenos, modelos diferentes, tolerância a falha |
| **B. Um modelo dividido** | O `rpc-server` do llama.cpp (ou o `distributed-llama`) espalha as camadas de um modelo grande pelos nós | Um modelo que não cabe na RAM de uma placa só |
| **C. k3s** | Kubernetes leve; cada IA vira um serviço agendado nos nós | Muitos serviços além de IA, atualizações sem parar o cluster |

> Em rede de 1 Gbit, a forma B fica lenta: cada token troca dados entre os nós. Ela serve para **caber**
> um modelo maior, não para ganhar velocidade. Na forma A cada nó trabalha sozinho e a rede quase não pesa.

## Forma A: um modelo por nó

```mermaid
flowchart LR
    T[trabalhos.jsonl] --> D[distribuir.py<br/>no opad-master]
    D -->|classificar| W1[opad-w1<br/>Qwen 0,8B]
    D -->|resumo| W2[opad-w2<br/>Qwen 2B]
    D -->|resumo, rag| W3[opad-w3<br/>Gemma 2B]
    D -->|codigo| NB[notebook<br/>modelo grande na GPU]
    W1 & W2 & W3 & NB --> R[resultados.jsonl]
    W2 -. caiu .-> D
```

Se um nó cai ou dá erro, o trabalho volta para a fila e outro nó com o mesmo papel tenta. Um papel sem nó
vivo vira erro no resultado, sem travar os outros.

### 1. Preparar cada placa

Comece pelo Debian Server da Orange Pi (sem desktop). Se a imagem tiver desktop, o script desliga:

```bash
git clone https://github.com/Croncl/opi4pro.git
cd opi4pro/docs/cluster-ia
sudo ./scripts/preparar-no.sh opad-w1 10.10.0.0/24
sudo reboot
```

O script dá o nome ao nó, deixa o boot sem tela, instala os pacotes de compilação e fecha o firewall para
tudo que não vem da rede do cluster. Depois, em cada nó:

1. [SSH só com chave](../ssh-hardening/README.md)
2. [llama.cpp como serviço](../ia-na-placa/README.md), cada nó com o seu modelo

Dê IP fixo a cada nó (no roteador, por reserva de DHCP, é o jeito mais simples).

### 2. Descrever os nós

Copie `scripts/nos.exemplo.json` para `nos.json` e ajuste:

```json
[
  {"nome": "opad-w1",  "url": "http://10.10.0.11:8080", "papeis": ["classificar", "extrair"]},
  {"nome": "opad-w2",  "url": "http://10.10.0.12:8080", "papeis": ["resumo"]},
  {"nome": "notebook", "url": "http://10.10.0.50:8080", "papeis": ["codigo", "resumo"]}
]
```

### 3. Distribuir

```bash
python3 scripts/distribuir.py --nos nos.json \
  --entrada scripts/trabalhos.exemplo.jsonl --saida resultados.jsonl
```

Cada linha de `resultados.jsonl` diz qual nó respondeu, quanto tempo levou e a resposta (ou o erro). O
script só usa a biblioteca padrão do Python.

### Como escolher os papéis

| Papel | Modelo sugerido | Nó |
|---|---|---|
| classificar, extrair campos | 0,5 a 0,8 B | placa |
| resumo, RAG com trechos curtos | 1,5 a 2 B | placa |
| visão (câmera, objetos) | YOLO na [NPU](../npu/README.md) | placa com NPU ativa |
| código, textos longos | 7 B ou mais | notebook ou PC com GPU |

## Forma B: um modelo dividido entre os nós

Com o llama.cpp compilado com `-DGGML_RPC=ON` (veja [IA na placa](../ia-na-placa/README.md)):

Em cada nó que empresta a RAM:

```bash
taskset -c 6,7 /opt/llama.cpp/build/bin/rpc-server -H 10.10.0.11 -p 50052 -c -t 2
```

No nó principal:

```bash
/opt/llama.cpp/build/bin/llama-server -m /srv/models/modelo-grande.gguf \
  --rpc 10.10.0.11:50052,10.10.0.12:50052 -ngl 99 --host 10.10.0.10 --port 8080
```

> O `rpc-server` **não tem autenticação**. Ligue só no IP da rede do cluster (`-H 10.10.0.x`), nunca em
> `0.0.0.0` numa rede que chega à internet. O `preparar-no.sh` já limita a porta 50052 à rede do cluster.

Alternativa: o `distributed-llama` (projeto `b4rtaz/distributed-llama`) é otimizado para ARM, mas exige um
número de nós que seja potência de 2 (1, 2, 4, 8) e aceita só alguns modelos já convertidos.

## Forma C: k3s

O `opad-master` já rodou k3s. Faz sentido voltar a ele quando o cluster tiver muitos serviços (IA, bancos,
painéis) e você quiser que um nó que cai tenha os serviços movidos sozinho para outro. Para só distribuir
trabalhos de IA, a forma A é mais simples e gasta menos memória.

## Cuidados

- **O master é o gateway** da rede do cluster: desligar ou reconfigurar a rede dele derruba todos os nós.
- **Energia:** cada placa gasta 5 a 8 W; use uma fonte de 5 V/3 A por placa ou PoE.
- **Temperatura:** dissipador e ventoinha em todos os nós; sob carga o SoC chega a 90 °C.
- **Um trabalho por nó por vez:** com 2 núcleos A76, um `llama-server` por placa atende melhor uma
  requisição de cada vez.

## Fontes

- llama.cpp, documentação do `rpc-server` e guia da Arm de inferência distribuída
- `b4rtaz/distributed-llama` no GitHub (exigência de potência de 2)
- InsiderLLM, A733 com os 2 núcleos A76 (velocidades por modelo)
- Boiling Steam, review do Orange Pi 4 Pro (consumo e temperatura)
