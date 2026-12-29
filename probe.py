import json,urllib.request
def get(u,h={}): return urllib.request.urlopen(urllib.request.Request(u,headers=h),timeout=60)
for m in ["opus-mt-tc-big-en-it","opus-mt-zh-en","opus-mt-mul-en","opus-mt-tc-bible-big-mul-deu_eng_nld","opus-mt-tc-bible-big-mul-mul","opus-mt-ja-en","opus-mt-ko-en","opus-mt-tc-big-zh-en"]:
    n="Helsinki-NLP/"+m
    try:
        d=json.load(get(f"https://huggingface.co/api/models/{n}"))
        f=[s["rfilename"] for s in d["siblings"]]
        refs=json.load(get(f"https://huggingface.co/api/models/{n}/refs?include_prs=1"))
        prs=[]
        for r in refs.get("pullRequests",[]):
            try:
                t=json.load(get(f"https://huggingface.co/api/models/{n}/tree/{r['ref'].replace('/','%2F')}"))
                if any(x["path"]=="model.safetensors" for x in t): prs.append((r["ref"],r["targetCommit"]))
            except Exception as e: pass
        b=get(f"https://huggingface.co/{n}/resolve/main/pytorch_model.bin",{"Range":"bytes=0-3"}).read() if "pytorch_model.bin" in f else None
        print(n,[x for x in f if x.endswith(("bin","safetensors","ot","h5","msgpack"))],"magic",b,prs,flush=True)
    except Exception as e: print(n,"ERR",e,flush=True)
