"""Traduce in italiano i testi del catalogo con modelli aperti, senza servizi a pagamento.

Uso: python tool/translate.py <cartella> <cartella modelli>
Legge testi.json, aggiunge "it" a catalogo.json. Le traduzioni già fatte
restano in traduzioni.json e non si rifanno.
Modelli OPUS-MT dell'Università di Helsinki (CC-BY 4.0 / Apache 2.0).
"""
import hashlib, json, os, re, shutil, subprocess, sys, time

DIR, MODELS = sys.argv[1], sys.argv[2]
EN_IT = "Helsinki-NLP/opus-mt-tc-big-en-it"
ZH_EN = "Helsinki-NLP/opus-mt-zh-en"
MUL_EN = "Helsinki-NLP/opus-mt-mul-en"
VERSION = "1"  # da cambiare per ritradurre tutto

ZH = re.compile(r"[\u4e00-\u9fff]")
OTHER = re.compile(r"[\u3040-\u30ff\uac00-\ud7af\u0400-\u04ff\u0600-\u06ff\u0e00-\u0e7f\u0900-\u097f]")
EMOJI = re.compile(r"[\U0001F000-\U0001FAFF\u2600-\u27BF\u2B00-\u2BFF\uFE0F\u200D✦✧★☆]+")

import ctranslate2
from transformers import AutoTokenizer


def local(name):
    """Scarica il modello e lo salva in safetensors, che si carica sempre."""
    import torch
    from huggingface_hub import snapshot_download
    from safetensors.torch import save_file
    src = snapshot_download(name, allow_patterns=["*.json", "*.spm", "*.txt", "pytorch_model.bin", "model.safetensors"])
    if os.path.exists(os.path.join(src, "model.safetensors")):
        return src
    dst = os.path.join(MODELS, "src-" + name.split("/")[1])
    shutil.copytree(src, dst, dirs_exist_ok=True, ignore=shutil.ignore_patterns("*.bin"))
    w = torch.load(os.path.join(src, "pytorch_model.bin"), map_location="cpu", weights_only=True)
    save_file({k: v.clone().contiguous() for k, v in w.items()},
              os.path.join(dst, "model.safetensors"), metadata={"format": "pt"})
    return dst


class Model:
    def __init__(self, name):
        out = os.path.join(MODELS, name.split("/")[1])
        if not os.path.exists(os.path.join(out, "model.bin")):
            subprocess.run(["ct2-transformers-converter", "--model", local(name), "--output_dir", out,
                            "--quantization", "int8", "--force"], check=True)
        self.tok = AutoTokenizer.from_pretrained(name)
        self.tr = ctranslate2.Translator(out, device="cpu", inter_threads=2,
                                         intra_threads=max(1, (os.cpu_count() or 2) // 2))

    def run(self, texts):
        src = [self.tok.convert_ids_to_tokens(self.tok.encode(t, truncation=True, max_length=300)) for t in texts]
        res = self.tr.translate_batch(src, beam_size=2, max_batch_size=2048, batch_type="tokens",
                                      max_decoding_length=360, repetition_penalty=1.1,
                                      no_repeat_ngram_size=6)
        return [self.tok.decode(self.tok.convert_tokens_to_ids(r.hypotheses[0]), skip_special_tokens=True).strip()
                for r in res]


_models = {}


def model(n):
    if n not in _models:
        _models[n] = Model(n)
    return _models[n]


def lang(t):
    if len(OTHER.findall(t)) >= 3:
        return "altro"
    if len(ZH.findall(t)) >= 3:
        return "zh"
    return "en"


def sentences(t):
    t = EMOJI.sub(" ", t)
    t = re.sub(r"\s+", " ", t).strip()
    parts = re.split(r"(?<=[.!?])\s+(?=[A-Z0-9\"'(])|(?<=[。！？])", t)
    return [p.strip() for p in parts if p and p.strip()]


def key(s):
    return hashlib.sha1((VERSION + s).encode()).hexdigest()[:16]


# "skill" e i nomi dei prodotti restano come sono.
def fix(src, it):
    if re.search(r"\bskills?\b", src, re.I):
        it = re.sub(r"\b(abilità|competenze|competenza|capacità)\b", "skill", it, flags=re.I)
    it = re.sub(r"\s+([,.;:!?])", r"\1", it)
    return it[:1].upper() + it[1:]


def main():
    start = time.time()
    path = lambda n: os.path.join(DIR, n)
    texts = json.load(open(path("testi.json")))
    cat = json.load(open(path("catalogo.json")))
    cache = json.load(open(path("traduzioni.json"))) if os.path.exists(path("traduzioni.json")) else {}

    need, used = {}, set()

    def visit(t):
        for s in sentences(t):
            k = key(s)
            used.add(k)
            if k not in cache:
                need[k] = s

    def every(x):
        yield x.get("s", "")
        yield x.get("l", "")
        for q in x.get("k", []):
            yield q["d"]

    for x in texts.values():
        for t in every(x):
            visit(t)

    groups = {"en": [], "zh": [], "altro": []}
    for k, s in need.items():
        if not re.search(r"\w{2}", s):
            cache[k] = s
        else:
            groups[lang(s)].append((k, s))
    print("frasi da tradurre:", {g: len(v) for g, v in groups.items()}, flush=True)

    pivot = [(k, s, s) for k, s in groups["en"]]
    for g, m in (("zh", ZH_EN), ("altro", MUL_EN)):
        if groups[g]:
            en = model(m).run([s for _, s in groups[g]])
            pivot += [(k, s, e) for (k, s), e in zip(groups[g], en)]
    pivot.sort(key=lambda x: len(x[2]))
    for i in range(0, len(pivot), 2000):
        part = pivot[i:i + 2000]
        for (k, s, e), it in zip(part, model(EN_IT).run([e for _, _, e in part])):
            cache[k] = fix(e, it) if it else e
        print(f"{i + len(part)}/{len(pivot)} {time.time() - start:.0f}s", flush=True)

    def it(t):
        return " ".join(cache[key(s)] for s in sentences(t)).strip()

    for r in cat["repos"]:
        x = texts.get(r["full_name"])
        if not x:
            continue
        out = {"s": it(x.get("s", "")), "l": it(x.get("l", "")),
               "k": [{"n": q["n"], "d": it(q["d"])} for q in x.get("k", [])], "c": x.get("c", 0)}
        r["it"] = {k: v for k, v in out.items() if v}
    json.dump(cat, open(path("catalogo.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    json.dump({k: v for k, v in cache.items() if k in used}, open(path("traduzioni.json"), "w"),
              ensure_ascii=False, separators=(",", ":"))
    print(f"traduzioni: {len(pivot)} nuove, {len(used)} in tutto, "
          f"{os.path.getsize(path('catalogo.json')) // 1024} KB, {time.time() - start:.0f}s")


main()
