(function(){
"use strict";
/*
 * Independent finite-proof admission. NOT a claim that this is the unique
 * historical FBSS. No clock, no prompt normalization, no old address syntax.
 * One completed run of j+1 genuine pairs supplies the integer j.
 * A width d admits a bounded (at most d pair runs) finite proof.
 * Non-proof branches use a lexicographic (d+1)-tuple of natural numbers.
 */
function finiteProofAdmission(){
  const alpha="[],"+"0123456789";
  const safe=n=>Number.isSafeInteger(n)&&n>=0;
  // Decimal tokens above 2^53 are lossless strings *inside the checker*.
  // The certificate alphabet has no quote or '#'; this encoding is injective.
  const ord=v=>v<=9007199254740991n?Number(v):"#"+v;
  const int=v=>{if(safe(v)||typeof v==='bigint'&&v>=0n)return BigInt(v);
    if(typeof v==='string'&&/^#[0-9]+$/.test(v))return BigInt(v.slice(1));
    throw Error("proof invalid");};
  const twice=k=>ord(2n*int(k));
  const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b), arr=Array.isArray;
  const bad=()=>{throw Error("proof invalid");};
  const ok=p=>{if(!p)bad();};
  const len=(x,n)=>ok(arr(x)&&x.length===n);
  const ff=[0], z=[], succ=x=>[0,x], plus=(x,y)=>[1,x,y], mul=(x,y)=>[2,x,y];
  const eq=(x,y)=>[1,x,y], mem=(x,y)=>[2,x,y], imp=(A,B)=>[3,A,B], all=(v,A)=>[4,v,A];
  const no=A=>imp(A,ff), exists=(v,A)=>no(all(v,no(A)));
  const both=(A,B)=>no(imp(A,no(B))), iff=(A,B)=>both(imp(A,B),imp(B,A));
  const dt=k=>eq(plus(0,succ(twice(k))),ord(int(k)));
  const dlit=k=>[dt(k),[[12]]]; // elementary derived theorem for natural <.
  const letters=o=>Array.from(JSON.stringify(o),ch=>alpha.indexOf(ch)+1);
  function theory(k){
    // Variables are natural numbers: v modulo k is the logical type.
    const K=int(k);k=ord(K);const type=v=>int(v)%K;
    function term(t) {
      if(!arr(t))return type(t);
      if(!t.length)return 0n;
      if(t[0]===0){len(t,2);ok(term(t[1])===0n);return 0n;}
      ok(t[0]===1||t[0]===2);len(t,3);
      ok(term(t[1])===0n&&term(t[2])===0n);return 0n;
    }
    function wf(A){
      ok(arr(A));const [a,b,c]=A;
      if(a===0){len(A,1);return;}
      len(A,3);
      if(a===1){ok(term(b)===term(c));return;}
      if(a===2){ok(term(b)+1n===term(c));return;}
      if(a===3){wf(b);wf(c);return;}
      if(a===4){type(b);wf(c);return;}
      bad();
    }
    const inTerm=(t,x)=>arr(t)?t.slice(1).some(y=>inTerm(y,x)):t===x;
    function free(A,x){
      const [a,b,c]=A;
      return a===0?false:a===4?b!==x&&free(c,x):
        a===3?free(b,x)||free(c,x):inTerm(b,x)||inTerm(c,x);
    }
    function replace(t,x,u){
      if(!arr(t))return t===x?u:t;
      if(!t.length)return t;
      return [t[0],...t.slice(1).map(y=>replace(y,x,u))];
    }
    function subst(A,x,u){
      ok(type(x)===term(u));
      if(!free(A,x))return A;
      const [a,b,c]=A;
      if(a===4){ok(!inTerm(u,b));return all(b,subst(c,x,u));}
      if(a===3)return imp(subst(b,x,u),subst(c,x,u));
      return [a,replace(b,x,u),replace(c,x,u)];
    }
    function bounded(delta){
      // Delta has only three possible free number variables: 0, k and 2k.
      // Bounded forall uses tag 5 and is expanded to a genuine FOL formula.
      const used=new Set([0,k,twice(k)]);
      let next=3n*K;
      function firstPass(t){
        if(arr(t)){for(const x of t)firstPass(x);}
        else {const v=int(t);if(v>=next)next=K*(v/K+1n);}
      }
      firstPass(delta);
      function allowed(t){
        ok(term(t)===0n);
        (function walk(x){if(!arr(x))ok(used.has(x));else for(const y of x.slice(1))walk(y);})(t);
      }
      function rec(A){
        ok(arr(A));const [a,b,c,d]=A;
        if(a===0){len(A,1);return A;}
        if(a===1){len(A,3);allowed(b);allowed(c);return A;}
        if(a===3){len(A,3);return imp(rec(b),rec(c));}
        if(a===5){
          len(A,4);ok(type(b)===0n&&!used.has(b));allowed(c);used.add(b);
          const h=ord(next);next+=K;
          const rel=exists(h,eq(plus(b,succ(h)),c));
          const v=all(b,imp(rel,rec(d)));used.delete(b);return v;
        }
        bad();
      }
      return rec(delta);
    }
    function wellFounded(delta) {
      const x=0,y=k,w=twice(k),X=1;
      return all(X,imp(exists(y,mem(y,X)),exists(y,both(mem(y,X),
        all(x,imp(mem(x,X),no(exists(w,bounded(delta)))))))));
    }
    const x=0,y=k,A=1;
    const pa=[
      no(eq(succ(x),z)),imp(eq(succ(x),succ(y)),eq(x,y)),
      eq(plus(x,z),x),eq(plus(x,succ(y)),succ(plus(x,y))),
      eq(mul(x,z),z),eq(mul(x,succ(y)),plus(mul(x,y),x)),
      imp(mem(z,A),imp(all(x,imp(mem(x,A),mem(succ(x),A))),all(x,mem(x,A))))
    ];
    // Universal closures of each number/set axiom. A formula schema can
    // be instantiated by all-elimination after closing its free variables.
    function proof(lines) {
      ok(arr(lines)&&lines.length);
      const got=[];
      function old(i){ok(safe(i)&&i<got.length);return got[i];}
      for(const h of lines){
        ok(arr(h));const [tag,a,b,c,d]=h;
        let f;
        switch(tag) {
          case 0:len(h,3);f=imp(a,imp(b,a));break;
          case 1:len(h,4);f=imp(imp(a,imp(b,c)),imp(imp(a,b),imp(a,c)));break;
          case 2:len(h,2);f=imp(no(no(a)),a);break;
          case 3:len(h,4);wf(b);f=imp(all(a,b),subst(b,a,c));break;
          case 4:len(h,4);wf(b);ok(!free(b,a));f=imp(all(a,imp(b,c)),imp(b,all(a,c)));break;
          case 5:len(h,2);f=eq(a,a);break;
          case 6:len(h,5);wf(b);f=imp(eq(c,d),imp(subst(b,a,c),subst(b,a,d)));break;
          case 7:len(h,2);ok(safe(a)&&a<pa.length);f=pa[a];break;
          case 8:len(h,4);wf(c);ok(type(a)+1n===type(b)&&!free(c,b));
            f=exists(b,all(a,iff(mem(a,b),c)));break;
          case 9:len(h,3);f=all(a,old(b));break;
          case 10:{len(h,3);const G=old(a);ok(G[0]===3&&same(G[1],old(b)));f=G[2];break;}
          case 11:len(h,4);ok(a!==b&&type(a)===type(b)&&type(c)+1n===type(a));
            f=imp(all(c,iff(mem(c,a),mem(c,b))),eq(a,b));break;
          case 12:len(h,1);f=wellFounded(dt(k));break;
          default:bad();
        }
        wf(f);got.push(f);
      }
      return got.at(-1);
    }
    return {proof,wellFounded};
  }
  function checkProof(k,obj) {
    try{
      ok(int(k)>=2n);len(obj,2);
      const T=theory(k);const wf=T.wellFounded(obj[0]);
      return same(T.proof(obj[1]),wf);
    }catch(e){
      if(e.message==="proof invalid")return false;
      throw e;
    }
  }
  function certificate(k,s) {
    if(!/^[0-9,\[\]]+$/.test(s)||/(?:^|\D)0\d/.test(s))return null;
    s=s.replace(/\d{16,}/g,t=>BigInt(t)>9007199254740991n?'"#'+t+'"':t);
    let data;try{data=JSON.parse(s);}catch(e){if(e instanceof SyntaxError)return null;throw e;}
    if(JSON.stringify(data)!==s||!checkProof(k,data))return null;
    return data[0];
  }
  function satisfies(k,delta,a,b,w) {
    k=ord(int(k));const env=new Map([[0,BigInt(a)],[k,BigInt(b)],[twice(k),BigInt(w)]]);
    function value(t){
      if(!arr(t))return env.get(t);
      if(!t.length)return 0n;
      if(t[0]===0)return value(t[1])+1n;
      if(t[0]===1)return value(t[1])+value(t[2]);
      return value(t[1])*value(t[2]);
    }
    function test(A) {
      const [m,u,v,z]=A;
      if(m===0)return false;
      if(m===1)return value(u)===value(v);
      if(m===3)return !test(u)||test(v);
      if(m===5){
        const n=value(v);
        for(let i=0n;i<n;i++) {charge();env.set(u,i);if(!test(z)){env.delete(u);return false;}}
        env.delete(u);return true;
      }
      throw Error("unexpected bounded formula");
    }
    return test(delta);
  }
  // The inverse of Cantor pairing. Each finite tuple occurs.
  function pair(n){
    n=int(n);
    const m=8n*n+1n;
    let x=1n<<BigInt(Math.ceil(m.toString(2).length/2)),y=(x+m/x)>>1n;
    while(y<x){charge();x=y;y=(x+m/x)>>1n;}
    let t=(x-1n)/2n,b=n-t*(t+1n)/2n;
    return [t-b,b];
  }
  // Trailing zero coordinates are implicit; d may be any natural number.
  function tuple(n,d){
    n=int(n);d=int(d);
    const a=[];while(n&&d){charge();const [x,r]=pair(n);a.push(x);n=r;d--;}
    if(n)a.push(n);return a;
  }
  function less(a,b){
    for(let i=0;i<Math.max(a.length,b.length);i++){
      const x=a[i]||0n,y=b[i]||0n;if(x!==y)return x<y;
    }
    return false;
  }
  const start=()=>({mode:"root"}),active=s=>s!==null;
  function advance(k,d,s,j){
    if(s===null)throw Error("不能在已归还的叶之后分枝");
    // d=0 has no proof prefix. Only a first '[' opens the bounded proof choice.
    j=int(j);d=int(d);if(s.mode==="proof"||(s.mode==="root"&&d&&j===1n)){
      if(j<1n||j>alpha.length)return {mode:"tuple"};
      const code=(s.code||"")+alpha[Number(j)-1];
      if(code.length<d)return {mode:"proof",code};
      const delta=certificate(k,code);
      return delta?{mode:"verified",delta}:{mode:"tuple"};
    }
    if(s.mode==="verified"){
      const [v,w]=pair(j);
      if(s.v!==undefined&&!satisfies(k,s.delta,v,s.v,w))return null;
      return {...s,v};
    }
    const v=tuple(j,d);
    return s.v&&!less(v,s.v)?null:{mode:"tuple",v};
  }
  return {start,active,advance,checkProof,certificate,satisfies,pair,tuple,letters,dlit,theory};
}
const admission=finiteProofAdmission();
let fuel=400000;
function charge(cost=1){if((fuel-=cost)<0)throw new RangeError("资源：本次计算超出运算预算，未把该项判为叶或非法。");}
function budget(f){fuel=400000;return f();}

const cmpN=(x,y)=>x<y?-1:x>y?1:0;
const arr=Array.isArray, MAX=10000;
function check(ok,msg){if(!ok)throw Error(msg);}
function same(a,b){
  if(a===b)return true;
  if(!arr(a)||!arr(b)||a.length!==b.length)return false;
  for(let i=0;i<a.length;i++)if(!same(a[i],b[i]))return false;
  return true;
}
function listCmp(a,b,f){
  for(let j=0;j<Math.min(a.length,b.length);j++){const c=f(a[j],b[j]);if(c)return c;}
  return cmpN(a.length,b.length);
}
const wordCmp=(a,b)=>listCmp(a,b,cmpN);
const colsCmp=(a,b)=>listCmp(a,b,wordCmp);
function tower(j){return Array.from({length:j+1},(_,i)=>i);}
function stair(j){return [[],...Array.from({length:j},(_,i)=>tower(i+1))];}
function starter(v){
  let j=1;
  while(j<v.length&&same(v[j],tower(j)))j++;
  return j-1;
}
function addPow(a,b){
  const ex=b.map(k=>k+1);
  let i=0;
  while(i<a.length){
    let j=i+1;while(j<a.length&&a[j]!==0)j++;
    if(wordCmp(a.slice(i+1,j),ex)<0)break;
    i=j;
  }
  return [...a.slice(0,i),0,...ex];
}
function parentRows(v){
  let row=v,previous=null;
  const result=[];
  while(row.some(w=>w.length)){
    check(result.length<256,"父行超过计算保护");
    const p=row.map((x,i)=>{
      let j=previous?previous[i]:i-1;
      while(j>=0&&wordCmp(row[j],x)>=0)j=previous?previous[j]:j-1;
      check(j>=0||!x.length,"非零列没有严格较小的父");
      return j;
    });
    result.push(p);previous=p;
    row=row.map(w=>w.length?w.slice(w.lastIndexOf(0)+1).map(x=>x-1):[]);
  }
  return result;
}
function rebuild(p,n){
  let upper=Array.from({length:n},()=>[]);
  for(let r=p.length-1;r>=0;r--){
    const row=[];let used=0;
    for(let i=0;i<n;i++){
      const j=p[r][i],w=j<0?[]:addPow(row[j],upper[i]);
      used+=w.length;
      check(used<=MAX*10,"回填字长超过计算保护");
      row.push(w);
    }
    upper=row;
  }
  return upper;
}
function cut(v){
  const end=v.length-1,p=parentRows(v);
  let h=p.length-1;
  while(h>=0&&p[h][end]<0)h--;
  return {v,end,p,h,b:h<0?end:p[h][end]};
}
function copy({v,end,p,h,b},n){
  if(h<0||!n)return v.slice(0,Math.max(0,end));
  const w=end-b,len=end+n*w;
  check(len<=MAX,"复制结果超过列数保护");
  const q=p.map((a,r)=>{
    const z=a.slice(0,end),last=r<h?a[end]:a[b];
    for(let k=0;k<n;k++){
      z.push(last>=b?last+k*w:last);
      for(let j=b+1;j<end;j++)z.push(a[j]>=b?a[j]+(k+1)*w:a[j]);
    }
    return z;
  });
  return rebuild(q,len);
}
function isGenerated(v){
 if(!v.length)return true;
 if(v[0].length)return false;
  if(v.every((w,i)=>w.length===i&&w.every(t=>t===0)))return true;
  if(colsCmp(v,hco.cutoff)<0){
    let z=v.map(w=>w.every(c=>c===0)?w.length:w);
    if(z.every(c=>c===0))z=z.length;
    try{if(same(hco.enc(hco.dec(z)),z))return true;}
    catch(e){if(resource(e))throw e;}
  }
  const d=starter(v);
  let j=d+1;
 if(j===v.length)return true;
 // At every nonterminal point the current seed is a prefix v[0..j)
 // followed by a single, strictly larger column u. Prefix parents and
 // row values are left-local, so the target's table supplies them verbatim.
 const P=parentRows(v),levels=[v];
 const upper=w=>w.length?w.slice(w.lastIndexOf(0)+1).map(t=>t-1):[];
 for(let r=1;r<P.length;r++)levels.push(levels[r-1].map(upper));
 const addr=(r,c)=>r<P.length?P[r][c]:-1;
 const at=(r,c)=>r<levels.length?levels[r][c]:[];
 let u=tower(j),ops=0;
 search: for(;;){
   charge();const c=wordCmp(u,v[j]);
   if(!c)return j+1===v.length;
   if(c<0)return false;
   const p=[];let z=u,b=j-1;
   while(z.length){
     const r=p.length;check(r<256,"资源：判定父行超过保护");
     while(b>=0&&wordCmp(at(r,b),z)>=0){if(!(++ops%64))charge();b=r?addr(r-1,b):b-1;}
     if(b<0)return false;p.push(b);z=upper(z);
   }
   if(!p.length)return false;
   const h=p.length-1,w=j-b,rows=Math.max(h,P.length);
   for(let i=j;i<v.length;i++){
     if(!(++ops%32))charge();
     const d=(i-j)%w,k=(i-j-d)/w;
     let x=[];
     for(let r=rows-1;r>=0;r--){
       let a=d?addr(r,b+d):r<h?p[r]:addr(r,b);
       if(a>=b)a+=(k+(d?1:0))*w;
       x=a<0?[]:addPow(at(r,a),x);
       check(x.length<=MAX*10,"资源：判定时列词过长");
     }
     const t=wordCmp(x,v[i]);
     if(t<0)return false;
     if(t>0){u=x;j=i;continue search;}
   }
   return true;
 }
}


// Grammar of the actual external tables. 0,1,omega opens an omega-headed
// summand; the middle 1 is a compulsory structural column, not another
// parent candidate. The older parent-row kernel acts on the projection.
// Terms and comparisons use these two inverse maps, never a text rewrite.
const omegaCell=t=>arr(t)&&t.length===2&&t[0]===0&&t[1]===1;
function projectHead(t){
 if(!arr(t))return t;
 const a=[];
 for(let i=0;i<t.length;i++){
   if(t[i]===0&&omegaCell(t[i+1]))throw Error('以 ω 起步的加数须写 0,1,ω；缺少结构列 1');
   if(i&&t[i-1]===0&&t[i]===1&&omegaCell(t[i+1]))continue;
   a.push(t[i]);
 }
 return a;
}
const nativeRows=new WeakMap();
function nativeTable(a){
 if(!arr(a))return a;
 if(nativeRows.has(a))return nativeRows.get(a);
 const slots=[],protectedAt=[],indices=[];
 for(let i=0;i<a.length;i++){
   if(i&&a[i-1]===0&&omegaCell(a[i])){protectedAt.push(slots.length);slots.push(1);}
   indices.push(slots.length);slots.push(a[i]);
 }
 // Retain the complete native AST as well as its physical-to-kernel
 // alignment. Scalar names were already decoded when reading their row.
 const table={columns:slots.map(t=>arr(t)?nativeTable(t).columns:t),slots,protectedAt,indices};
 nativeRows.set(a,table);return table;
}
const native=a=>arr(a)?nativeTable(a).columns:a;
const expandedSlots=a=>nativeTable(a).slots;

function makeBridge(makeHigh){
 const fail=s=>{throw Error(s)},guard=(x,msg)=>{if(!x)fail(msg)},res=(x,msg)=>{if(!x)throw new RangeError("资源："+msg)};
 const low=tail=>({terms:[],tail}),zero=()=>low([]),nat=n=>{res(Number.isSafeInteger(n)&&n>=0&&n<=MAX,"自然数显式长度");return low(Array.from({length:n},()=>[]))},pack=B=>({terms:[B],tail:[]});
 const W=low([[],[0]]),E=low(stair(1)),B0=[zero(),W,E],S=pack(B0),Q=pack([...B0,S]),limit={top:true};
 const small=x=>!x.top&&!x.terms.length&&x.tail.every(c=>!c.length)?x.tail.length:-1;
 const kind=x=>x.top?"limit":!x.terms.length&&!x.tail.length?"zero":x.tail.length&&!x.tail.at(-1).length?"successor":"limit";
 const bodyCmp=(a,b)=>a===b?0:listCmp(a,b,cmp);
 function cmp(x,y){if(x===y)return 0;if(x.top||y.top)return cmpN(!!x.top,!!y.top);return listCmp(x.terms,y.terms,bodyCmp)||colsCmp(x.tail,y.tail);}
 const lowVal=w=>low(w.map(c=>Array(c).fill(0)));
 function word(x){return x.terms.flat().concat(x.tail.map(lowVal));}
 function sum(x,y){
  guard(!x.top&&!y.top,"顶元不作加法");
  if(y.terms.length){
   let i=x.terms.length;while(i&&bodyCmp(x.terms[i-1],y.terms[0])<0)i--;
   return {terms:x.terms.slice(0,i).concat(y.terms),tail:y.tail};
  }
  if(!y.tail.length)return x;
  let j=1;while(j<y.tail.length&&y.tail[j].length)j++;const r=y.tail.slice(0,j);
  let i=x.tail.length;while(i){let t=i-1;while(t&&x.tail[t].length)t--;if(colsCmp(x.tail.slice(t,i),r)>=0)break;i=t;}
  return {terms:x.terms,tail:x.tail.slice(0,i).concat(y.tail)};
 }
 function cutRow(B){
  const y=B.at(-1);let r=B.length-2;while(r>=0&&cmp(B[r],y)>=0)r--;
  guard(r>=0,"开放块末列没有较小父");return {r,x:B[r],y,V:B.slice(r+1,-1)};
 }
 function firstOver(y,x){
  guard(cmp(x,y)<0&&kind(y)==="limit","非极限列或目标越出");let i=0,t=step(y,0),hit=false;
  while(cmp(t,x)<=0){charge();hit=cmp(t,x)===0;t=step(y,++i);}
  return {i,t,hit};
 }
 function directCalc(B,n){
  if(n>0){const d=dependencyRules(B,n);if(d)return d;}
  const {r,x,y,V}=cutRow(B),a=B.slice(0,-1);
  const note={rule:"剪末列",root:r,good:B.slice(0,r),badRoot:x,end:y,copyWord:V,copies:n};
  if(n===0)return {to:pack(a),note};
  res(a.length+n*(V.length+1)<=MAX,"单次复制列数");
  if(kind(y)==="successor"){
   const z=step(y,0);
   if(small(z)===0){
    guard(!r,"复制整块的父列必须为首零");
    return {to:{terms:Array(n+1).fill(a),tail:[]},note:{...note,rule:"末 1 回到当前块的 0：整块重复",blocks:n+1}};
   }
   for(let i=0;i<n;i++)a.push(z,...V);
   return {to:pack(a),note:{...note,rule:"后继列降一，原样复制坏部"}};
  }
  const {i,t,hit}=firstOver(y,x);
  a.push(t,...V);for(let j=1;j<n;j++)a.push(step(y,i+j),...V);
  return {to:pack(a),note:{...note,rule:hit?"父在末列基本列中命中，沿后段逐次复制":"取首次严格越过父的项，沿后段逐次复制",hit,first:i}};
 }
 const direct=(B,n)=>directCalc(B,n).to;
 const cache=new WeakMap();
 function calc(x,n){
  charge();res(Number.isSafeInteger(n)&&n>=0,"下标需为自然数");
  if(x.top)return {to:n===0?zero():n===1?nat(1):n===2?W:n===3?E:stage(n-2),note:{rule:"顶层共尾带",n}};
  if(x.tail.length){
   if(!x.tail.at(-1).length)return {to:{terms:x.terms,tail:x.tail.slice(0,-1)},note:{rule:"末 0 无更小父，删去一列",root:null,end:zero(),copies:0}};
   const g=cut(x.tail),offset=x.terms.reduce((q,b)=>q+b.length,0);
   return {to:{terms:x.terms,tail:copy(g,n)},note:{rule:"低阶父行剪切、复制、回填",row:g.h,root:offset+g.b,copies:n}};
  }
  if(!x.terms.length)return {to:x,note:{rule:"零"}};
  const B=x.terms.at(-1);let a;
  if(B.length===3){res(n*n<=300000,"展开 SHO 的阶梯长度");a={to:n?low(stair(n)):W,note:{rule:"完整低阶梯",copies:n}};}
  else {guard(high,"高模块未加载");a=high.calc?high.calc(B,n):{to:high.child(B,n),note:{rule:"首次未命中反馈或原样复制"}};}
  if(x.terms.length===1)return a;
  const good=x.terms.slice(0,-1),note={...a.note,goodBlocks:good.length};
  if(typeof note.root==='number')note.root+=good.reduce((q,b)=>q+b.length,0);
  return {to:{terms:good.concat(a.to.terms),tail:a.to.tail},note};
 }
 function step(x,n){
  let c=cache.get(x);if(!c){c=new Map();cache.set(x,c);}if(c.has(n))return c.get(n);
  const y=calc(x,n).to;guard(kind(x)==="zero"||cmp(y,x)<0,"基本列未严格下降");if(c.size<64)c.set(n,y);return y;
 }
 function stage(k){if(k===2)return S;res(k<=Math.sqrt(2600000),"本次要展开的所有嵌套级数超过显示预算");guard(high,"高模块未加载");return high.stage(k);}
 function checkDirect(B){
  let a=Q.terms[0];const n=B.length;
  while(true){
   charge();
   let j=0;while(j<a.length&&j<n&&!cmp(a[j],B[j]))j++;
   if(j===n)return true;if(j===a.length||cmp(a[j],B[j])<0||j<3)return false;
   if(j+1<a.length){a=a.slice(0,j+1);continue;}
   const {r}=cutRow(a);if(small(a.at(-1))===1)return false;
   const skipped=dependencyRules.jump(a,B);if(skipped){a=skipped;continue;}
   let lo=1,maxI=Math.ceil((n-j)/(j-r)),hi=1;
   const get=i=>direct(a,i).terms[0];
   while(hi<maxI&&bodyCmp(get(hi),B)<0){lo=hi+1;hi=Math.min(hi*2,maxI);}if(bodyCmp(get(hi),B)<0)return false;
   while(lo<hi){const m=(lo+hi)>>1;if(bodyCmp(get(m),B)<0)lo=m+1;else hi=m;}
   a=get(lo);
  }
 }
 function decide(B){
  if(B.length<3||small(B[0])!==0||cmp(B[1],W)||cmp(B[2],E)||B.slice(1).some(x=>x.top||!small(x)))return false;
  return B.length===3||!!high&&high.decide(B);
 }
 const rawCache=new WeakMap();
 const lowcol=w=>w.every(t=>t===0)?w.length:w;
 function raw(x){
  if(rawCache.has(x))return rawCache.get(x);
  if(x.top)return "limit";
  const z=small(x);if(z>=0)return z;
  const a=x.terms.flatMap(B=>B.map(raw));res(a.length+x.tail.length<=100000,"显示列数");a.push(...x.tail.map(lowcol));
  // Literal ordinal sequence: each principal block and low summand
  // starts with its own genuine zero. No header, offset, or hidden root.
  guard(a.length&&a[0]===0,"非空标准序列必须以 0 开始");
  rawCache.set(x,a);return a;
 }
 function encode(a){
  let visits=0;const m=new WeakMap();
  function loop(t){
   if(!arr(t))return String(t);if(m.has(t))return m.get(t);
   let s="(";for(let i=0;i<t.length;i++){s+=(i?",":"")+loop(t[i]);res(s.length<=400000&&++visits<400000,"显式显示超出预算");}
   s+=")";m.set(t,s);return s;
  }
  return loop(a);
 }
 const text=x=>encode(native(raw(x)));
 function decodeK(v){
  if(!v.length)return [];
  guard(v[0]===0,"低段第一列应为 0");
  const w=v.map(c=>{
   if(Number.isSafeInteger(c)&&c>=0){res(c<=MAX,"低段列太长");return Array(c).fill(0);}
   guard(arr(c)&&c.length>=2&&c.every((x,j)=>Number.isSafeInteger(x)&&x>=0&&(j?x<=c[j-1]+1:x===0)),"低阶列必须是以 0 开始、每步至多加 1 的自然数序列；不会自动增删前导列。");
   return c;
  });
  guard(isGenerated(w),"不在真实低阶梯的生成域内");return w;
 }
 function decode(a,memo=new WeakMap()){
  charge();
  if(a==="limit")return limit;
  if(typeof a==="number")return nat(a);
  guard(arr(a),"应为序数序列");res(a.length<=MAX,"显式列数过多");
  if(memo.has(a))return memo.get(a);
  if(!a.length)return nat(0);
  if(a.every(c=>c===0))return nat(a.length);
  const v=a.map(c=>arr(c)&&c.every(t=>t===0)?c.length:c);
  const start=(v,i)=>same(v[i+1],[0,1])&&same(v[i+2],[0,[0,1]]);
  guard(v[0]===0,"非空标准序列必须以 0 开始；()=0、(0)=1");
  // The zero after a principal block begins the next summand.
  // Low PrSS columns are below epsilon_0, so 0,W,E never starts
  // an ambiguous low suffix.
  const terms=[];let i=0;
  while(i<v.length&&v[i]===0&&start(v,i)){
   let j=i+3;while(j<v.length&&v[j]!==0)j++;
   const B=[];
   for(let h=i;h<j;h++)B.push(decode(v[h],memo));
   guard(decide(B),"主块不在指定的生成域内");
   guard(!terms.length||bodyCmp(terms.at(-1),B)>=0,"高主块须按非增次序");
   terms.push(B);i=j;
  }
  const tail=decodeK(v.slice(i)),x={terms,tail};
  memo.set(a,x);return x;
 }
 function parse(s){
  const src=s.trim().replace(/(?<=\d)\s*\.\s*(?=\d)/g,",");let i=0;
  const ws=()=>{while(/\s/.test(src.charAt(i)))i++;};
  function read(){
   ws();let a;
   if(src[i]==="("){
    a=[];i++;ws();if(src[i]!==")")for(;;){a.push(read());ws();if(src[i]!==",")break;i++;}
    guard(src[i++]===")","缺少右括号");if(a.every(t=>t===0))a=a.length;else a=projectHead(a);
   }else{
    const r=/^(limit|Zω|Zw|Z[0-9]+|SHO|ε₀|ε0|e0|ω|w|q|0|[1-9][0-9]*)/i.exec(src.slice(i));
    guard(r,"预期序数列");i+=r[0].length;const t=r[0].toLowerCase();
    if(/^\d/.test(t))a=Number(t);
    else if(t==="limit"||t==="zω"||t==="zw")a="limit";
    else a=raw(t==="w"||t==="ω"?W:t==="q"?Q:t==="sho"?S:t[0]==="z"?stage(Number(t.slice(1))):E);
   }
   ws();
   while(src[i]==="["){
    const r=/^\[([0-9]+)\]/.exec(src.slice(i));guard(r,"下标格式错误");
    i+=r[0].length;a=raw(step(decode(a),Number(r[1])));ws();
   }
   return a;
  }
  const a=read();ws();guard(i===src.length,"有多余的尾部字符");return decode(a);
 }
 const api={low,zero,nat,S,Q,W,E,word,pack,step,calc,cmp,sum,admission,charge,fail,bodyCmp,cutRow,firstOver,direct,directCalc,kind,small,parse,raw,text,decode,decide,checkDirect,stage,limit,encode,budget};
 const high=makeHigh?makeHigh(api):null;
 return {...api,high};
}



'use strict';
// Higher single principal blocks, strictly after S. Public comparison is always
// the visible ordinal-column lexicographic comparison, never the proof state.
// The host supplies immutable, independently validated column objects.
function makeHigh(api) {
  const {zero,nat,S,Q,word,pack,step,cmp,admission,fail}=api;
  const charge=api.charge||(()=>{});
  const one=nat(1),nil=zero();
  const eq=(a,b)=>a===b||cmp(a,b)===0;
  const last=a=>a[a.length-1];
  function grow(n){if(!Number.isSafeInteger(n)||n<0||n>0xffffffff)
    throw new RangeError("资源：序列长度超过宿主数组容量，未判为非法。");charge(n);}
  function index(n){if(!Number.isSafeInteger(n)||n<0)
    throw new RangeError("资源：本接口需要安全非负整数下标，未判为非法。");}
  const z=[null,null,S,Q], ladder=new Map(), pairs=new Map(), origins=new Map(), ribbons=new Map();
  function stage(k){
    index(k);
    if(k<2)return fail("高段级别从 2 开始");
    if(z.length<=k)grow(k+1);
    while(z.length<=k){
      const F=last(z);
      const U=pack(word(F).concat([F]));
      z.push(U);
    }
    return z[k];
  }
  function floor(k){if(k<3)return fail("本层从 3 开始");return stage(k-1);}
  // lam(k,d)=F[f+d], where F[f] is the final letter of N(F). For k>3 use the previous full staircase directly;
  // this avoids circular calls back into decide or child.
  function lam(k,d){
    if(!ladder.has(k))ladder.set(k,[]);
    const a=ladder.get(k);
    if(a[d]!==undefined)return a[d];
    const F=floor(k);
    if(!d)return a[d]=last(word(F));
    if(k===3)return a[d]=step(S,d+1);
    return a[d]=ribbon(k-1,d);
  }
  function ribbon(k,d){
    index(k);index(d);
    const F=floor(k);if(!d)return F;
    const key=k+":"+d;if(ribbons.has(key))return ribbons.get(key);
    const B=word(F).slice();grow(B.length+d);
    for(let i=1;i<=d;i++)B.push(lam(k,i));
    const A=pack(B);ribbons.set(key,A);return A;
  }
  function firstAbove(y,x){
    // y must be a limit and x<y. No fixed search ceiling.
    if(api.firstOver){const r=api.firstOver(y,x);return {i:r.i,z:r.t};}
    for(let i=0;;i++){
      charge(1);index(i);const z=step(y,i);
      if(cmp(z,x)>0)return {i,z};
    }
  }
  // t[0] hits the current last letter x. Each new child of t
  // appends two actual columns. Keep its penultimate prefix as well.
  function source(k,d){
    index(k);index(d);
    const key=k+":"+d;if(origins.has(key))return origins.get(key);
    const t=k===3?step(step(lam(3,d+1),1),1):gate(k-1,d);
    origins.set(key,t);return t;
  }
  function pair(k,d,i){
    index(k);index(d);index(i);if(k<3)return fail("本层从 3 开始");
    const key=k+":"+d;
    if(!pairs.has(key))pairs.set(key,[]);
    const row=pairs.get(key);
    while(row.length<=i){
      const j=row.length;charge();
      let a,b;
      if(k===3){
        b=step(source(k,d),j+1);a=step(b,0);
        charge(Math.ceil(b.tail.reduce((n,c)=>n+c.length,0)/16));
      }else{
        // The lower cap's [j+1] is its [j] followed by a single
        // real pair. This identity holds even at the low phi seam.
        const u=pair(k-1,d,j),prev=j?row[j-1].b:ribbon(k-1,d);
        const B=word(prev);grow(B.length+2);
        a=pack(B.concat([u.a]));b=pack(B.concat([u.a,u.b]));
      }
      row.push({a,b});
    }
    return row[i];
  }
  function shoulder(k,d){return pack(word(ribbon(k,d)).concat([pair(k,d,0).a]));}
  function gate(k,d){return pack(word(ribbon(k,d)).concat([pair(k,d,0).b]));}
  function succ(y){
    if(api.isSucc)return api.isSucc(y);
    if(Array.isArray(y.tail))return !!y.tail.length&&last(y.tail).length===0;
    return eq(step(y,0),step(y,1));
  }
  // Element at the left edge of the i-th (zero-based) regrowth block.
  function cut(B){
    const p=B.length-1,y=B[p];
    let b=p-1;
    while(b>=0&&cmp(B[b],y)>=0)b--;
    if(b<0)return fail("非零末列无较小父");
    const V=B.slice(b+1,p),x=B[b];
    if(succ(y)){
      const prev=step(y,0);
      return {p,b,V,z:()=>prev};
    }
    const u=firstAbove(y,x);
    return {p,b,V,z:i=>{index(i+u.i);return i?step(y,u.i+i):u.z;}};
  }
  // Exact recognition in the unmodified pure order from R_(d+1).
  // Children are increasing finite prefixes of one stream. If the stream
  // first differs above the target, truncate at that very column and restart;
  // if below, no longer sibling reaches the target. A restart descends.
  function oldReach(B,A){
    search: for(;;){
      charge(1);
      let j=0;
      while(j<A.length&&j<B.length&&eq(A[j],B[j]))j++;
      if(j===B.length)return true;
      if(j===A.length||cmp(A[j],B[j])<0)return false;
      if(j+1<A.length)A=A.slice(0,j+1);
      if(eq(A[j],one))return false;
      const c=cut(A);
      for(let t=0;;t++){
        charge(1);
        const block=[c.z(t)].concat(c.V);
        for(const v of block){
          const d=cmp(v,B[j]);
          if(d<0)return false;
          if(d>0){A=B.slice(0,j).concat([v]);continue search;}
          if(++j===B.length)return true;
        }
      }
    }
  }
  // Only bodies obtained internally from the exact child rule of a checked
  // source may skip a repeated reachability search. The word comparison,
  // gate, shoulder, and branch tests are still performed; a fresh process
  // necessarily starts without these runtime identities.
  const produced=new WeakSet();
  function remember(x){
    if(x&&x.terms&&x.terms.length===1&&!x.tail.length)produced.add(x.terms[0]);
    return x;
  }
  function classify(B){
    if(!Array.isArray(B)||!B.length)return null;
    const q=word(S);if(B.length<q.length)return null;
    for(let j=0;j<q.length;j++)if(!eq(B[j],q[j]))return null;
    let i=q.length,k=3,F=S;
    for(;i<B.length;i++,k++){
      const c=cmp(B[i],F);
      if(c>0)return null;
      if(c<0)break;
      F=stage(k);
    }
    if(i===B.length)return {kind:"top",k:k-1};
    let d=0;
    for(;i<B.length;i++){
      const c=cmp(B[i],lam(k,d+1));
      if(c>0)return null;
      if(c<0)break;
      d++;
    }
    if(i===B.length)return {kind:"ordinary",k,d};
    for(let t=i;t<B.length;t++)
      if(cmp(B[t],nil)<=0||cmp(B[t],F)>=0)return null;
    const ordinary=(t,top)=>{
      if(!produced.has(B)&&!oldReach(B,B.slice(0,t).concat([top])))return null;
      return {kind:eq(last(B),one)?"unit":"ordinary",k,d};
    };
    // Width zero at grade three uses the low direct branch. The first cap
    // there is the general fixed-point lift, not a proof-admission fork.
    if(k===3&&!d){
      if(!produced.has(B)&&!api.checkDirect(B))return null;
      return {kind:eq(last(B),one)?"unit":"ordinary",k,d};
    }
    const b0=pair(k,d,0).b,c=cmp(B[i],b0);
    if(!c&&B.length===i+1)return {kind:"root",k,d,start:0,depth:0,state:admission.start()};
    if(c>=0)return ordinary(i,lam(k,d+1));
    // At a live cap P,b_r, the children are P,(a_r,b_r),... .
    // Between a completed pair ending at b_j and the next half-pair
    // a_(j+1), follow ordinary [1] down to the repeated b_j. Only
    // this existing endpoint can start an admitted subfamily.
    let start=0,j=0,depth=0,state=admission.start();
    for(;;){
      charge();
      const {a,b}=pair(k,d,start+j);
      const h=cmp(B[i],a);
      if(h>0)return null;
      if(h<0){
        if(j>0){
          const u=cmp(B[i],B[i-1]);
          if(u<0||!u&&i+1===B.length){
            const next=admission.advance(k,d,state,j-1);
            if(admission.active(next)){
              state=next;start+=j-1;j=0;depth++;
              if(!u)return {kind:"cap",k,d,start,depth,state};
              continue;
            }
            // The first rejected attempt is an ordinary reached word:
            // the real [1] descent from the next half-pair ends exactly
            // at this repeated last column. Do not revive its descendants.
            if(!u)return {kind:"ordinary",k,d};
            return ordinary(i,B[i-1]);
          }
        }
        return ordinary(i,a);
      }
      if(++i===B.length)return {kind:"ordinary",k,d};
      const v=cmp(B[i],b);
      if(v>0)return null;
      if(v<0)return ordinary(i,b);
      if(++i===B.length)return {kind:"ordinary",k,d};
      j++;
    }
  }
  function decide(B){return classify(B)!==null;}
  function calc(B,n){
    index(n);
    const info=classify(B);
    if(!info)return fail("不是当前高段生成的单主块");
    const {kind,k,d}=info;
    if(kind==="top"){
      if(k===2)return api.calc(S,n);
      return {to:remember(ribbon(k,n)),note:{rule:"真实父命中；从下一项起保留完整阶梯",k,copies:n,
          root:B.length-2,good:B.slice(0,-2),badRoot:B[B.length-2],end:last(B),copyWord:[]}};
    }
    if(kind!=="root"&&kind!=="cap"){
      const a=api.directCalc(B,n);
      return {to:remember(a.to),note:{...a.note,k,d}};
    }
    const U=B.slice(0,-1),start=info.start;
    grow(U.length+2*n);
    for(let j=0;j<n;j++){
      const {a,b}=pair(k,d,start+j);U.push(a,b);
    }
    const root=B.length-(kind==="root"?2:3);
    return {to:remember(pack(U)),note:{
      rule:"双列归生：同一母列的真实各项及其删末前缀",k,d,root,
      good:B.slice(0,root),badRoot:B[root],end:last(B),copyWord:B.slice(root+1,-1),
      sourceColumn:source(k,d),first:start+1,width:2,copies:n,depth:info.depth,
      dependency:"paired"}};
  }
  function child(B,n){return calc(B,n).to;}
  return {stage,decide,child,calc,gate,shoulder,ribbon,pair,source,inspect:classify};
}

'use strict';
// Pure HCO and nested ordinal renderer. raw(X) must return an array, a natural number, or "limit".
function makeOrdinalGloss(env={}){
const {raw,low,read=()=>{throw Error('当前解析器不支持该缩写');},colsCmp=defaultCompare,shortRung=new WeakMap(),exactStage=()=>0,same=defaultSame,stair=defaultStair,tower=defaultTower}=env;
function defaultTower(n){return Array.from({length:n+1},(_,i)=>i);}
function defaultStair(n){return [[],...Array.from({length:n},(_,i)=>tower(i+1))];}
function defaultSame(a,b){return JSON.stringify(a)===JSON.stringify(b);}
function defaultCompare(a,b){
 if(!Array.isArray(a))return Math.sign(a-b);
 for(let j=0;j<Math.min(a.length,b.length);j++){let v=defaultCompare(a[j],b[j]);if(v)return v;}
 return Math.sign(a.length-b.length);
}
const zero=[];
function cp(a,b){return a.k===b.k?cmp(a.x,b.x):a.k<b.k?cmp(a.x,[b]):cmp([a],b.x);}
function cmp(a,b){for(let i=0;i<Math.min(a.length,b.length);i++){let c=cp(a[i],b[i]);if(c)return c;}return Math.sign(a.length-b.length);}
function phi(k,x){return x.length===1&&x[0].k>k?x[0]:{k,x};}
function sum(a,p){let j=a.length;while(j&&cp(a[j-1],p)<0)--j;return [...a.slice(0,j),p];}
const one=phi(0,zero),unit=[one],MAX=10000;
function insist(p,s="不是 HCO 之前的规范序数"){if(!p)throw Error(s)}
function bounded(x){insist(x.length<=MAX,"资源：序数简写输出超过预算");return x;}
const plus=(a,b)=>b.reduce(sum,a);
const principal=(d,x)=>[phi(d,x)];
function headBase(x,d){
  for(let a=x;a.length;a=a[0].x)if(a[0].k>d)return a[0];
  return null;
}
function pairs(x){
  const out=[];
  function push(d,v=0){out.push([d,v]);bounded(out)}
  function emit(a,h){for(let p of a)add(p,h)}
  function add(p,h){
    const {k:d,x:a}=p,B=headBase(a,d);
    let rest=B&&!cp(a[0],B)?a.slice(1):a;
    if(B)add(B,h);else push(h);
    if(!d){emit(rest,h+1);return;}
    function block(t){push(h+1,1);for(let l=1;l<d;l++)push(h+2,1);emit(t,h+2)}
    if(!B&&(!a.length||!cp(a[0],one)))block([]);
    for(let u of rest)block(u.k?[u]:u.x);
  }
  emit(x,0);
  return out;
}
function fromPairs(P){
  function read(i,j,h){
    let x=[];
    while(i<j){
      const [a,b]=P[i++];insist(a===h&&!b);
      let p=one;
      while(i<j&&P[i][0]===h+1&&P[i][1]){
        i++;let d=1;
        while(i<j&&P[i][0]===h+2&&P[i][1]){d++;i++;}
        let t=i;while(i<j&&P[i][0]>=h+2)i++;
        const e=read(t,i,h+2);
        if(p===one)p=phi(d,e.length?principal(0,e):zero);
        else {insist(p.k>=d);let a=p.k>d?[p]:p.x;p=phi(d,sum(a,phi(0,e)));}
      }
      let t=i;while(i<j&&P[i][0]>h)i++;
      if(t<i){
        const v=read(t,i,h+1);
        p=phi(0,p===one?v:plus([p],v));
      }
      insist(!x.length||cp(last(x),p)>=0);x.push(p);
    }
    return x;
  }
  const v=read(0,P.length,0);
  insist(equal(pairs(v),P),"序数低项不规范");
  return v;
}
const last=a=>a.at(-1),equal=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
const Wcol=[0,1], Ecol=[0,Wcol],Scol=[0,Wcol,Ecol];
const J=[0,1,0,1],U=[0,Wcol,J,[...J,0]];
const pairCmp=([a,b],[c,d])=>a-c||b-d;
function shell(cols){
  if(cols.every(v=>v===0))return cols.length;
  return cols;
}
function word(u,v){
  if(!u)return v;
  // Account for the materialized digits of nested ordinal columns,
  // not just the number of pairs in the outer sequence.
  charge(Math.ceil((u*2+v)/16));
  insist(u*2+v<=MAX,"序数字长超过当前计算保护");
  return Array.from({length:u*2+v},(_,i)=>i<2*u?i%2:0);
}
function val(z){
  if(Number.isInteger(z)){insist(z>=0&&z<=MAX);return [0,z]}
  insist(Array.isArray(z));let i=0;
  while(i+1<z.length&&z[i]===0&&z[i+1]===1)i+=2;
  insist(z.slice(i).every(k=>k===0));return [i/2,z.length-i];
}
function enc(x){
  let stack=[],res=[];
  for(let [a,b]of pairs(x)){
    insist(a<=stack.length);
    stack.length=a;
    let z;
    if(a===0)z=[0,0];
    else {let [r,t]=last(stack);z=b?[r+1,0]:[r,t+1];}
    stack.push(z);res.push(word(...z));
  }
  return shell(res);
}
function dec(t){
  if(Number.isInteger(t)){insist(0<=t&&t<=MAX);return Array(t).fill(one)}
  insist(Array.isArray(t)&&t.length<=MAX);
  let stack=[],out=[];
  for(let i=0;i<t.length;i++){
    const y=t[i];
    let z=val(y),[a,b]=z;
    while(stack.length&&pairCmp(last(stack),z)>=0)stack.pop();
    let h=stack.length;
    if(!h)insist(!a&&!b);else {let [u,v]=last(stack);insist(b?a===u&&b===v+1:a===u+1)}
    out.push([h,+!!(a&&!b)]);stack.push(z);
  }
  return fromPairs(out);
}

const cutoff=[[],Wcol,J,[...J,0]];
const milestones=['','','BO','TSSO','QSSO','QiSSO'];
function staircaseName(t){
 if(!Array.isArray(t)||t.length<3||t.length>6||t[0]!==0)return '';
 for(let i=1;i<t.length;i++)if(!same(t[i],tower(i)))return '';
 return milestones[t.length-1];
}
function milestone(s){
 const n=milestones.findIndex(v=>v&&v.toLowerCase()===s.toLowerCase());
 return n<0?null:low?raw(low(stair(n))):[0,...stair(n).slice(1)];
}
const sup='⁰¹²³⁴⁵⁶⁷⁸⁹',sub='₀₁₂₃₄₅₆₇₈₉';
const digits=(n,map)=>String(n).replace(/\d/g,c=>map[+c]);
const finite=a=>!a.length||!a[0].k&&!a[0].x.length;
function fmt(a){
 if(!a.length)return '0';
 const terms=[];
 for(let i=0,j;i<a.length;i=j){
   const p=a[i];j=i+1;while(j<a.length&&!cp(p,a[j]))j++;
   const c=j-i;
   if(!p.k&&!p.x.length){terms.push(String(c));continue;}
   let s=atom(p);
   terms.push(c===1?s:s+'·'+c);
 }
 return terms.join('+');
}
function atom(p){
 const {k,x}=p;
 if(k){
    if(k<4){
      const base=['','ε','ζ','η'][k];
      return base+(finite(x)?digits(x.length,sub):'('+fmt(x)+')');
    }
    return 'φ'+digits(k,sub)+'('+fmt(x)+')';
 }
 if(!x.length)return '1';
 if(finite(x))return x.length===1?'ω':'ω'+digits(x.length,sup);
 if(x[0].k){
    let j=1;while(j<x.length&&!cp(x[0],x[j]))j++;
    return atom(x[0])+(j>1?digits(j,sup):'')+(j<x.length?'·'+atom(phi(0,x.slice(j))):'');
 }
 const y=fmt(x);
 return 'ω^'+(x.length===1&&(!x[0].x.length||finite(x[0].x))?y:'('+y+')');
}
function finiteToken(s){
 const n=Number(s);insist(Number.isSafeInteger(n)&&n>=0&&n<=MAX,'资源：简写中的有限重复过大');return n;
}
function expr(source){
 const s=source.replace(/\s+/g,'').replace(/[₀-₉]/g,c=>String(sub.indexOf(c)));
 let i=0,depth=0;
 function grab(re){let m=re.exec(s.slice(i));if(m)i+=m[0].length;return m&&m[0];}
 function nat(){const t=grab(/^(?:0|[1-9]\d*)/);insist(t!==null,'需要自然数');return finiteToken(t);}
 function group(){
   insist(s[i++]==='(');const a=add();insist(s[i++]===')');return a;
 }
 function factor(){
   insist(++depth<1400,'资源：序数简写层数过深');
   const token=s[i++];let p;
   if(token==='ω'||token==='w'){
     if(s[i]==='^'){i++;const y=s[i]==='('?group():part();p=phi(0,y);}
     else p=phi(0,unit);
   }else if('εζη'.includes(token)){
     const d=' εζη'.indexOf(token);
     p=phi(d,s[i]==='('?group():Array(nat()).fill(one));
   }else if(token==='φ'||token==='ϕ'){
     const k=nat();p=phi(k,group());
   }else throw Error('无法读取序数简写');
   const pow=grab(/^[⁰¹²³⁴⁵⁶⁷⁸⁹]+/);
   if(pow){
      const m=finiteToken(Array.from(pow,z=>sup.indexOf(z)).join(''));
      insist(m>=1);const e=p.k?[p]:p.x;
      insist(e.length*m<=MAX,'资源：序数简写的幂展开过长');
      let acc=[];if(e.length===1)acc=Array(m).fill(e[0]);else for(let j=0;j<m;j++)acc=plus(acc,e);
      p=phi(0,acc);
   }
   depth--;return p;
 }
 function part(){
   if(/\d/.test(s[i]||''))return Array(nat()).fill(one);
   return [factor()];
 }
 function product(){
   let a=part();
   while(s[i]==='·'||s[i]==='*'){
     i++;insist(a.length===1);
     if(/\d/.test(s[i]||'')){const c=nat();insist(c>0);a=Array(c).fill(a[0]);break;}
     const b=factor(),u=a[0].k?a:a[0].x,v=b.k?[b]:b.x;
     a=[phi(0,plus(u,v))];
   }
   return a;
 }
 function add(){
   let a=product();
   while(s[i]==='+'){
     i++;const b=product();insist(a.length+b.length<=MAX,'资源：序数简写的和过长');
     insist(b.length&&a.length&&cp(a.at(-1),b[0])>=0,'请按序数标准形排列加项');
     a.push(...b);
   }
   return a;
 }
 const a=add();insist(i===s.length,'序数简写有多余字符');return a;
}
function shortTower(a){return a.length>=9&&a.every((v,i)=>v===i)?'ω↑↑'+(a.length-1):'';}
function scalar(s){
 const t=/^(?:ω|w)↑↑([1-9][0-9]*)$/.exec(s);
 if(t){const n=finiteToken(t[1]);insist(n*n<=18000000,'资源：幂塔展开过长');return tower(n);}
 if(/^hco$/i.test(s))return U;
 if(/^(?:BO|TSSO|QSSO|QiSSO)$/i.test(s))return milestone(s);
 if(/^sho$/i.test(s))return Scol;
 if(/^z\d+(?:\[\d+\])?$/i.test(s))return read(s);
 return enc(expr(s));
}
function fields(source){
 let parts=[],a=0,d=0;
 for(let i=0;i<source.length;i++){
   const c=source[i];
   if(c==='('||c==='[')d++;
   else if(c===')'||c===']'){d--;insist(d>=0,'序数简写括号未配对');}
   else if(!d&&c===','){parts.push(source.slice(a,i));a=i+1;}
 }
 insist(!d,'序数简写括号未配对');parts.push(source.slice(a));
 return parts;
}
function parseGloss(s,l=0){
 insist(l<480,'资源：注读过深');s=s.trim();insist(s.length,'注读不能为空');
 if(s==='()')return 0;
 const f=fields(s);if(f.length>1)return projectHead(f.map(t=>parseGloss(t,l+1)));
 if(s.startsWith('(')&&s.endsWith(')')){
   const a=fields(s.slice(1,-1)).map(t=>parseGloss(t,l+1));return a.every(t=>t===0)?a.length:projectHead(a);
 }
 return scalar(s);
}
function column(a,cache){
 if(!Array.isArray(a))return String(a);
 if(cache.has(a))return cache.get(a);
 let s;
 if(a.length===2&&a[0]===0&&a[1]===1)s='ω';
 else if(a.length===2&&a[0]===0&&equal(a[1],Wcol))s='ε₀';
 else if(a.length===3&&equal(a,Scol))s='SHO';
 else if(a.every(n=>typeof n==='number'))s=shortTower(a)||fmt(dec(a));
 else if(staircaseName(a))s=staircaseName(a);
 else if(a.length>1&&a[0]===0&&a.slice(1).every(t=>typeof t==='number'||Array.isArray(t)&&t.every(z=>typeof z==='number'))){
   const words=a.map((t,i)=>!i?[]:typeof t==='number'?Array(t).fill(0):t);
   if(colsCmp(words,cutoff)<0)s=fmt(dec(a));
   else s='('+expandedSlots(a).map(t=>column(t,cache)).join(',')+')';
 }
 else if(shortRung.has(a))s=shortRung.get(a);
 else {
   const k=exactStage(a);
   if(k>=4)s='Z'+k;
   else {
      const t=expandedSlots(a).map(v=>column(v,cache));s='('+t.join(',')+')';
   }
 }
 cache.set(a,s);return s;
}
function show(x){
 if(x.compact)return x.compact;
 const a=raw(x);
 if(!Array.isArray(a))return String(a);
 // Never contract the outer row. Only the immediate ordinal columns
 // may be read as a single named value. A ladder has depth-zero root.
 const cache=new WeakMap();
 return '['+expandedSlots(a).map(v=>column(v,cache)).join(',')+']';
}
function whole(x){
 if(x.compact)return x.compact;
 const a=raw(x);
 if(!Array.isArray(a))return String(a);
 if(a.length===3&&same(a,Scol))return '[SHO]';
 if(!x.terms.length&&colsCmp(x.tail,cutoff)<0)return '['+(shortTower(a)||fmt(dec(a)))+']';
 if(!x.terms.length&&staircaseName(a))return '['+staircaseName(a)+']';
 const cache=new WeakMap(),t=expandedSlots(a).map(v=>column(v,cache));
 return '['+t.join(',')+']';
}
return {show,whole,parseGloss,U,cutoff,expr,fmt,fromPairs,pairs,enc,dec,cmp,milestone,staircaseName};

};


/*
 * Dependent column regrowth.  B consists of already decoded ordinal columns.
 * This adapter does not admit terms or canonicalize a leading literal.
 * A fixed point is detected from the finite Veblen normal form of a column,
 * not from its label or by a string match. Nothing above HCO is changed.
 */
function makeDependencyRules(core,hco){
  const {dec,enc,fmt,cmp}=hco;
  const {decode,raw,pack,kind,cutRow,firstOver,step,charge}=core;
  const boundary=decode(hco.U),memo=new WeakMap(),words=new WeakMap();
  const zero=[],one=[{k:0,x:zero}];
  const eq=(x,y)=>cmp(x,y)===0;
  const phi=(k,x)=>x.length===1&&x[0].k>k?x:[{k,x}];
  const add=(x,y)=>{
    if(!y.length)return x;
    let n=x.length;
    while(n&&cmp([x[n-1]],[y[0]])<0)n--;
    return [...x.slice(0,n),...y];
  };
  const isSucc=x=>x.length>0&&eq(x.slice(-1),one);
  const single=x=>x.length===1?x[0]:null;
  function inside(c){
    let v=memo.get(c);if(v)return v;
    v=dec(raw(c));memo.set(c,v);words.set(v,c);return v;
  }
  function outside(v){
    let c=words.get(v);if(c)return c;
    c=decode(enc(v));memo.set(c,v);words.set(v,c);return c;
  }
  // A closure is used only when witnessed by a previous column. This is
  // equivalent to checking that X is the least phi_i fixed point above r.
  function closure(i,r){
    let q=r;
    while(q.length&&q[0].k<=i)q=q[0].x;
    if(!q.length)return phi(i+1,zero);
    const b=q[0].k===i+1?q[0].x:q.slice(0,1);
    return phi(i+1,add(b,one));
  }
  function parent(v,j){
    let h=j-1;while(h>=0&&cmp(v[h],v[j])>=0)h--;return h;
  }
  // Each recipe refers only to earlier strict parents. At a sum, take
  // the longest nonzero operand prefix, breaking ties towards the right.
  // No variable can bind an operator index, an empty argument, or the
  // entire head currently being defined.
  function recipe(v,j,start){
    const spine=[],refs=[];
    for(let h=parent(v,j);h>=start;h=parent(v,h))if(v[h].length)spine.push(h);
    function build(t,bind){
      charge();
      if(!t.length)return ()=>zero;
      let best=-1,len=0;
      if(bind)for(const h of spine){
        const c=v[h];charge();
        if(c.length>len&&c.length<=t.length&&eq(c,t.slice(0,c.length))){len=c.length;best=h;}
      }
      if(best>=0){
        refs.push(best);const rest=build(t.slice(len),true);
        return env=>add(env[best],rest(env));
      }
      const a=t[0],inside=build(a.x,true),after=build(t.slice(1),true);
      return env=>add(phi(a.k,inside(env)),after(env));
    }
    return {run:build(v[j],false),refs};
  }
  // A principal residual xi=omega^lambda has a genuine exponent lambda,
  // even if xi itself is an epsilon number and hence lambda=xi.
  function project(lambda,j){
    const a=isSucc(lambda)?lambda.slice(0,-1):inside(step(outside(lambda),j));
    return phi(0,a);
  }
  function check(p){if(!p)throw Error("依赖回填的结构不变量不成立");}
  function derive(B,n,jumpTarget){
    if(!n||B.length<3||B.some(c=>c.top||c.terms.length||core.cmp(c,boundary)>=0))return null;
    const cut=cutRow(B),t=B.length-1,p=cut.r;
    if(kind(cut.y)!=='limit'||p<0)return null;
    const v=B.map(inside),x=v[p],y=v[t],X=single(x),Y=single(y);
    // Each protected update consumes the first crossing of some finite
    // principal-constructor level. Other columns may be arbitrarily nested.
    const head=z=>z.length?z[0].k:0;
    const open=head(x)>0&&v.slice(0,p).every(a=>head(a)<head(x));
    let mode='',root=p,rank=-1,r=-1,seed=null,lambda=null,band=null;
    let hitInfo=null;
    if(open&&X&&X.k>=2&&Y){
      const i=X.k-1;
      r=parent(v,p);
      if(r>=0&&eq(closure(i,v[r]),x)){
        const a=v[r].slice(0,1);
        if(!cut.V.length&&a.length&&cmp(a,one)>0&&Y.k===X.k&&eq(Y.x,add(X.x,one))){
          mode='entry';rank=i;seed=a;
        }else if(Y.k===i&&Y.x.length===2&&eq(Y.x.slice(0,1),x)){
          const xi=Y.x.slice(1);
          if(cmp(xi,one)>0&&cmp(xi,x)<0){
            mode='feedback';rank=i;seed=xi;
            lambda=xi[0].k?xi:xi[0].x;
          }
        }
      }
    }
    if(jumpTarget){
      if(mode!=='feedback')return null;
      // Projecting once then deleting all but the first new slot traverses
      // lambda -> lambda[1] (or the predecessor). Before a low word can
      // pass its proper prefix lambda[0], it must land there exactly.
      // Restart only when the *entire* target lies at or below that prefix.
      const u=inside(step(outside(lambda),0));
      const z=outside(phi(rank,add(x,phi(0,u))));
      const candidate=B.slice(0,-1).concat([z]);
      if(core.bodyCmp(candidate,jumpTarget)>=0)return candidate;
      // For limit lambda the low [1] stream reaches its shorter prefix
      // through u+1: a limit [1] cannot shorten the underlying low word.
      if(!isSucc(lambda)){
        const k=outside(phi(rank,add(x,phi(0,add(u,one)))));
        const upper=B.slice(0,-1).concat([k]);
        if(core.bodyCmp(upper,jumpTarget)>=0&&core.bodyCmp(upper,B)<0)return upper;
      }
      return null;
    }
    // Visible paired dependence. The argument x of the final principal
    // constructor is exactly the exposed leading principal x. Extend the
    // first real crossing a and the complete y together, rather than
    // projecting only a single ladder. No lookup of a named ordinal or
    // a grade/width, and no state/marker columns.
    if(!mode&&open&&!cut.V.length&&X&&Y&&X.k===Y.k&&eq(Y.x,x)){
      mode='paired';rank=X.k;hitInfo=firstOver(cut.y,cut.x);
      seed=inside(hitInfo.t);
    }
    if(!mode&&!cut.V.length&&Y&&Y.k>=2&&(!Y.x.length||isSucc(Y.x))){
      const o=firstOver(cut.y,cut.x);
      if(o.i&&!o.hit){
        const lo=inside(step(cut.y,o.i-1));
        mode='band';rank=Y.k-1;band=o.i-1;
        while(root>0&&cmp(v[root-1],lo)>=0&&cmp(v[root-1],v[root])<0)root--;
      }
    }
    if(!mode&&(!open||!cut.V.length))return null;
    const programs=[];
    if(cut.V.length){
      const mobile=new Set([p]);
      for(let j=p+1;j<t;j++){
        const f=recipe(v,j,p);
        if(f.refs.some(h=>mobile.has(h)))mobile.add(j);
        programs.push(f);
      }
      if(!mode&&mobile.size===1)return null;
    }
    if(!mode){mode='bound';hitInfo=firstOver(cut.y,cut.x);}
    const width=mode==='paired'?2:mode==='feedback'?2+cut.V.length:t-root;
    const count=t+n*width;
    if(!Number.isSafeInteger(count)||count>10000)throw new RangeError('资源：依赖回填列数超出本次显式预算');
    charge(count);
    const result=B.slice(0,-1),links=programs.map((f,j)=>[p+1+j,...f.refs]);
    const note={
      rule:({paired:'双列回填：末列以父列为参数，首个越父真子和完整末列沿同一函数同步迭代',
             entry:'相邻不动点：带入左侧根的主项，再沿同一函数迭代',
             feedback:'参数回填：投影剩余幂次，然后重建相邻闭包',
             band:'同带回填：连续活动段逐列同升',
             bound:'复制回填：按新根重算坏部中所依赖的参数'})[mode],
      dependency:mode,root,good:B.slice(0,root),badRoot:B[root],parent:p,end:cut.y,
      copyWord:B.slice(root+1,t),copies:n,width
    };
    if(rank>=0)note.operator='φ'+rank;
    if(mode==='feedback'||mode==='entry'){note.anchor=r;note.residual=fmt(seed);}
    if(band!==null)note.interval=band;
    if(links.length)note.bindings=links;
    if(hitInfo){note.first=hitInfo.i;note.hit=hitInfo.hit;}
    let env=v.slice(0,t),right=y;
    for(let j=1;j<=n;j++){
      if(mode==='paired'){
        const left=j===1?seed:phi(rank,seed),next=j===1?right:phi(rank,right);
        check(cmp(j===1?x:right,left)<0&&cmp(left,next)<0);
        result.push(j===1?hitInfo.t:outside(left),j===1?cut.y:outside(next));
        seed=left;right=next;
      }else if(mode==='entry'){
        const a=phi(rank,j===1?add(x,seed):env[p]);
        check(cmp(env[p],a)<0&&cmp(a,y)<0);
        result.push(outside(a));env[p]=a;
      }else if(mode==='band'){
        for(let h=root;h<=p;h++){
          const a=phi(rank,env[h]);
          check(cmp(env[h],a)<0&&cmp(a,y)<0);
          result.push(outside(a));env[h]=a;
        }
      }else{
        if(mode==='feedback'){
          const d=project(lambda,j),base=env[p],next=phi(rank,add(base,d)),fixed=closure(rank,next);
          check(cmp(d,zero)>0&&cmp(d,seed)<0&&cmp(base,next)<0&&cmp(next,fixed)<0);
          if(j===1)check(cmp(next,y)<0&&cmp(y,fixed)<0);
          result.push(outside(next),outside(fixed));env[p]=fixed;
        }else{
          const col=j===1?hitInfo.t:step(cut.y,hitInfo.i+j-1);
          result.push(col);env[p]=inside(col);
        }
        for(let h=p+1;h<t;h++){
          const val=programs[h-p-1].run(env);
          result.push(eq(val,v[h])?B[h]:outside(val));env[h]=val;
        }
      }
    }
    check(result.length===count&&core.cmp(result[t],cut.x)>=0&&core.cmp(result[t],cut.y)<0);
    return {to:pack(result),note};
  }
  derive.jump=(A,B)=>derive(A,1,B);
  return derive;
}

const core=makeBridge(makeHigh);
const hco=makeOrdinalGloss({raw:core.raw,low:core.low,read:s=>core.raw(core.parse(s)),colsCmp,same,stair,tower});
const dependencyRules=budget(()=>makeDependencyRules(core,hco));
const pool=new Map(),sig=new WeakMap(),wire='fbss-fold-13:';
const {low,nat,W,E,S,Q,limit,cmp,kind,raw,decode,pack}=core;
const clean=s=>s.trim().replace(/[₀-₉]/g,c=>String(c.charCodeAt(0)-0x2080))
 .replace(/ε_0/gi,'ε0').replace(/（/g,'(').replace(/）/g,')').replace(/，/g,',')
 .replace(/(?<=\d)\s*\.\s*(?=\d)/g,',');
const safe=n=>n<=9007199254740991n?Number(n):String(n);
function index(n){
 if(typeof n==='number'&&!Number.isSafeInteger(n))throw new RangeError('资源：超大下标请使用十进制字符串');
 check(typeof n==='bigint'||typeof n==='number'||typeof n==='string'&&/^\d+$/.test(n),'需要自然数');
 n=BigInt(n);check(n>=0n,'负下标');return n;
}
function resource(e){return e instanceof RangeError||/资源|保护|预算|超出/.test(String(e.message));}
function room(b,s){if(!b)throw new RangeError('资源：'+s+'，并非数学界限。');}
const token=t=>'Z'+t.k+t.p.map(i=>'['+i+']').join('')+(t.half?'[0]':'');
function mark(x,t){if(t)sig.set(x,t);return x;}
function rank(x){
 if(!x||x.top)return null;
 if(sig.has(x))return sig.get(x);
 if(x.terms.length!==1||x.tail.length)return null;
 const B=x.terms[0];
 if(B.length<4)return null;
 const k=band(B);
 const count=B.length-k;let t=null;
 if(!count)t={k:BigInt(k-1),p:[]};
 else if(k<=12&&count<=48){
  const info=core.high.inspect(B);
  if(info&&info.d===count&&info.kind==='ordinary')t={k:BigInt(k),p:[BigInt(count)]};
 }
 if(t)sig.set(x,t);return t;
}
// A copied raw row does not carry an in-memory path. Recover one only
// when a bounded search reaches the exact same physical term. At each
// certified adjacent step, the index is at most the target width minus
// the retained prefix length. No success based merely on shape.
function band(B){
 let k=3;
 while(k<B.length&&!cmp(B[k],core.stage(k-1)))k++;
 return k;
}
// For positive d, Z_k[d] takes exactly k first children to reach
// the first paired cut. Every step up to it changes width by n-1.
// At the cut a positive step instead adds n genuine pairs after deletion;
// its [0] removes only the right half of the last pair.
function canAdvance(k,p){
 const t=BigInt(p.length);
 if(t<=k)return true;
 // If a higher cut passes over a lower pair, the left neighbor is
 // still strictly below its half-pair. Exactly one ordinary step
 // remains adjacent. Only an all-first run reaches this level's cap.
 if(t===k+1n)return !atPair(k,p);
 // A non-first index in the first three cuts fixes a nonterminal
 // prefix above the paired cut. The ordinary longer window applies.
 return t<=p[0]+k&&(p[1]>1n||p[2]>1n||p[3]>1n);
}
function atPair(k,p){return BigInt(p.length)===k+1n&&p.slice(1).every(i=>i===1n);}
function recover(x){
 const known=rank(x);if(known)return known;
 if(x.top||x.terms.length!==1||x.tail.length||cmp(x,S)<=0)return null;
 const B=x.terms[0],k=band(B),p=[];
 if(k>64)return null;
 let y=core.stage(k);
 for(;;){
   charge();
   const c=cmp(x,y);
   if(!c){const t={k:BigInt(k),p};sig.set(x,t);return t;}
   if(c>0)return null;
   // This search is only used before a *positive* cut. A pair or
   // half-pair already reached below a cap has no further positive
   // shortcut. Do not construct speculative pairs from the width
   // of an unrelated ordinary word; materialize that word directly.
   if(!canAdvance(BigInt(k),p))return null;
   if(cmp(x,core.step(y,0))<=0)return null;
   const L=B.length-y.terms[0].length+1;if(L<1)return null;
   let i=1,j=1;
   while(j<L&&cmp(core.step(y,j),x)<0){charge();i=j+1;j=Math.min(L,2*j);}
   if(cmp(core.step(y,j),x)<0)return null;
   while(i<j){charge();const h=Math.floor((i+j)/2);if(cmp(core.step(y,h),x)<0)i=h+1;else j=h;}
   p.push(BigInt(i));y=core.step(y,i);
 }
}
function wide(t){
 const x={compact:token(t),lazy:true,terms:[],tail:[]};
 return mark(x,t);
}
function peak(k){
 check(k>=3n,'阶号不能低于 3');
 const t={k,p:[]};
 return k>9n?wide(t):mark(core.stage(Number(k)),t);
}
// On an increasing run whose parent is adjacent, removing the last
// ordinal goes to the immediately preceding sibling. Only use this
// identity on the proved empty-intervening-block initial segment.
function nextSig(t,n){
 if(!t)return null;
 const k=t.k,p=t.p.slice();
 if(t.paired){
   if(n)return null;
   if(!t.half)return {k,p,paired:true,half:true};
   if(p.at(-1)>1n){p[p.length-1]--;return {k,p,paired:true};}
   p.pop();return nextSig({k,p},0n);
 }
 if(n&&atPair(k,p)){p.push(n);return {k,p,paired:true};}
 if(n){
   if(!canAdvance(k,p))return null;
   p.push(n);return {k,p};
 }
 if(!p.length)return k>3n?{k:k-1n,p:[]}:null;
 while(p.length&&p.at(-1)===1n)p.pop();
 if(!p.length)return k>3n?{k:k-1n,p:[]}:null;
 p[p.length-1]--;return {k,p};
}
function sigCmp(a,b){
 let c=cmpN(a.k,b.k);if(c)return c;
 for(let i=0;i<Math.min(a.p.length,b.p.length);i++){
    c=cmpN(a.p[i],b.p[i]);if(c)return c;
 }
 if(a.p.length===b.p.length)return cmpN(!!b.half,!!a.half);
 return cmpN(b.p.length,a.p.length);
}
function light(t){
 if(!t||t.k>9n)return false;
 let cost=1n;
 for(const i of t.p){if(i>60n)return false;cost*=1n+i;}
 return cost*(t.k-1n)<=2500n;
}
function actual(t){
 room(t.k<=64n&&t.p.every(x=>x<=600n),'当前路径需要物化过大的列');
 let a=core.stage(Number(t.k));
 for(const n of t.p)a=core.step(a,Number(n));
 if(t.half)a=core.step(a,0);
 return mark(a,t);
}
function converted(t){
 if(!t.p.length)return peak(t.k);
 if(!light(t))return wide(t);
 try{const v=actual(t);core.text(v);return v;}catch(e){if(!resource(e))throw e;return wide(t);}
}
function mixed(v,x){
 const t=sig.get(v);
 if(!x.terms.length)return 1;
 const B=x.terms[0];
 if(t.k>BigInt(B.length+1))return 1;
 const m=BigInt(band(B));if(t.k!==m)return cmpN(t.k,m);
 room(t.k<=64n,'混合级号比较的展开量过大');
 let y=core.stage(Number(t.k));
 for(const i of t.p){
   if(cmp(x,y)>=0)return -1;
   const c=BigInt(B.length+1);
   room(c<=600n||i<=600n,'比较所需的显式前缀过长');
   const a=core.step(y,Number(i<c?i:c));
   if(i>c){room(cmp(x,a)<=0,'无法在允许的前缀内区分混合大项');return 1;}
   y=a;
 }
 if(t.half)y=core.step(y,0);
 return cmp(y,x);
}
function compare(x,y){
 if(x===y)return 0;
 if(x.top||y.top)return cmpN(!!x.top,!!y.top);
 if(!x.lazy&&!y.lazy)return cmp(x,y);
 const a=rank(x),b=rank(y);
 if(a&&b)return sigCmp(a,b);
 return x.lazy?mixed(x,y):-mixed(y,x);
}
function label(x){
 if(x.compact)return x.compact;
 const a=raw(x);
 return a===0?'()':a===1?'(0)':core.encode(native(a));
}
function gloss(x){
 if(x.compact)return x.compact;
 const a=raw(x);
 return a===0?'[0]':a===1?'[1]':hco.show(x);
}
function value(x){
 if(x.compact)return x.compact;
 const a=raw(x);
 if(same(a,hco.U))return 'HCO';
 const w=hco.whole(x);
 return w.startsWith('[')&&!w.includes(',')?w.slice(1,-1):label(x);
}
function line(x){
 const r=label(x),s=gloss(x);
 return s.startsWith('[')&&s!==r?r+' '+s:r;
}
function getKind(x){return x.lazy?'limit':kind(x);}
function regular(x,n){
 const original=x;
 if(x.top&&n>=5n)return {to:peak(n-2n),note:{rule:'顶层共尾带',copies:safe(n)}};
 const t=n>0n?recover(x):rank(x),u=nextSig(t,n);
 if(t&&n===0n&&!t.p.length&&t.k===3n)return core.calc(Q,0);
 if(u&&(x.lazy||!light(u)))return {to:converted(u),note:n&&u.paired?
     {rule:'双列回填：每份两列',dependency:'paired',width:2,copies:safe(n)}:
     {rule:n?'末列沿父后的严格上升段整列回填':'删去完整末列',copies:safe(n)}};
 if(x.lazy){
    room(t.k<=64n,'需要超出单次预算的深层父表');
    x=actual(t);
 }
 room(n<=9007199254740991n,'显式复制下标太大');
 try{
   const a=core.calc(x,Number(n)),y=a.to;
   if(u)mark(y,u);
   if(!y.top&&y.terms.length){
      try{core.text(y);hco.show(y);}catch(e){
        if(!resource(e))throw e;
        if(u)a.to=wide(u);
        else y.compact=label(original)+'['+n+']';
      }
   }
   return a;
 }catch(e){if(!u||!resource(e))throw e;return {to:wide(u),note:{rule:'按整列回填，使用可重放的基本列短写',copies:safe(n)}};}
}
function expand(x,n){
 n=index(n);
 const a=regular(x,n);
 if(getKind(x)!=='zero')check(compare(a.to,x)<0,'展开结果不严格下降');
 return a;
}
function annotated(x,a){
 const v=clean(gloss(x)).replace(/\s/g,''),w=a.replace(/\s/g,'');
 if(v===w)return true;
 const old=clean(hco.whole(x)).replace(/\s/g,'');if(old===w)return true;
 if(!v.includes('↑↑')&&!old.includes('↑↑')||w[0]!=='['||!w.endsWith(']'))return false;
 return compare(x,decode(hco.parseGloss(w.slice(1,-1))))===0;
}
function ingest(s){
 check(typeof s==='string','需要序数表达式');
 room(s.length<=980000,'文本太长');s=clean(s);
 if(s[0]==='['){
   let d=0,r=-1;
   for(let i=0;i<s.length;i++){if(s[i]==='[')d++;else if(s[i]===']'&&!--d){r=i;break;}}
   check(r>0,'方括号未闭合');
   if(r===s.length-1)return decode(hco.parseGloss(s.slice(1,-1)));
 }
 const sep=/\s+\[/.exec(s);
 if(sep&&s.endsWith(']')){
   const x=ingest(s.slice(0,sep.index));
   check(annotated(x,s.slice(sep.index)),'方括号注读与原序列不一致');
   return x;
 }
 const m=/((?:\[[0-9]+\])+)$/.exec(s);
 if(m){
    let x=ingest(s.slice(0,-m[1].length));
    for(const a of m[1].matchAll(/\[([0-9]+)\]/g))x=expand(x,BigInt(a[1])).to;
    return x;
 }
 let name=/^z([0-9]+)$/i.exec(s);
 if(name){const k=BigInt(name[1]);return k===2n?S:peak(k);}
 if(/^hco$/i.test(s))return decode(hco.U);
 if(/^(?:BO|TSSO|QSSO|QiSSO)$/i.test(s))return decode(hco.milestone(s));
 if(s[0]==='('){
   let d=0;for(let i=0;i<s.length;i++){
     if(s[i]==='(')d++;
     else if(s[i]===')'&&!--d){
       const suffix=s.slice(i+1).trim();
       if(suffix){
         const x=ingest(s.slice(0,i+1));
         if(suffix.startsWith('['))check(annotated(x,suffix),'注读不一致');
         else check(suffix[0]==='('&&!compare(x,ingest(suffix)),'旧版注读与原式不一致');
         return x;
       }break;
     }
   }
 }else if(s.includes(','))s='('+s+')';
 if((s[0]==='('&&s.includes('+'))||/^(?:ε[1-9]|ε\()/.test(s)||/(?:ε[1-9]|ε\()/.test(s)||/[↑·^⁰¹²³⁴⁵⁶⁷⁸⁹ζ ηφϕ]|\b(?:BO|QSSO|TSSO|QiSSO)\b/i.test(s.replace(/\s/g,'')))return decode(hco.parseGloss(s));
 return core.parse(s);
}
function write(x){
 const id=wire+label(x);
 if(pool.size>=512)pool.delete(pool.keys().next().value);
 pool.set(id,x);return id;
}
function load(id){
 check(typeof id==='string'&&id.startsWith(wire),'非本版序数序列');
 if(pool.has(id))return pool.get(id);
 const x=ingest(id.slice(wire.length));check(write(x)===id,'非规范序数列');return x;
}
const readLine=s=>budget(()=>write(ingest(s)));
function trace(id,n=0){
 const x=load(id),{to,note}=expand(x,n);
 const render=v=>v?.terms?value(v):arr(v)?v.map(render):typeof v==='bigint'?String(v):v;
 const rec={source:label(x),reading:gloss(x),kind:getKind(x),index:safe(index(n)),result:label(to),readingAfter:gloss(to)};
 for(const [k,v] of Object.entries(note))if(v!==undefined)rec[k]=render(v);
  // Express every position in the complete physical input. Some kernel
  // notes are local to the last principal block; root is already global.
  if(!x.lazy&&!x.top){
   const src=raw(x);
   if(arr(src)){
    const {indices,protectedAt}=nativeTable(src);
    const off=note.goodBlocks?x.terms.slice(0,note.goodBlocks).reduce((n,b)=>n+b.length,0):0;
    const loc=i=>indices[off+i];
    if(protectedAt.length)rec.protectedColumns=protectedAt.slice();
    if(Number.isInteger(note.root)){
     rec.root=indices[note.root];
     if(note.good&&x.terms.length&&!x.tail.length){
      const row=x.terms.flat(),cells=[];
      for(let i=0;i<row.length;i++){
       if(cells.length<indices[i])cells.push('(0)');
       cells.push(render(row[i]));
      }
      rec.good=cells.slice(0,rec.root);
      if(note.copyWord)rec.copyWord=cells.slice(rec.root+1,-1);
     }
    }
    for(const key of ['parent','anchor'])if(Number.isInteger(note[key]))rec[key]=loc(note[key]);
    if(note.bindings)rec.bindings=note.bindings.map(b=>b.map(loc));
    if(!x.tail?.length&&note.blocks)rec.blockWidth=indices.at(-1)-indices[off];
   }
  }
 return rec;
}
function arity(id){
 const x=load(id);
 if(!x.lazy){const a=raw(x);return arr(a)?nativeTable(a).columns.length:null;}
 const t=rank(x),{k,p}=t;
 return safe(k+2n+p.reduce((a,b)=>a+b-1n,0n)+(t.paired?p.at(-1)-(t.half?1n:0n):0n));
}
// Each NER mode renders the same decoded columns. Never interpret a printed
// caret as a macro, or feed user text to an HTML/TeX parser.
function makeTypesetter(tex){
 const esc=tex?s=>String(s).replace(/[\\{}#$%&_~^]/g,c=>c==='\\'?'\\textbackslash{}':c==='~'?'\\textasciitilde{}':c==='^'?'\\textasciicircum{}':'\\'+c)
  :s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
 const literal=s=>tex?'\\texttt{'+esc(s)+'}':esc(s);
 const name=s=>tex?'\\mathrm{'+esc(s)+'}':esc(s);
 const sub=(b,i)=>b+(tex?'_{'+i+'}':'<sub>'+i+'</sub>');
 const power=(b,i)=>b+(tex?'^{'+i+'}':'<sup>'+i+'</sup>');
 const parens=s=>tex?'\\left('+s+'\\right)':'('+s+')';
 const brackets=s=>tex?'\\left['+s+'\\right]':'['+s+']';
 const symbols=tex?['\\omega','\\varepsilon','\\zeta','\\eta','\\varphi']:['ω','ε','ζ','η','φ'];
 const mul=tex?'\\cdot ':'·',omega=symbols[0];
 // Finite-index Veblen normal forms are lists of principal summands.
 // Repeated summands are a right coefficient. A fixed point in the head of
 // an omega exponent is instead a multiplicative factor with its own power.
 function normal(v){
   if(!v.length)return '0';
   const chunks=[];
   for(let i=0,j;i<v.length;i=j){
     const p=v[i];j=i+1;
     while(j<v.length&&hco.cmp([p],[v[j]])===0)j++;
     const n=j-i;
     chunks.push(!p.k&&!p.x.length?String(n):atom(p)+(n===1?'':mul+n));
   }
   return chunks.join('+');
 }
 function atom(p){
   const k=p.k,x=p.x;
   if(k>0)return k<4?sub(symbols[k],normal(x)):sub(symbols[4],k)+parens(normal(x));
   if(!x.length)return '1';
   if(!x[0].k&&!x[0].x.length)return x.length===1?omega:power(omega,x.length);
   if(x[0].k){
     let j=1;while(j<x.length&&hco.cmp([x[0]],[x[j]])===0)j++;
     const b=atom(x[0]);
     return (j===1?b:power(b,j))+(j<x.length?mul+atom({k:0,x:x.slice(j)}):'');
   }
   return power(omega,normal(x));
 }
 function lowName(a){
   if(a.length>=9&&a.every((v,i)=>v===i))return omega+(tex?'\\uparrow\\uparrow ':'↑↑')+(a.length-1);
   return normal(hco.dec(a));
 }
 const Scol=raw(S);
 function column(a,cache){
   if(!arr(a))return String(a);
   if(cache.has(a))return cache.get(a);
   let s;
   if(a.length===3&&same(a,Scol))s=name('SHO');
   else if(a.every(n=>typeof n==='number'))s=lowName(a);
   else if(hco.staircaseName(a))s=name(hco.staircaseName(a));
   else if(a.length>1&&a[0]===0&&a.slice(1).every(t=>typeof t==='number'||arr(t)&&t.every(z=>typeof z==='number'))){
     const words=a.map((t,i)=>!i?[]:typeof t==='number'?Array(t).fill(0):t);
     s=colsCmp(words,hco.cutoff)<0?lowName(a):parens(expandedSlots(a).map(t=>column(t,cache)).join(','));
   }else s=parens(expandedSlots(a).map(v=>column(v,cache)).join(','));
   cache.set(a,s);return s;
 }
 return (id,view)=>budget(()=>{
   const x=load(id);
   if(view==='raw'||x.compact||x.top)return literal(label(x));
   const a=raw(x);
   if(!arr(a)){
     if((a===0||a===1)&&view!=='value'){
       const m=brackets(String(a));
       return view==='ordinal'?m:literal(label(x))+(tex?'\\quad ':' ')+m;
     }
     return String(a);
   }
   if(view==='value'){
     if(same(a,hco.U))return name('HCO');
     if(same(a,Scol))return name('SHO');
     if(!x.terms.length&&colsCmp(x.tail,hco.cutoff)<0)return lowName(a);
     if(!x.terms.length&&hco.staircaseName(a))return name(hco.staircaseName(a));
     return literal(label(x));
   }
   const cache=new WeakMap();
   const row=brackets(expandedSlots(a).map(v=>column(v,cache)).join(','));
   return view==='ordinal'?row:literal(label(x))+(tex?'\\quad ':' ')+row;
 });
}
const texView=makeTypesetter(true),htmlView=makeTypesetter(false);
function typeset(view){return {latex:id=>texView(id,view),html:id=>htmlView(id,view)};}
const api={
 id:'fbss-ordinal-sequences-v13',name:'FBSS · Zω 序数序列 13',
 description:['() 为 0，(0) 为 1。所有非空序列都从真实的 0 起步。每个以 ω 起步的加数写 0,1,ω；头部的 1 是结构列，不参与找父。剪去该 ω 时一同收回，ε₀[0]=1。末 0 无父，末 1 回到所在主块的 0。','方括号逐列注读原式。外层永不合并，内层序数各占一列。','低于 HCO 的主项使用有限级 Veblen 标准形。','复制时按严格父链重算坏部所依赖的列；有限指标不动点按活动段升阶。同源双列成对回填，末列删去只退半对。高层采用有限证明准入。'],
 init:()=>[readLine('limit')],
 display:{...typeset('main'),plain:id=>budget(()=>line(load(id))),from_display:readLine},
 display_equiv:{raw:{...typeset('raw'),name:'原序列',plain:id=>budget(()=>label(load(id))),from_display:readLine},
                value:{...typeset('value'),name:'整项序数值',plain:id=>budget(()=>value(load(id))),from_display:s=>budget(()=>{try{return write(ingest(s));}catch(e){if(resource(e))throw e;return write(decode(hco.parseGloss(s)));}})},
                ordinal:{...typeset('ordinal'),name:'逐列注读',plain:id=>budget(()=>gloss(load(id))),from_display:readLine}},
 FS:(id,n)=>budget(()=>write(expand(load(id),n).to)),
 compare:(a,b)=>budget(()=>compare(load(a),load(b))),
 is_limit:id=>budget(()=>getKind(load(id))==='limit'),
 debug:{trace:(id,n)=>budget(()=>trace(id,n)),trace_display:(s,n)=>budget(()=>trace(readLine(s),n)),arity:id=>budget(()=>arity(id))},
 debug_verification:{standard:id=>budget(()=>{try{return readLine(line(load(id)))===id;}catch(e){if(resource(e))throw e;return false;}})}
};
if(typeof module!=='undefined'&&module.exports)module.exports=api;
if(typeof register_notation==='function')register_notation(api);


globalThis.__fbss={core,hco,dependencyRules,api,finiteProofAdmission};
})();

