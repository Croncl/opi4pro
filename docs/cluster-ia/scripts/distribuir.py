#!/usr/bin/env python3
"""distribuir.py: distribui trabalhos entre os nós do cluster.

Cada nó roda um llama-server (API da OpenAI) com um modelo e um ou mais
papéis (por exemplo "resumo", "codigo", "classificar"). Cada trabalho pede um
papel; o trabalho vai para um nó livre com esse papel. Se o nó falhar, o
trabalho volta para a fila e outro nó com o mesmo papel tenta.

Só usa a biblioteca padrão do Python.

Uso:
    python3 distribuir.py --nos nos.json --entrada trabalhos.jsonl --saida resultados.jsonl

nos.json:
    [{"nome": "opad-w1", "url": "http://10.10.0.11:8080", "papeis": ["resumo"]}, ...]

trabalhos.jsonl (um por linha):
    {"id": "1", "papel": "resumo", "prompt": "Resuma: ..."}
"""
import argparse
import json
import queue
import threading
import time
import urllib.error
import urllib.request


def chamar(url, prompt, max_tokens, timeout):
    corpo = json.dumps({
        "messages": [{"role": "user", "content": prompt}],
        "max_tokens": max_tokens,
    }).encode()
    req = urllib.request.Request(url.rstrip("/") + "/v1/chat/completions", data=corpo,
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        dados = json.load(r)
    return dados["choices"][0]["message"]["content"]


def vivo(url, timeout=3):
    try:
        with urllib.request.urlopen(url.rstrip("/") + "/health", timeout=timeout) as r:
            return r.status == 200
    except (urllib.error.URLError, OSError, ValueError):
        return False


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--nos", required=True)
    ap.add_argument("--entrada", required=True)
    ap.add_argument("--saida", required=True)
    ap.add_argument("--tentativas", type=int, default=3)
    ap.add_argument("--max-tokens", type=int, default=512)
    ap.add_argument("--timeout", type=float, default=300)
    a = ap.parse_args()

    with open(a.nos, encoding="utf-8") as f:
        nos = [n for n in json.load(f) if vivo(n["url"])]
    with open(a.entrada, encoding="utf-8") as f:
        trabalhos = [json.loads(linha) for linha in f if linha.strip()]

    papeis_vivos = {p for n in nos for p in n["papeis"]}
    filas = {p: queue.Queue() for p in papeis_vivos}
    resultados, trava = [], threading.Lock()
    pendentes = threading.Semaphore(0)
    total = 0

    def registrar(res):
        with trava:
            resultados.append(res)
        pendentes.release()

    for t in trabalhos:
        total += 1
        if t["papel"] not in filas:
            registrar({"id": t["id"], "erro": f"nenhum nó vivo com o papel {t['papel']}"})
        else:
            filas[t["papel"]].put((t, 0))

    parar = threading.Event()

    def trabalhar(no):
        falhas_seguidas = 0
        while not parar.is_set():
            pegou = False
            for p in no["papeis"]:
                try:
                    t, tent = filas[p].get_nowait()
                except (queue.Empty, KeyError):
                    continue
                pegou = True
                inicio = time.time()
                try:
                    texto = chamar(no["url"], t["prompt"], a.max_tokens, a.timeout)
                    falhas_seguidas = 0
                    registrar({"id": t["id"], "papel": p, "no": no["nome"],
                               "segundos": round(time.time() - inicio, 2), "resposta": texto})
                except (urllib.error.URLError, OSError, ValueError, KeyError) as e:
                    falhas_seguidas += 1
                    if tent + 1 < a.tentativas:
                        filas[p].put((t, tent + 1))  # outro nó pega
                    else:
                        registrar({"id": t["id"], "papel": p, "erro": str(e)})
                break
            if falhas_seguidas >= 3:
                return  # nó com problema: para de pegar trabalho
            if not pegou:
                time.sleep(0.2)

    fios = [threading.Thread(target=trabalhar, args=(n,), daemon=True) for n in nos]
    for fio in fios:
        fio.start()

    for _ in range(total):
        while not pendentes.acquire(timeout=1):
            if not any(f.is_alive() for f in fios):
                # todos os nós caíram: o que sobrou vira erro
                for p, fila in filas.items():
                    while not fila.empty():
                        t, _tent = fila.get_nowait()
                        registrar({"id": t["id"], "papel": p, "erro": "todos os nós caíram"})
        # um trabalho terminou
    parar.set()

    with open(a.saida, "w", encoding="utf-8") as f:
        for r in sorted(resultados, key=lambda r: str(r["id"])):
            f.write(json.dumps(r, ensure_ascii=False) + "\n")
    erros = sum(1 for r in resultados if "erro" in r)
    print(f"{len(resultados) - erros} ok, {erros} com erro, {len(nos)} nós vivos")


if __name__ == "__main__":
    main()
