// Full search of every circuit that can be built from a level's toolbar with fan-out.
// Reports circuits that pass every shown row yet are wrong on some other input.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#define W 4
typedef struct { uint64_t w[W]; } M;
static M FULL, SHOWN;
static inline M and_(M a,M b){M r;for(int i=0;i<W;i++)r.w[i]=a.w[i]&b.w[i];return r;}
static inline M or_(M a,M b){M r;for(int i=0;i<W;i++)r.w[i]=a.w[i]|b.w[i];return r;}
static inline M xor_(M a,M b){M r;for(int i=0;i<W;i++)r.w[i]=a.w[i]^b.w[i];return r;}
static inline M not_(M a){M r;for(int i=0;i<W;i++)r.w[i]=~a.w[i]&FULL.w[i];return r;}
static inline int eq(M a,M b){for(int i=0;i<W;i++)if(a.w[i]!=b.w[i])return 0;return 1;}
enum {NOT,AND,OR,XOR,NAND,NOR,HA,ADD};
static const char*NAMES[]={"not","and","or","xor","nand","nor","ha","add"};
static int NIN[]={1,2,2,2,2,2,2,3}, NOUT[]={1,1,1,1,1,1,2,2};
int nin, nrows, ngoal, nparts, parts[16];
M goal[8];
M sig[64]; int nsig; int prov_part[64], prov_port[64];
int order[16], used[16], ins[16][3];
int match[8], wrong[8];
unsigned long long hist[256];
unsigned long long nodes=0, passing=0, tricks=0, smaller_pass=0; int printed=0;
int maxk; int getenv_prune=0;
static void add_sig(M s,int part,int port){
  sig[nsig]=s; prov_part[nsig]=part; prov_port[nsig]=port; nsig++;
  M ss=and_(s,SHOWN);
  for(int g=0;g<ngoal;g++) if(eq(ss,and_(goal[g],SHOWN))){ match[g]++; if(!eq(s,goal[g])) wrong[g]++; }
}
static void pop_sig(void){
  nsig--; M s=sig[nsig]; M ss=and_(s,SHOWN);
  for(int g=0;g<ngoal;g++) if(eq(ss,and_(goal[g],SHOWN))){ match[g]--; if(!eq(s,goal[g])) wrong[g]--; }
}
static void report(int depth){
  int all=1, w=0; for(int g=0;g<ngoal;g++){ if(!match[g]) all=0; if(wrong[g]) w=1; }
  if(!all) return;
  passing++;
  if(depth<nparts) smaller_pass++;
  if(w){ tricks++; if(tricks>3000){printf("TRICKS (capped) 3001\n");exit(0);}
    for(int i=0;i<nsig;i++){ M ss=and_(sig[i],SHOWN); for(int g=0;g<ngoal;g++) if(eq(ss,and_(goal[g],SHOWN)) && !eq(sig[i],goal[g])){ M d=xor_(sig[i],goal[g]); for(int r=0;r<nrows;r++) if(d.w[r/64]>>(r%64)&1) hist[r]++; } } }
  if((w||depth<nparts) && printed<6){ printed++;
    printf("  %s with %d parts:", w?"TRICK":"SMALLER", depth);
    for(int i=0;i<depth;i++){ printf(" %s(",NAMES[order[i]]); for(int k=0;k<NIN[order[i]];k++){int s=ins[i][k]; if(prov_part[s]<0)printf("in%d ",prov_port[s]); else printf("p%d.%d ",prov_part[s],prov_port[s]);} printf(")"); }
    printf("\n"); }
}
static void rec(int depth){
  nodes++;
  if(depth>0) report(depth);
  if(depth==maxk) return;
  if(getenv_prune){int um=0;for(int g=0;g<ngoal;g++)if(!match[g])um++; if(um>2*(nparts-depth))return;}
  int seen[8]={0};
  for(int i=0;i<nparts;i++){
    if(used[i]||seen[parts[i]]) continue;
    seen[parts[i]]=1; used[i]=1; int t=parts[i]; order[depth]=t;
    int n=NIN[t]; int idx[3]={0,0,0};
    // canonical: a part of the same type as the previous one must not take lexicographically smaller inputs only if independent; skip (kept simple)
    while(1){
      for(int k=0;k<n;k++) ins[depth][k]=idx[k];
      M a=sig[idx[0]], b=n>1?sig[idx[1]]:a, c=n>2?sig[idx[2]]:a;
      int base=nsig;
      switch(t){
        case NOT: add_sig(not_(a),depth,0);break;
        case AND: add_sig(and_(a,b),depth,0);break;
        case OR: add_sig(or_(a,b),depth,0);break;
        case XOR: add_sig(xor_(a,b),depth,0);break;
        case NAND: add_sig(not_(and_(a,b)),depth,0);break;
        case NOR: add_sig(not_(or_(a,b)),depth,0);break;
        case HA: add_sig(and_(a,b),depth,0); add_sig(xor_(a,b),depth,1);break;
        case ADD: add_sig(or_(and_(a,b),and_(c,xor_(a,b))),depth,0); add_sig(xor_(xor_(a,b),c),depth,1);break;
      }
      rec(depth+1);
      while(nsig>base) pop_sig();
      int k=n-1; while(k>=0&&idx[k]==base-1)k--;
      if(k<0)break; idx[k]++; for(int q=k+1;q<n;q++)idx[q]=idx[k];
    }
    used[i]=0;
  }
}
int main(int argc,char**argv){
  FILE*f=fopen(argv[1],"r"); char name[128];
  fscanf(f,"%127s %d %d %d",name,&nin,&ngoal,&nparts); nrows=1<<nin;
  for(int i=0;i<nparts;i++)fscanf(f,"%d",&parts[i]);
  memset(&FULL,0,sizeof FULL); memset(&SHOWN,0,sizeof SHOWN);
  for(int r=0;r<nrows;r++)FULL.w[r/64]|=1ULL<<(r%64);
  int ns; fscanf(f,"%d",&ns); for(int i=0;i<ns;i++){int r;fscanf(f,"%d",&r);SHOWN.w[r/64]|=1ULL<<(r%64);}
  for(int g=0;g<ngoal;g++){memset(&goal[g],0,sizeof(M)); for(int r=0;r<nrows;r++){int b;fscanf(f,"%1d",&b); if(b)goal[g].w[r/64]|=1ULL<<(r%64);}}
  getenv_prune=getenv("PRUNE")!=NULL; maxk=getenv("MAXK")?atoi(getenv("MAXK")):nparts; for(int i=2;i<argc;i++){ if(argv[i][0]=='='){memset(&SHOWN,0,sizeof SHOWN);continue;} int r=atoi(argv[i]);SHOWN.w[r/64]|=1ULL<<(r%64);}
  for(int j=0;j<nin;j++){M m;memset(&m,0,sizeof m);for(int r=0;r<nrows;r++)if((r>>(nin-1-j))&1)m.w[r/64]|=1ULL<<(r%64); add_sig(m,-1,j);}
  rec(0);
  printf("%s: toolbar %d parts, searched up to %d: circuits %llu, passing states %llu, passing with fewer than all parts %llu, TRICKS (pass shown rows, wrong elsewhere) %llu\n",name,nparts,maxk,nodes,passing,smaller_pass,tricks);
  if(tricks){ int idx[256]; for(int r=0;r<nrows;r++)idx[r]=r;
    for(int i=0;i<8&&i<nrows;i++){ int b=i; for(int r=i+1;r<nrows;r++) if(hist[idx[r]]>hist[idx[b]])b=r; int t=idx[i];idx[i]=idx[b];idx[b]=t; printf("  best row %d kills-count %llu\n",idx[i],hist[idx[i]]); } }
  return 0;
}
