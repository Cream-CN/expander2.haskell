#!/usr/bin/env python3
# 署名：满世界的百花香
"""随机差分：对一批由文法生成/组合得到的显式记法，比较 label/gloss/value/line/expand。"""
import json, random, subprocess, sys

random.seed(20261213)
atoms = ["0","1","2","3","ω","e0","sho","q","Z3","Z4","Z5","Z6","ζ0","ζ1","φ2(0)","φ2(1)","φ3(0)","ω^ω","ω^ω^ω","ω^ω^ω^ω","e0^e0"]
cols = ["0","1","(0,1)","(0,1,0,1)","(0,1,0,1,0)","ω","e0","(0,1,ω)","(0,1,(0,1))","(0,1,2)","(0,1,2,3)"]
terms = list(atoms)
for _ in range(40):
    k = random.choice([2,3,4,5])
    seq = ["0"] + [random.choice(cols) for _ in range(k-1)]
    terms.append("(" + ",".join(seq) + ")")
for _ in range(20):
    terms.append(random.choice(["ω","e0","ω^ω","ζ0"]) + "^" + random.choice(["2","3","ω"]))
terms += ["(0,1,ω,e0)","(0,1,ω,e0,sho)","(0,1,ω,ε0,q)","(0,1,(0,1),ω)","ω·2","ω·3","ω^2","ω^3"]

cases = []
for t in terms:
    cases.append(("label", t))
    cases.append(("gloss", t))
    if random.random() < 0.5: cases.append(("value", t))
    if random.random() < 0.4: cases.append(("line", t))
    if random.random() < 0.5: cases.append(("expand", t, random.choice([1,1,2,2,3])))
pairs = [(random.choice(terms), random.choice(terms)) for _ in range(25)]
for a,b in pairs: cases.append(("cmp", a, b))
cases.append(("limit", "limit")); cases.append(("arity","q"))

hs=[]; js=[]
for c in cases:
    op=c[0]
    if op=="cmp": hs.append("%s\t%s\t%s"%c); js.append(json.dumps({"op":op,"a":c[1],"b":c[2]}))
    elif len(c)>2: hs.append("%s\t%s\t%d"%c); js.append(json.dumps({"op":op,"text":c[1],"n":c[2]}))
    else: hs.append("%s\t%s"%c); js.append(json.dumps({"op":op,"text":c[1]}))
open("/tmp/fz_hs.txt","w").write("\n".join(hs)+"\n"); open("/tmp/fz_js.txt","w").write("\n".join(js)+"\n")
jsr = subprocess.run(["node","test/fbss_js_ref.js","test/FBSS-Zomega-v13.js"], input="\n".join(js)+"\n", text=True, capture_output=True)
hsr = subprocess.run([".build/fbss_probe.exe"], input="\n".join(hs)+"\n", text=True, capture_output=True)
jout=jsr.stdout.strip().split("\n"); hout=hsr.stdout.strip().split("\n")
def norm(x):
    t=str(x)
    if t=="None": return None
    if t.lower() in ("true","false"): return t.lower()
    try: return json.loads(t)
    except Exception: return t
bad=0; checked=0
for i,c in enumerate(cases):
    if i>=len(jout) or i>=len(hout):
        print("MISSING", i, c, "js?", i<len(jout), "hs?", i<len(hout)); bad+=1; continue
    j=json.loads(jout[i]); h=hout[i]
    ok=j.get("ok")
    jr=j.get("result") if ok else "ERR"
    hr=("ERR" if h.startswith("ERR:") else h)
    checked+=1
    if norm(jr)!=norm(hr):
        bad+=1
        if bad<=12: print("DIFF %-30s js=%r hs=%r" % (" ".join(map(str,c))[:30], jr, hr))
print("cases=%d checked=%d diffs=%d js_rc=%d hs_rc=%d" % (len(cases), checked, bad, jsr.returncode, hsr.returncode))
if len(hout)<len(cases): print("hs lines:", len(hout), "last:", hout[-1][:80] if hout else "")
