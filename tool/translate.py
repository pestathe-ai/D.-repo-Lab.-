"""Traduce in italiano i testi del catalogo con modelli aperti, senza servizi a pagamento.

Uso: python tool/translate.py <cartella> <cartella modelli>
Legge testi.json, aggiunge "it" a catalogo.json. Le traduzioni già fatte
restano in traduzioni.json e non si rifanno.
Modelli OPUS-MT dell'Università di Helsinki (CC-BY 4.0 / Apache 2.0).
"""
import hashlib, json, os, re, subprocess, sys, time

DIR, MODELS = sys.argv[1], sys.argv[2]
EN_IT = "Helsinki-NLP/opus-mt-tc-big-en-it"
MUL_EN = "Helsinki-NLP/opus-mt-tc-bible-big-mul-deu_eng_nld"  # da ogni lingua all'inglese
VERSION = "1"  # da cambiare per ritradurre tutto

OTHER = re.compile(r"[\u4e00-\u9fff\u3040-\u30ff\uac00-\ud7af\u0400-\u04ff\u0600-\u06ff\u0e00-\u0e7f\u0900-\u097f]")
EMOJI = re.compile(r"[\U0001F000-\U0001FAFF\u2600-\u27BF\u2B00-\u2BFF\uFE0F\u200D✦✧★☆]+")

import ctranslate2
from transformers import AutoTokenizer


class Model:
    def __init__(self, name):
        out = os.path.join(MODELS, name.split("/")[1])
        if not os.path.exists(os.path.join(out, "model.bin")):
            subprocess.run(["ct2-transformers-converter", "--model", name, "--output_dir", out,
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
    return "altro" if len(OTHER.findall(t)) >= 3 else "en"


CJK_RUN = re.compile(r"[\u3000-\u30ff\u4e00-\u9fff\uac00-\ud7af\uff00-\uffef]+")


def one_language(t):
    """Se il testo è bilingue tiene solo la parte inglese, che si traduce meglio."""
    if lang(t) == "en":
        return t
    parts = [p.strip(" -–—/|:;,.()[]·") for p in CJK_RUN.split(t)]
    best = max(parts, key=len)
    return best if len(re.findall(r"\b[a-z]{2,}\b", best)) >= 6 else t


def sentences(t):
    t = one_language(t)
    t = EMOJI.sub(" ", t)
    t = re.sub(r"\s+", " ", t).strip()
    parts = re.split(r"(?<=[.!?])\s+(?=[A-Z0-9\"'(])|(?<=[。！？])", t)
    return [p.strip() for p in parts if p and p.strip()]


def key(s):
    return hashlib.sha1((VERSION + s).encode()).hexdigest()[:16]


# "skill" e i nomi dei prodotti restano come sono.
FIXES = [
    (r"\bun['’]\s?skill\b", "una skill"), (r"\bagent[ei]?e? skills?\b|\bskills? (degli|dell['’]) ?agent[ei]\b", "skill per agenti"),
    (r"\b([Aa]gent[ei]) di codifica\b", r"\1 di programmazione"),
    (r"\bcoltello svizzero( dell['’]esercito)?\b", "coltellino svizzero"),
    (r"\bskills\b", "skill"), (r"\brepositorio\b", "repository"),
]


def fix(src, it):
    if re.search(r"\bskills?\b", src, re.I):
        it = re.sub(r"\b(abilità|competenze|competenza|capacità)\b", "skill", it, flags=re.I)
    for a, b in FIXES:
        it = re.sub(a, b, it, flags=re.I)
    it = re.sub(r"^[-–:,.\s]+", "", it)
    it = re.sub(r"\s+([,.;:!?])", r"\1", it)
    return it[:1].upper() + it[1:]


# Nomi di patch molto comuni che il modello traduce male.
NAMES = {
    "block tracking": "Blocca il tracciamento", "block telemetry": "Blocca la telemetria",
    "disable tracking": "Disattiva il tracciamento", "disable telemetry": "Disattiva la telemetria",
    "disable analytics": "Disattiva le analisi", "disable trackers": "Disattiva i tracciatori",
    "spoof signature": "Simula la firma originale", "spoof client": "Simula un altro client",
    "sanitize sharing links": "Pulisci i link condivisi", "clone app": "Duplica l'app",
    "disable nags": "Disattiva gli avvisi insistenti", "amoled dark theme": "Tema scuro AMOLED",
    "morphe settings": "Impostazioni di Morphe", "downloads": "Download",
    "hide rating prompts": "Nascondi le richieste di valutazione",
    "gmscore support": "Accesso Google senza root (GmsCore)", "allow screenshots": "Consenti gli screenshot",
}
VERBS = {"Nascondere": "Nascondi", "Disattivare": "Disattiva", "Disabilitare": "Disattiva", "Disabilita": "Disattiva",
         "Rimuovere": "Rimuovi", "Abilitare": "Abilita", "Bloccare": "Blocca", "Mostrare": "Mostra",
         "Aggiungere": "Aggiungi", "Bypassare": "Aggira", "Bypassa": "Aggira", "Mantenere": "Mantieni"}


def patch_name(src, name):
    if src.lower() in NAMES:
        return NAMES[src.lower()]
    first, _, rest = name.partition(" ")
    return f"{VERBS.get(first, first)} {rest}".strip()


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

    morphe = json.load(open(path("morphe_testi.json"))) if os.path.exists(path("morphe_testi.json")) else None
    for x in morphe["sources"] if morphe else []:
        visit(x["about"].get("s", ""))
        visit(x["about"].get("l", ""))
        for p in x["p"]:
            visit(p["n"])
            visit(p.get("d", ""))

    groups = {"en": [], "altro": []}
    for k, s in need.items():
        if not re.search(r"\w{2}", s):
            cache[k] = s
        else:
            groups[lang(s)].append((k, s))
    print("frasi da tradurre:", {g: len(v) for g, v in groups.items()}, flush=True)

    pivot = [(k, s, s) for k, s in groups["en"]]
    if groups["altro"]:
        en = model(MUL_EN).run([">>eng<< " + s for _, s in groups["altro"]])
        pivot += [(k, s, e) for (k, s), e in zip(groups["altro"], en)]
    pivot.sort(key=lambda x: len(x[2]))
    for i in range(0, len(pivot), 2000):
        part = pivot[i:i + 2000]
        for (k, s, e), it in zip(part, model(EN_IT).run([e for _, _, e in part])):
            # Uscita quasi senza lettere: non riuscita, ci penserà il telefono.
            good = len(re.findall(r"[^\W\d_]", it)) >= max(4, 0.3 * len(re.findall(r"[^\W\d_]", s)))
            cache[k] = fix(e, it) if good else ""
        print(f"{i + len(part)}/{len(pivot)} {time.time() - start:.0f}s", flush=True)

    def it(t):
        return " ".join(cache[key(s)] for s in sentences(t)).strip()

    missing = 0
    for r in cat["repos"]:
        x = texts.get(r["full_name"])
        if not x:
            continue
        out = {"s": it(x.get("s", "")), "l": it(x.get("l", "")),
               "k": [{"n": q["n"], "d": it(q["d"])} for q in x.get("k", [])], "c": x.get("c", 0)}
        if x.get("s") and not out["s"]:
            missing += 1
            continue
        r["it"] = {k: v for k, v in out.items() if v}
    json.dump(cat, open(path("catalogo.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    if morphe:
        for x in morphe["sources"]:
            x["about"] = {k: it(v) or v for k, v in x["about"].items()}
            for p in x["p"]:
                name = patch_name(p["n"], it(p["n"]))
                if name and name.lower() != p["n"].lower():
                    p["i"] = name
                if p.get("d"):
                    p["d"] = it(p["d"]) or p["d"]
        json.dump(morphe, open(path("morphe.json"), "w"), ensure_ascii=False, separators=(",", ":"))
    json.dump({k: v for k, v in cache.items() if k in used}, open(path("traduzioni.json"), "w"),
              ensure_ascii=False, separators=(",", ":"))
    print(f"traduzioni: {len(pivot)} nuove, {len(used)} in tutto, {missing} progetti senza, "
          f"{os.path.getsize(path('catalogo.json')) // 1024} KB, {time.time() - start:.0f}s")


main()
