import re,sys,json,glob,os
# 從 DuoUpdater（MIT）的 Recipes/*.swift 取出簡單的食譜資料
R=sys.argv[1]
def strlit(s,i):
    # 讀一個字串常值，回傳 (值, 結束位置)；支援 "..." 與 #"..."#（含 \#( ) 插值）
    raw=0
    while s[i]=='#': raw+=1; i+=1
    assert s[i]=='"'
    if s[i:i+3]=='"""': raise ValueError('multiline')
    i+=1; out=[]; close='"'+'#'*raw
    esc='\\'+'#'*raw
    while True:
        if s.startswith(close,i):
            return (out if any(isinstance(x,tuple) for x in out) else ''.join(out)),i+len(close)
        if s.startswith(esc,i):
            j=i+len(esc)
            if s[j]=='(':
                depth=1;k=j+1
                while depth:
                    if s[k]=='(':depth+=1
                    elif s[k]==')':depth-=1
                    k+=1
                out.append(('EXPR',s[j+1:k-1])); i=k; continue
            if raw==0:
                c=s[j]; out.append({'n':'\n','t':'\t','"':'"','\\':'\\'}.get(c,'\\'+c)); i=j+1; continue
            out.append(s[i:j+1]); i=j+1; continue
        out.append(s[i]); i+=1
def evaluate(expr,consts):
    expr=expr.strip()
    parts=[];i=0
    while i<len(expr):
        c=expr[i]
        if c in ' \n+\t': i+=1; continue
        if c in '#"':
            v,i=strlit(expr,i); parts.append(v); continue
        m=re.match(r'URL\(string:\s*',expr[i:])
        if m:
            i+=m.end(); v,i=strlit(expr,i)
            while i<len(expr) and expr[i] in ')!': i+=1
            parts.append(v); continue
        m=re.match(r'(?:Self\.|[A-Za-z_][A-Za-z0-9_]*\.)?([A-Za-z_][A-Za-z0-9_]*)',expr[i:])
        if m and m.group(1) in consts:
            parts.append(consts[m.group(1)]); i+=m.end(); continue
        raise ValueError('cannot eval: '+expr[i:i+40])
    out=''
    for p in parts:
        if isinstance(p,list):
            for q in p: out+= evaluate(q[1],consts) if isinstance(q,tuple) else q
        else:
            out+= ''.join(evaluate(q[1],consts) if isinstance(q,tuple) else q for q in p) if not isinstance(p,str) else p
    return out
def lit(v):  # strlit 結果可能含插值
    return v
def args_of(s,start):
    # 從 '(' 之後讀到對應的 ')'，切出頂層的 label: value
    depth=1;i=start;cur='';items=[];instr=False
    while depth:
        if i>=len(s): raise ValueError('eof')
        c=s[i]
        if c in '#"' :
            j=i
            try:
                _,k=strlit(s,i); cur+=s[j:k]; i=k; continue
            except Exception: pass
        if c in '([': depth+=1
        elif c in ')]':
            depth-=1
            if depth==0: break
        if c==',' and depth==1: items.append(cur); cur=''
        else: cur+=c
        i+=1
    items.append(cur)
    d={}
    for it in items:
        m=re.match(r'\s*(?://[^\n]*\n\s*)*([A-Za-z]+):\s*(.*)$',it,re.S)
        if m: d[m.group(1)]=m.group(2).strip()
    return d
out=[];feeds={};gh=[];skipped=0;REASONS={};KEYS=set()
for f in sorted(glob.glob(R+'/*.swift')):
    s=open(f,encoding='utf-8').read()
    s=re.sub(r'(?m)^\s*//.*$','',s)
    consts={};RAWC={}
    for m in re.finditer(r'(?:static|private static|fileprivate static)\s+let\s+([A-Za-z_]\w*)\s*(?::\s*\w+)?\s*=\s*',s):
        i=m.end()
        try:
            if s[i] in '#"':
                v,_=strlit(s,i); consts[m.group(1)]=v
            else:
                end=s.index('\n',i); expr=s[i:end].strip()
                RAWC[m.group(1)]=expr
        except Exception: pass
    # 常值裡的插值也先算好
    for _ in range(3):
        for k,v in list(consts.items()):
            if isinstance(v,list):
                try: consts[k]=''.join(evaluate(q[1],consts) if isinstance(q,tuple) else q for q in v)
                except Exception: pass
    for _ in range(4):
        for k,e in list(RAWC.items()):
            if k in consts and isinstance(consts[k],str): continue
            try: consts[k]=evaluate(e,consts)
            except Exception: pass
    consts={k:v for k,v in consts.items() if isinstance(v,str)}
    for m in re.finditer(r'VendorProbeRecipe\(',s):
        try:
            a=args_of(s,m.end())
            if any(k in a for k in ('identities','track','hostRequirement','installedVersionPattern','buildLineage','requestHeaders')): raise ValueError('special')
            mode=a.get('mode','').lstrip('.')
            if mode not in ('responseBody','redirectFilename','json'): raise ValueError('mode '+mode)
            ch=a.get('channel','.stable').lstrip('.')
            if ch!='stable': raise ValueError('channel')
            rec={'bundleID':evaluate(a['bundleID'],consts),'url':evaluate(a['url'],consts),'mode':mode,
                 'pattern':evaluate(a['versionPattern'],consts)}
            if 'followRedirects' in a: rec['followRedirects']=a['followRedirects']=='true'
            if 'downloadURL' in a and a['downloadURL']!='nil':
                try: rec['download']=evaluate(a['downloadURL'],consts)
                except Exception: pass
            if 'jsonPath' in a: rec['jsonPath']=evaluate(a['jsonPath'],consts)
            # 這兩個不能漏：選最高的版本，以及「查到的是建置編號」
            if a.get('selectHighest')=='true': rec['highest']=True
            if 'minimumSystemVersionPattern' in a: rec['minSystem']=evaluate(a['minimumSystemVersionPattern'],consts)
            if a.get('versionIsBuild')=='true':
                rec['build']=True
                if 'displayVersionPattern' in a:
                    try: rec['display']=evaluate(a['displayVersionPattern'],consts)
                    except Exception: pass
            KEYS.update(a)
            re.compile(rec['pattern'].replace('(?<','(?P<'))
            rec['family']=os.path.basename(f)[:-6]
            out.append(rec)
        except Exception as e:
            skipped+=1; REASONS.setdefault(str(e)[:30],[]).append(os.path.basename(f))
    for m in re.finditer(r'sparkleFeeds:\s*\[',s):
        body=s[m.end():s.index(']',m.end())] if ']' in s[m.end():] else ''
        for mm in re.finditer(r'(\w+|"[^"]+")\s*:\s*URL\(string:\s*"([^"]+)"\)!',body):
            k=mm.group(1).strip('"'); k=consts.get(k,k)
            feeds[k]=mm.group(2)
    for m in re.finditer(r'GitHubReleaseRule\(',s):
        try:
            a=args_of(s,m.end())
            if 'usePrereleases' in a and a['usePrereleases']=='true': continue
            if set(a)-{'bundleID','owner','repo','assetPattern','tagPattern','channel'}: continue
            gh.append({'bundleID':evaluate(a['bundleID'],consts),'owner':evaluate(a['owner'],consts),'repo':evaluate(a['repo'],consts),
                       **({'tagPattern':evaluate(a['tagPattern'],consts)} if 'tagPattern' in a else {})})
        except Exception: pass
json.dump({'source':'https://github.com/jizhi0v0/duo-updater (MIT License, Copyright (c) 2026 jizhi0v0)',
           'probes':out,'sparkleFeeds':feeds,'github':gh},open(sys.argv[2],'w'),ensure_ascii=False,indent=1)
[print(len(v),k,v[:4]) for k,v in sorted(REASONS.items(),key=lambda x:-len(x[1]))]
print('fields',sorted(KEYS))
print('probes',len(out),'skipped',skipped,'feeds',len(feeds),'github',len(gh))
