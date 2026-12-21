import json,re,sys,urllib.request,concurrent.futures as cf
d=json.load(open(sys.argv[1]))
class NoRedir(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,*a,**k): return None
def run(p):
    pat=re.compile(p['pattern'].replace('(?<','(?P<'))
    try:
        if p['mode']=='redirectFilename':
            if p.get('followRedirects',True):
                r=urllib.request.urlopen(urllib.request.Request(p['url'],method='HEAD',headers={'User-Agent':'Stackvane'}),timeout=20); text=r.geturl()
            else:
                o=urllib.request.build_opener(NoRedir)
                try: r=o.open(urllib.request.Request(p['url'],headers={'User-Agent':'Stackvane'}),timeout=20); text=r.headers.get('Location','')
                except urllib.error.HTTPError as e: text=e.headers.get('Location','')
            text=urllib.parse.unquote(text)
        else:
            r=urllib.request.urlopen(urllib.request.Request(p['url'],headers={'User-Agent':'Stackvane'}),timeout=20); text=r.read(3_000_000).decode('utf-8','replace')
        m=pat.search(text)
        return p['bundleID'], (m.group(1) if m else None), None
    except Exception as e: return p['bundleID'],None,str(e)[:60]
ok=0;bad=[]
with cf.ThreadPoolExecutor(16) as ex:
    for b,v,e in ex.map(run,d['probes']):
        if v: ok+=1
        else: bad.append((b,e))
print('ok',ok,'of',len(d['probes'])); [print(' ',b,e) for b,e in bad[:40]]
for b,v,e in map(run,[p for p in d['probes'] if p['bundleID'] in('com.tencent.xinWeChat','com.tencent.qq')]): print(b,v,e)
