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
