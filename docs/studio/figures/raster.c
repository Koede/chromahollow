/* A small z-buffer rasterizer for the figure renderer (geom.py builds it with cc on first use).
   Screen space: x right, y down, z toward the viewer. Everything a look needs is written out per
   pixel: depth, material, part, normal, tone shift and the two surface coordinates. */
#include <math.h>
#define MN(a,b) ((a)<(b)?(a):(b))
#define MX(a,b) ((a)>(b)?(a):(b))
void raster(int W,int H,int nt,const int*tri,const float*v,const float*n,const float*at,
            const int*mat,const int*part,float*Z,int*M,int*P,float*N,float*A){
  for(int t=0;t<nt;t++){
    const int i=tri[t*3],j=tri[t*3+1],k=tri[t*3+2];
    const float ax=v[i*3],ay=v[i*3+1],az=v[i*3+2],bx=v[j*3],by=v[j*3+1],bz=v[j*3+2],cx=v[k*3],cy=v[k*3+1],cz=v[k*3+2];
    const float ar=(bx-ax)*(cy-ay)-(by-ay)*(cx-ax);
    if(fabsf(ar)<1e-9f)continue;
    int x0=(int)MX(0,floorf(MN(ax,MN(bx,cx))-.5f)),x1=(int)MN(W-1,ceilf(MX(ax,MX(bx,cx)))),
        y0=(int)MX(0,floorf(MN(ay,MN(by,cy))-.5f)),y1=(int)MN(H-1,ceilf(MX(ay,MX(by,cy))));
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
      const float px=x+.5f,py=y+.5f;
      const float w1=((px-ax)*(cy-ay)-(py-ay)*(cx-ax))/ar,w2=((bx-ax)*(py-ay)-(by-ay)*(px-ax))/ar,w0=1-w1-w2;
      if(w0<-1e-5f||w1<-1e-5f||w2<-1e-5f)continue;
      const float z=w0*az+w1*bz+w2*cz;const int q=y*W+x;
      if(z<=Z[q])continue;
      Z[q]=z;
      if(!M)continue;
      M[q]=mat[t];P[q]=part[t];
      float nx=w0*n[i*3]+w1*n[j*3]+w2*n[k*3],ny=w0*n[i*3+1]+w1*n[j*3+1]+w2*n[k*3+1],nz=w0*n[i*3+2]+w1*n[j*3+2]+w2*n[k*3+2];
      const float l=sqrtf(nx*nx+ny*ny+nz*nz)+1e-9f,s=nz<0?-1/l:1/l; /* cloth is seen from both sides */
      N[q*3]=nx*s;N[q*3+1]=ny*s;N[q*3+2]=nz*s;
      for(int a=0;a<3;a++)A[q*3+a]=w0*at[i*3+a]+w1*at[j*3+a]+w2*at[k*3+a];
    }
  }
}

/* Brush strokes laid one after another. Each: x, y, angle, half length, half width, r, g, b, which part it
   may lie on (0: any), a number of its own. C is the picture, T how thick the paint lies, K where paint is. */
static float hs(float a,float b){float v=sinf(a*12.9898f+b*78.233f)*43758.5453f;return v-floorf(v);}
void strokes(int W,int H,int n,const float*s,const int*part,float*C,float*T,float*K,float dry){
  for(int i=0;i<n;i++,s+=10){
    const float ca=cosf(s[2]),sa=sinf(s[2]),L=s[3],R=s[4],id=s[9];
    const float ex=fabsf(ca)*L+fabsf(sa)*R+1,ey=fabsf(sa)*L+fabsf(ca)*R+1;
    const int x0=(int)MX(0,s[0]-ex),x1=(int)MN(W-1,s[0]+ex),y0=(int)MX(0,s[1]-ey),y1=(int)MN(H-1,s[1]+ey),p=(int)s[8];
    const int knife=dry<0;                       /* a palette knife: one flat slab of paint with a raised lip */
    const int lanes=knife?2:(int)MX(3,MN(14,R*1.1f));
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
      const int q=y*W+x;
      if(p&&part[q]!=p)continue;
      const float dx=x+.5f-s[0],dy=y+.5f-s[1];
      const float a=(dx*ca+dy*sa)/L;float b=(-dx*sa+dy*ca)/R+.18f*a*a*(hs(id,5)-.5f)*2;
      if(fabsf(a)>=1||fabsf(b)>=1)continue;
      const float l=floorf((b*.5f+.5f)*lanes),h1=hs(l,id),h2=hs(l,id+3.3f);
      const float end=knife?1-.10f*h1:a>0?1-.45f*h1:1-.18f*h2;
      float al=MN(1,(end-fabsf(a))*L*.6f)*MN(1,(1-fabsf(b))*R*1.2f);
      if(al<=0)continue;
      if(a>0&&dry>0)al*=1-dry*MN(1,MX(0,a*1.4f-h2*.9f));
      const float t=1+(h1-.5f)*(knife?.05f:.16f);
      for(int c=0;c<3;c++)C[q*3+c]+=(s[5+c]*t-C[q*3+c])*al;
      const float ridge=knife?.4f+1.5f*MX(0,b-.72f)*3+1.0f*MX(0,a-.8f)*4:.45f+.55f*h2+.5f*MX(0,fabsf(b)-.7f)*3+.3f*MX(0,a);
      T[q]+=(T[q]*.35f+ridge-T[q])*al;
      K[q]+=(1-K[q])*al;
    }
  }
}
