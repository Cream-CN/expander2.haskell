#!/usr/bin/env python3
# 署名：满世界的百花香
import json, subprocess, sys, os
cases = [
 ("label","limit"),("label","0"),("label","1"),("label","2"),("label","3"),("label","4"),
 ("label","ω"),("label","e0"),("label","sho"),("label","q"),("label","Z3"),("label","Z4"),
 ("label","(0,1,ω)"),("label","(0,1,(0,1))"),("label","ω^ω"),("label","ω^ω^ω"),
 ("label","ζ0"),("label","φ2(0)"),("label","(0,1,2)"),("label","(0,1,0,1)"),
 ("gloss","0"),("gloss","1"),("gloss","2"),("gloss","ω"),("gloss","e0"),("gloss","sho"),("gloss","q"),
 ("gloss","Z4"),("gloss","(0,1,(0,1))"),("gloss","(0,1,ω)"),
 ("value","e0"),("value","ω"),("value","q"),
 ("line","e0"),("line","q"),("line","Z4"),
 ("expand","ω",1),("expand","ω",2),("expand","e0",1),("expand","e0",2),
 ("expand","sho",1),("expand","q",1),("expand","q",2),("expand","q",3),
 ("expand","Z3",1),("expand","Z3",2),("expand","Z4",1),("expand","Z4",2),
 ("expand","ω^ω",1),("expand","ω^ω",2),("expand","ω^ω^ω",2),
 ("limit","ω"),("limit","0"),("limit","1"),("limit","e0"),
 ("arity","ω"),("arity","q"),("arity","sho"),("arity","1"),
 ("cmp","ω","e0"),("cmp","e0","ω"),("cmp","e0","e0"),("cmp","q","Z3"),
 ("label","Z5"),("label","Z6"),("label","ζ1"),("label","φ2(0)"),("label","φ2(1)"),("label","φ3(0)"),
 ("label","ω^ω^ω^ω"),("label","(0,1,2,3)"),("label","(0,1,(0,1),(0,1,0,1))"),
 ("label","(0,1,0,1,0)"),("label","(0,1,0,1,0,1)"),("label","(0,1,(0,1),(0,1,0,1),(0,1,0,1,0))"),
 ("expand","e0",3),("expand","sho",2),("expand","q",4),("expand","Z3",3),("expand","Z5",1),("expand","Z5",2),
 ("expand","ω^ω",3),("expand","ζ0",1),("expand","ζ0",2),
 ("gloss","Z5"),("gloss","ζ0"),("gloss","ω^ω^ω"),("gloss","(0,1,2)"),
 ("value","sho"),("value","Z4"),("value","ζ0"),("line","sho"),("line","Z5"),
 ("limit","Z3"),("limit","sho"),("arity","Z4"),("arity","e0"),
 ("cmp","Z4","Z3"),("cmp","ω^ω","e0"),("cmp","ζ0","ω^ω"),
]
hs=[]; js=[]
for c in cases:
    op=c[0]
    if op=="cmp":
        hs.append("%s\t%s\t%s"%c); js.append(json.dumps({"op":op,"a":c[1],"b":c[2]}))
    elif len(c)>2:
        hs.append("%s\t%s\t%d"%c); js.append(json.dumps({"op":op,"text":c[1],"n":c[2]}))
    else:
        hs.append("%s\t%s"%c); js.append(json.dumps({"op":op,"text":c[1]}))
open("/tmp/hsreq.txt","w").write("\n".join(hs)+"\n")
open("/tmp/jsreq.txt","w").write("\n".join(js)+"\n")
jsrun = subprocess.run(["node","test/fbss_js_ref.js","test/FBSS-Zomega-v13.js"], input="\n".join(js)+"\n", text=True, capture_output=True)
jsout = jsrun.stdout.strip().split("\n")
hsrun = subprocess.run([".build/fbss_probe.exe"], input="\n".join(hs)+"\n", text=True, capture_output=True)
hsout = hsrun.stdout.strip().split("\n")
bad=0
for i,c in enumerate(cases):
    j = jsout[i] if i < len(jsout) else "<missing>"
    h = hsout[i] if i < len(hsout) else "<missing>"
    try:
        jj = json.loads(j)
        jr = jj.get("result") if jj.get("ok") else "ERR:"+jj.get("error","")
    except Exception:
        jr = j
    def norm(x):
        t=str(x)
        if t=="None": return None
        if t.lower() in ("true","false"): return t.lower()
        try: return json.loads(t)
        except Exception: return t
    same = (norm(jr)==norm(h))
    if not same:
        bad+=1
        print("DIFF %-22s js=%r hs=%r" % (" ".join(map(str,c)), jr, h))
print("total=%d diffs=%d" % (len(cases), bad))
