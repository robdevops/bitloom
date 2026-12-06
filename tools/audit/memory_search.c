// Every Memory circuit that can be built from a level's toolbar (fan-out, loops, unwired inputs),
// simulated with a port of SeqSolver. Reports circuits that pass the shown ticks but differ
// from the reference answer on other input sequences.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define DFF 8
int nin, ngoal, np, type[8], nticks, src_rows[64][4], goal_rows[64][4];
int NINP(int t){return (t==0||t==DFF)?1:2;}
typedef struct { int in[8][2]; int goal[4]; } C;
C ref;
int order[8], norder;
static void build_order(const C*c){
  int seen[8]={0}; int roots[16], nr=0; norder=0;
  // iterative DFS replaced by recursion helper
  int stack_id[64];
  roots[nr++]=-1; // GOAL
  for(int n=0;n<nr;n++){
    // recursive visit
    int id=roots[n];
    // manual recursion
    struct F{int id,p;} st[32]; int sp=0; st[sp].id=id; st[sp].p=0; sp++;
    while(sp>0){
      struct F*f=&st[sp-1];
      int nn = f->id==-1? ngoal : NINP(type[f->id]);
      if(f->p>=nn){ sp--; if(sp>0) order[norder++]=f->id; continue; }
      int s = f->id==-1? c->goal[f->p] : c->in[f->id][f->p];
      f->p++;
      if(s<nin) continue; // unwired (-1) or SRC
      int from=s-nin;
      if(seen[from]) continue;
      seen[from]=1;
      if(type[from]==DFF){ roots[nr++]=from; continue; }
      st[sp].id=from; st[sp].p=0; sp++;
    }
  }
  for(int i=0;i<np;i++) if(!seen[i]&&type[i]!=DFF) order[norder++]=i;
  (void)stack_id;
}
// runs a sequence; out[t][g]; returns 0 if unstable
static int run(const C*c,int T,int rows[][4],int out[][4],int goalcmp[][4]){
  int bits[16]; memset(bits,0,sizeof bits); int stored[8]={0};
  for(int t=0;t<T;t++){
    for(int k=0;k<nin;k++) bits[k]=rows[t][k];
    for(int i=0;i<np;i++) if(type[i]==DFF) bits[nin+i]=stored[i];
    int unstable=1;
    for(int pass=0;pass<64;pass++){
      int changed=0;
      for(int o=0;o<norder;o++){
        int id=order[o]; int a=c->in[id][0]<0?0:bits[c->in[id][0]]; int b=0;
        if(type[id]!=0) b=c->in[id][1]<0?0:bits[c->in[id][1]];
        int v;
        switch(type[id]){case 0:v=1-a;break;case 1:v=a&b;break;case 2:v=a|b;break;case 3:v=a^b;break;case 4:v=1-(a&b);break;default:v=1-(a|b);}
        if(bits[nin+id]!=v){bits[nin+id]=v;changed=1;}
      }
      if(!changed){unstable=0;break;}
    }
    if(unstable) return 0;
    for(int g=0;g<ngoal;g++){ int v=c->goal[g]<0?0:bits[c->goal[g]]; if(out) out[t][g]=v; if(goalcmp&&goalcmp[t][g]!=v) return 0; }
    for(int i=0;i<np;i++) if(type[i]==DFF) stored[i]=c->in[i][0]<0?0:bits[c->in[i][0]];
  }
  return 1;
}
#define NSEQ 400
#define SL 24
int seqs[NSEQ][SL][4], truth[NSEQ][SL][4];
unsigned long long total=0, pass=0, tricks=0; int printed=0;
C cur; int slots[16][2], nslots;
static void pr(const C*c,const char*tag){
  printf("  %s:",tag);
  for(int i=0;i<np;i++){ printf(" p%d[t%d](",i,type[i]); for(int k=0;k<NINP(type[i]);k++){int s=c->in[i][k]; if(s<0)printf("- "); else if(s<nin)printf("in%d ",s); else printf("p%d ",s-nin);} printf(")"); }
  printf(" goal:"); for(int g=0;g<ngoal;g++){int s=c->goal[g]; if(s<nin)printf("in%d ",s); else printf("p%d ",s-nin);} printf("\n");
}
static void leaf(void){
  total++;
  build_order(&cur);
  if(!run(&cur,nticks,src_rows,NULL,goal_rows)) return;
  pass++; if(getenv("ALL")) pr(&cur,"PASS");
  int bad=0;
  for(int s=0;s<NSEQ&&!bad;s++) if(!run(&cur,SL,seqs[s],NULL,truth[s])) bad=1;
  if(bad){ tricks++; if(printed<8){printed++; pr(&cur,"TRICK");} }
}
static void goals(int g){
  if(g==ngoal){leaf();return;}
  for(int s=0;s<nin+np;s++){cur.goal[g]=s;goals(g+1);}
}
static void fill(int s){
  if(s==nslots){goals(0);return;}
  int i=slots[s][0],k=slots[s][1];
  int lo = k>0? cur.in[i][0] : -1;
  for(int c=lo;c<nin+np;c++){cur.in[i][k]=c;fill(s+1);}
}
int main(int argc,char**argv){
  FILE*f=fopen(argv[1],"r"); char name[128];
  if(fscanf(f,"%127s %d %d %d",name,&nin,&ngoal,&np)!=4) return 1;
  for(int i=0;i<np;i++) if(fscanf(f,"%d",&type[i])!=1) return 1;
  if(fscanf(f,"%d",&nticks)!=1) return 1;
  for(int t=0;t<nticks;t++){ for(int k=0;k<nin;k++) if(fscanf(f,"%1d",&src_rows[t][k])!=1) return 1; for(int g=0;g<ngoal;g++) if(fscanf(f,"%1d",&goal_rows[t][g])!=1) return 1; }
  for(int i=0;i<np;i++) for(int k=0;k<NINP(type[i]);k++) if(fscanf(f,"%d",&ref.in[i][k])!=1) return 1;
  for(int g=0;g<ngoal;g++) if(fscanf(f,"%d",&ref.goal[g])!=1) return 1;
  for(int a=2;a<argc;a++){ // extra ticks appended: each arg a string of input bits per tick e.g. 10
    for(int k=0;k<nin;k++) src_rows[nticks][k]=argv[a][k]-'0'; nticks++; }
  build_order(&ref);
  int out[64][4];
  if(argc>2){ run(&ref,nticks,src_rows,out,NULL); for(int t=0;t<nticks;t++)for(int g=0;g<ngoal;g++)goal_rows[t][g]=out[t][g]; }
  if(!run(&ref,nticks,src_rows,NULL,goal_rows)){printf("%s: REFERENCE FAILS SHOWN ROWS\n",name);return 1;}
  unsigned x=12345;
  for(int s=0;s<NSEQ;s++){ int dens = s%4; for(int t=0;t<SL;t++)for(int k=0;k<nin;k++){x=x*1103515245u+12345u; int r=(x>>16)&7; seqs[s][t][k]= dens==0? (r<4) : dens==1? (r<2) : dens==2? (r<6) : (r<1);} 
    if(!run(&ref,SL,seqs[s],truth[s],NULL)){printf("ref unstable on a test sequence\n");} }
  nslots=0; for(int i=0;i<np;i++)for(int k=0;k<NINP(type[i]);k++){slots[nslots][0]=i;slots[nslots][1]=k;nslots++;}
  fill(0);
  printf("%s: %d parts, circuits %llu, pass the shown ticks %llu, of those WRONG on other sequences %llu\n",name,np,total,pass,tricks);
  return 0;
}
