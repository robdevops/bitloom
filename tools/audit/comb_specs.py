import json,glob,sys,os
T={"not":0,"and":1,"or":2,"xor":3,"nand":4,"nor":5,"ha":6,"add":7}
def ev(t,v):
    a=v[0]; b=v[1] if len(v)>1 else 0; c=v[2] if len(v)>2 else 0
    return {"not":lambda:[1-a],"and":lambda:[a&b],"or":lambda:[a|b],"xor":lambda:[a^b],"nand":lambda:[1-(a&b)],"nor":lambda:[1-(a|b)],
            "ha":lambda:[a&b,a^b],"add":lambda:[(a&b)|(c&(a^b)),a^b^c]}[t]()
root=sys.argv[1]; out=sys.argv[2]
for f in sorted(glob.glob(root+'/levels/gates/*.json')+glob.glob(root+'/levels/mill/*.json')):
    d=json.load(open(f)); n=len(d['inputs']); ng=len(d['outputs'])
    blocks={b['id']:b['type'] for b in d['solution']['blocks']}
    wires=d['solution']['wires']
    def run(inp):
        val={}
        for j in range(n): val[('src',j)]=inp[j]
        done=set()
        while len(done)<len(blocks):
            for bid,t in blocks.items():
                if bid in done: continue
                need=[None]*{"not":1,"ha":2,"add":3}.get(t,2)
                for w in wires:
                    if w[2]==bid and (w[0],w[1]) in val: need[w[3]]=val[(w[0],w[1])]
                if None in need: continue
                for p,o in enumerate(ev(t,need)): val[(bid,p)]=o
                done.add(bid)
        res=[None]*ng
        for w in wires:
            if w[2]=='goal': res[w[3]]=val[(w[0],w[1])]
        return res
    full=[run([(r>>(n-1-j))&1 for j in range(n)]) for r in range(1<<n)]
    shown=[]
    for row,g in zip(d['source'],d['goal']):
        row=[int(x) for x in (row if isinstance(row,list) else [row])]; g=[int(x) for x in (g if isinstance(g,list) else [g])]
        r=0
        for x in row: r=r*2+x
        assert full[r]==g,(f,row,g,full[r])
        shown.append(r)
    parts=[T[t] for t,k in d['tools'].items() for _ in range(int(k))]
    name=os.path.basename(os.path.dirname(f))+'_'+os.path.basename(f)[:-5]
    with open(out+'/'+name+'.spec','w') as o:
        o.write("%s %d %d %d\n%s\n%d %s\n"%(name,n,ng,len(parts)," ".join(map(str,parts)),len(set(shown))," ".join(map(str,sorted(set(shown))))))
        for g in range(ng): o.write("".join(str(full[r][g]) for r in range(1<<n))+"\n")
    print(name,'rows shown',len(set(shown)),'of',1<<n)
