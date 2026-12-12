#pragma once
// One continuous translucent skin is extracted from a soft union of the
// metacarpal mass, the wrist and five variable-radius digits. No model files.
namespace hand {
struct Node {V c;float r;};
using Curve=std::array<Node,7>;
const Curve fingers[5]={
    // The index pad's leading edge is directly below the glove's contact point.
    {{{{25,-3.74f,3.34f},3.78f},{{20.6f,-3.43f,2.79f},2.77f},{{15.f,-2.53f,2.19f},2.28f},
      {{12.1f,-2.47f,1.97f},2.29f},{{8.36f,-2.42f,1.57f},1.96f},{{5.08f,-2.11f,.67f},1.887f},{{1.92f,-1.79f,-.154f},2.26f}}},
    {{{{25,-3.58f,-2.47f},3.84f},{{18.6f,-3.f,-3.45f},2.98f},{{12.21f,-2.8f,-4.91f},2.49f},
      {{9,-2.58f,-5.63f},2.4f},{{4.03f,-2.71f,-6.53f},1.95f},{{.17f,-2.29f,-7.03f},1.79f},{{-2.82f,-1.77f,-7.18f},2.27f}}},
    {{{{25.9f,-3.52f,-8},3.36f},{{20.31f,-3.21f,-9.37f},2.81f},{{15.33f,-2.96f,-11.83f},2.24f},
      {{12.43f,-2.7f,-13.34f},2.09f},{{8.42f,-2.31f,-14.89f},1.85f},{{5.59f,-2.3f,-15.38f},1.64f},{{2.89f,-1.86f,-15.91f},2.1f}}},
    {{{{28.44f,-3.86f,-12.11f},3.03f},{{24.68f,-2.97f,-14.66f},2.37f},{{21.44f,-2.46f,-16.68f},1.96f},
      {{19.14f,-2.34f,-18.24f},1.86f},{{16.21f,-2.f,-19.73f},1.68f},{{14.06f,-1.78f,-20.49f},1.46f},{{11.93f,-1.66f,-20.87f},1.83f}}},
    {{{{36.13f,-4.64f,2.23f},5.02f},{{32.61f,-3.53f,6.97f},4.42f},{{28.11f,-3.26f,10.31f},3.52f},
      {{24.52f,-2.53f,12.22f},2.86f},{{21.7f,-2.4f,13.37f},2.38f},{{18.63f,-2.22f,14.1f},2.f},{{15.89f,-1.94f,14.51f},2.43f}}}
};
float smoothUnion(float a,float b,float k){
    float h=std::max(k-fabsf(a-b),0.f);return std::min(a,b)-h*h*.25f/k;
}
float field(V p){
    auto oval=[&](V c,V r){V a=(p-c)/r;return (len(a)-1.f)*std::min({r.x,r.y,r.z});};
    float core=oval(V{31.4f,-4.91f,-3.64f},V{14.13f,4.21f,11.47f});
    core=smoothUnion(core,oval(V{24.91f,-4.03f,-3.93f},V{7.98f,3.27f,11.52f}),2.31f);
    core=smoothUnion(core,oval(V{35.21f,-4.01f,2.73f},V{8.34f,3.72f,5.26f}),2.37f);
    float wrist=sat((p.x-41)/47.f);
    V a=V{std::max(0.f,36-p.x)*.87f,(p.y+5.47f+6.41f*wrist)*1.31f,p.z+3.51f-2.6f*sinf(wrist*3.9f)};
    core=smoothUnion(core,len(a)-6.19f-wrist*3.7f,2.34f);
    if(p.x<45.f){
        for(auto& finger:fingers){
            float d=1000;
            for(int i=1;i<7;i++){
                V v=finger[i].c-finger[i-1].c,r=p-finger[i-1].c;
                float u=sat(dot(r,v)/dot(v,v));
                V diff=r-u*v;
                diff.y*=1.21f;
                float dist=len(diff)-mixLinear(finger[i-1].r,finger[i].r,u);
                d=smoothUnion(d,dist,.324f);
            }
            core=smoothUnion(core,d,.47f+ease(12,26,p.x)*2.14f);
        }
    }
    return core;
}
// Surface nets, one vertex per crossed cell, one quad per crossed lattice edge.
void skin(){
    constexpr float step=.224f;
    constexpr int W=473,H=124,D=207;
    constexpr int Xs=1,Ys=W,Zs=W*H;
    const V origin={-8.f,-23.f,-26};
    std::vector<float> dist(W*H*D);
    std::vector<int> id(W*H*D,-1);
    const int strides[3]={Xs,Ys,Zs},sh[8]={0,1,W,W+1,Zs,Zs+1,Zs+W,Zs+W+1};
    const V corners[8]={O,X,Y,X+Y,Z,Z+X,Y+Z,X+Y+Z};
    for(int k=0;k<D;k++)for(int j=0;j<H;j++)for(int i=0;i<W;i++){
        int pos=k*Zs+j*Ys+i;V r=origin+step*V{float(i),float(j),float(k)};
        dist[pos]=field(r);
    }
    for(int k=1;k<D-2;k++)for(int j=1;j<H-2;j++)for(int i=1;i<W-2;i++){
        int h=k*Zs+j*Ys+i;
        int mask=0;
        for(int c=0;c<8;c++)mask|=int(dist[h+sh[c]]<0)<<c;
        if(!mask||mask==255)continue;
        V sum=O,n=O;float cnt=0;
        for(int c=0;c<8;c++){
            int a=h+sh[c];float d=dist[a];
            for(int dir=0;dir<3;dir++){
                if(c&(1<<dir))continue;
                int b=a+strides[dir];
                if((dist[b]<0)==(d<0))continue;
                float t=d/(d-dist[b]);
                sum+=mixLinear(corners[c],corners[c+(1<<dir)],t);
                cnt++;
                for(int w=0;w<3;w++){
                    int s=strides[w];n[w]+=mixLinear(dist[a+s]-dist[a-s],dist[b+s]-dist[b-s],t);
                }
            }
        }
        V r=origin+(V{float(i),float(j),float(k)}+sum/cnt)*step;
        n=norm(n);
        int v=point(r,n,PALM,1,{r.x,r.z});
        id[h]=v;
        for(int a=0;a<3;a++){
            if((dist[h]<0)==(dist[h+strides[a]]<0))continue;
            int u=strides[(a+1)%3],w=strides[(a+2)%3];
            int b=id[h-u],c=id[h-u-w],d=id[h-w];
            if(std::min({b,c,d})<0)continue;
            if(dist[h]<0)quad(v,b,c,d);else quad(v,d,c,b);
        }
    }
}
Node curve(int i,float u){
    float t=sat(u)*6;
    int x=std::min(int(t),5);float a=t-x;
    auto &f=fingers[i];
    V v=f[x].c,w=f[x+1].c;
    V d=(w-f[std::max(0,x-1)].c)/6.f,e=(f[std::min(6,x+2)].c-v)/6.f;
    return {cubic(v,v+d,w-e,w,a),mixLinear(f[x].r,f[x+1].r,a)};
}
void network(int i){
    channel=i+1;
    Node start=curve(i,0),end=curve(i,1);
    V root={36,-4.73f,-3.36f};
    auto path=[&](float t){
        if(t<.4f){
            float u=t/.4f;
            return cubic(root+V{34,-3,1},V{45,-6.2f,-1.15f},start.c+V{6,0,0},start.c,u);
        }
        return curve(i,(t-.4f)/.6f).c;
    };
    // Vessels split into smaller capillaries around the finger pads.
    for(int j=0;j<13;j++){
        float phase=T*rnd(),radius=rnd(.068f,.88f);
        float freq=rnd(6.1f,16.77f),sign=rnd()<.5f?1:-1;
        auto conduit=[&](float t){
            float a=phase+freq*t+1.24f*sinf(8*t+phase);
            float u=sat((t-.4f)/.6f);
            float r=curve(i,u).r*radius*(1-.26f*ease(.7f,1.f,u));
            float b=.071f*sinf(41*t+phase)*r;
            return path(t)+V{.25f*sinf(a*2),.66f*r*cosf(a)+b,r*sinf(a)+.62f*b};
        };
        float width=j==0?.184f:rnd(.013f,.074f);
        float strength=j==0?.88f:rnd(.17f,.71f);
        strand(140,6,conduit,[&](float v){return width*(1.26f-.79f*v);},VESSEL,strength);
        for(int k=0;k<12;k++){
            float a=rnd(.24f,.96f),q=rnd(.037f,.218f);
            V offset=randV()*V{1.2f,.64f,1.16f};
            auto sprout=[&](float u){
                float x=std::min(1.f,a+q*u);
                return mixLinear(conduit(x),path(x)+offset*sin(Pi*u*.77f),u);
            };
            strand(14,4,sprout,[&](float u){return width*.58f*(1.12f-u);},VESSEL,.68f*strength);
        }
        for(int k=0;k<16;k++){
            float u=rnd(.26f,1);
            float radius=rnd(.032f,.101f);
            ball(conduit(u),radius,PORE,7,rnd(.19f,1.12f));
        }
    }
    // Fine elliptical whorls underneath the translucent surface.
    for(int k=0;k<6;k++){
        float d=.134f+.115f*k;
        strand(100,6,[&](float t){
            float angle=t*T;
            V v=V{cosf(angle),0,sinf(angle)};
            return end.c+end.r*(v*d+Y*(.709f*sqrtf(1-d*d)+.029f*sinf(3*angle+d*6)));
        },[&](float t){return .014f+.009f*sq(sinf(t*Pi));},PAPILLA,.44f/(.79f+d));
    }
    orb(end.c,V{1,.59f,.826f}*end.r*.62f,PAD,46,.537f);
    // Repeated rows of tiny emitters under the edges of the web.
    for(int side:{-1,1})for(int j=0;j<66;j++){
        float t=(j+.24f)/66;
        Node p=curve(i,t);
        V dir=norm(curve(i,sat(t+.004f)).c-curve(i,sat(t-.004f)).c);
        V off=norm(cross(dir,Y));
        V c=p.c+p.r*(off*.84f*float(side)+Y*.194f);
        float radius=rnd(.046f,.134f);
        ball(c,radius,PORE,7,rnd(.18f,.82f));
    }
}
void build(){
    seed=850;channel=0;
    skin();
    for(int i=0;i<5;i++)network(i);
    channel=0;
    for(int j=0;j<640;j++){
        float d=rnd(0,T),r=sqrtf(rnd());
        V p=V{31.f+12*r*sinf(d),rnd(-6.f,-2.f),-3.87f+9.2f*r*cosf(d)};
        float radius=rnd(.035f,.121f);
        ball(p,radius,PORE,7,rnd(.21f,.87f));
    }
}
}
