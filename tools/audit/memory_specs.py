import json,glob,sys,os
T={"not":0,"and":1,"or":2,"xor":3,"nand":4,"nor":5,"dff":8}
root=sys.argv[1]; out=sys.argv[2]
for f in sorted(glob.glob(root+'/levels/memory/*.json')):
    d=json.load(open(f)); n=len(d['inputs']); ng=len(d['outputs'])
    bl=d['solution']['blocks']; ids=[b['id'] for b in bl]
    assert sorted(b['type'] for b in bl)==sorted(t for t,k in d['tools'].items() for _ in range(int(k))),f
    def s(a,p): return p if a=='src' else n+ids.index(a)
    ins={}; goal=[None]*ng
    for w in d['solution']['wires']:
        if w[2]=='goal': goal[w[3]]=s(w[0],w[1])
        else: ins[(w[2],w[3])]=s(w[0],w[1])
    name='memory_'+os.path.basename(f)[:-5]
    with open(out+'/'+name+'.mspec','w') as o:
        o.write("%s %d %d %d\n%s\n%d\n"%(name,n,ng,len(bl)," ".join(str(T[b['type']]) for b in bl),len(d['source'])))
        for r,g in zip(d['source'],d['goal']):
            r="".join(r) if isinstance(r,list) else r; g="".join(g) if isinstance(g,list) else g
            o.write(r+" "+g+"\n")
        for b in bl:
            k=1 if b['type'] in('not','dff') else 2
            o.write(" ".join(str(ins.get((b['id'],p),-1)) for p in range(k))+"\n")
        o.write(" ".join(map(str,goal))+"\n")
