#pragma once
// 长夜号 · longitudinal coordinates follow the keel, fore to aft.
// V is windfilm::Vec3. The renderer provides tri(position × 3, normal × 3, material, tint).
#include <cmath>
#include <algorithm>
#include <cstdint>
#include <initializer_list>
#include "vec.hpp"
namespace longnight {
const V X={1,0,0}, Y={0,1,0}, Z={0,0,1};
constexpr float tau=6.28318530718f;
static uint32_t state;
inline float rnd(){ state=1664525u*state+1013904223u; return float(state>>8)/16777216.f; }
inline float dist(V a){return windfilm::length(a);}
inline V unit(V a){return windfilm::normalized(a);}
inline V ring(float a){return X*cosf(a)+Y*sinf(a);}
inline V blend(V a,V b,float t){return a+(b-a)*t;}
inline void face(V a,V b,V c,V d,V normal,int m,float f=1){
    V n=unit(windfilm::crossProduct(c-a,d-b));
    if(windfilm::inner(n,normal)<0){ n=-n; std::swap(b,d); }
    tri(a,b,c,n,n,n,m,f); tri(c,d,a,n,n,n,m,f);
}
inline void slab(V a,V b,V c,V d,V up,float h,int m,float f=1,int edge=-1){
    V t=up*h;
    face(a+t,b+t,c+t,d+t,up,m,f);
    if(edge<0) edge=m;
    face(a,b,b+t,a+t,a-d,edge,f*.91f);
    face(b,c,c+t,b+t,b-a,edge,f*.93f);
    face(c,d,d+t,c+t,c-b,edge,f*.91f);
    face(d,a,a+t,d+t,d-c,edge,f*.93f);
}
inline void box(V p,V s,int m,float f=1,V x=X,V y=Y,V z=Z){
    x*=s.x*.5f; y*=s.y*.5f; z*=s.z*.5f;
    V a=p-x-y-z,b=p+x-y-z,c=p+x-y+z,d=p-x-y+z;
    slab(a,b,c,d,y,2,m,f);
    face(a,b,c,d,-y,m,f);
}
// Closed tubing, with independently adjustable radii and smooth side normals.
inline void tube(V a,V b,float r,int m,int N=8,float f=1,float endR=-1){
    V k=unit(b-a),i=unit(windfilm::crossProduct(k,fabsf(k.y)>.9f?Z:Y)),j=windfilm::crossProduct(k,i);
    if(endR<0)endR=r;
    V u=i, slope=k*((r-endR)/dist(b-a));
    for(int s=1;s<=N;s++){
        float theta=tau*s/N;
        V v=i*cosf(theta)+j*sinf(theta);
        V A=a+u*r,B=a+v*r,C=b+v*endR,D=b+u*endR;
        V nu=unit(u+slope),nv=unit(v+slope);
        tri(A,B,C,nu,nv,nv,m,f); tri(C,D,A,nv,nu,nu,m,f);
        tri(a,B,A,-k,-k,-k,m,f); tri(b,D,C,k,k,k,m,f);
        u=v;
    }
}
inline void girder(V a,V b,float w,int m,V ref=Y){
    V z=unit(b-a), x=unit(windfilm::crossProduct(ref,z)), y=windfilm::crossProduct(z,x);
    box((a+b)*.5f,V{w,w,dist(b-a)},m,1,x,y,z);
}
inline void aerial(V a,float h,float r){
    V b=a+Y*h;
    tube(a,a+Y*(h*.24f),r*2.5f,2,8,1,r*1.4f);
    tube(a+Y*(h*.15f),b,r,14,7,1,r*.33f);
    tube(b-Y*.13f,b+Y*.04f,r*.83f,8,6);
}
struct Section{
    float z,x,y,w,h,cut; // w,h are semiaxes
    V pt(int k)const{
        const float a=std::min(w,h)*cut;
        const float U[8]={w-a,-w+a,-w,-w,-w+a,w-a,w,w};
        const float W[8]={h,h,h-a,-h+a,-h,-h,-h+a,h-a};
        return V{x+U[k&7],y+W[k&7],z};
    }
};
// Gasketed trapezoidal plates with asymmetric inset hardware.
inline void plate(V a,V b,V c,V d,V n,int mat,float h,float density){
    V u=unit(b-a+c-d), v=unit(windfilm::crossProduct(n,u));
    if(windfilm::inner(v,d-a)<0)v=-v;
    V p=(a+b+c+d)*.25f+n*h;
    float w=std::min(dist(a-b),dist(c-d)), l=fabsf(windfilm::inner(d-a,v));
    slab(a,b,c,d,n,h,mat,.75f+.35f*rnd(),mat==0?1:mat);
    auto fit=[&](float i,float j,float x,float z,float ht,int m,float f=1){
        box(p+u*(w*i)+v*(l*j)+n*(ht*.47f),V{w*x,ht,l*z},m,f,u,n,v);
    };
    float r=rnd();
    if(w<.22f||l<.35f||rnd()>density)return;
    if(r<.2f&&w>.68f){
        fit(0,-.05,.62,.6,.035,3);
        for(int i=0;i<6;i++){
            fit((i-2.5f)*.09,-.05,.042,.56,.063,2);
        }
    }else if(r<.52f){
        fit(0,.04,.75,.66,.033,mat,.88);
        fit(.15,.23,.19,.065,.058,mat==0?2:1);
        if(rnd()>.48f)fit(-.16,-.22,.31,.03,.055,13);
    }else if(r<.76f){
        for(int j=0;j<2;j++)for(int i=0;i<3;i++){
            double w=.19+rnd()*.06,h=.19+rnd()*.12,d=.035+rnd()*.125;
            int panel=rnd()<.24f?1:2;
            fit((i-1)*.27,(j-.5)*.36,w,h,d,panel,.7f+.4f*rnd());
        }
    }else if(r<.89f){
        fit(0,.25,.87,.078,.025,13); fit(0,.13,.87,.025,.024,4);
    }else{
        fit(.06,-.18,.65,.11,.035,3);
        for(int i=0;i<4;i++)fit((i-1.5)*.15+.06,-.18,.052,.043,.051,rnd()<.4f?7:6,.72);
    }
}
inline void hull(std::initializer_list<Section> nodes,int mat,float grid=0,float density=.42f){
    const Section* last=nodes.end()-1;
    for(auto p:{nodes.begin(),last}){
        V n=p==last?Z:-Z;
        for(int j=1;j<=6;j++){
            V a=p->pt(0),b=p->pt(j),c=p->pt(j+1);
            if(p!=last)std::swap(b,c);
            tri(a,b,c,n,n,n,mat,1);
        }
    }
    for(auto p=nodes.begin();p<last;p++){
        auto q=p+1;
        for(int k=0;k<8;k++){
            V a=p->pt(k),b=p->pt(k+1),c=q->pt(k+1),d=q->pt(k);
            V n=unit(windfilm::crossProduct(c-a,d-b));
            face(a,b,c,d,n,grid>0?2:mat);
            if(grid<=0)continue;
            float w=.5f*(dist(a-b)+dist(c-d)),l=.5f*(dist(d-a)+dist(c-b));
            int rows=std::max(1,int(l/(grid*1.3f)+.45f)),cols=std::max(1,int(w/grid+.48f));
            auto sample=[&](float i,float j){return blend(blend(a,b,i),blend(d,c,i),j);};
            for(int j=0;j<rows;j++)for(int i=0;i<cols;i++){
                float u=(i+.013f)/cols,v=(j+.011f)/rows,r=(i+.987f)/cols,t=(j+.989f)/rows;
                int color=mat;
                if(rnd()<.07f&&mat==0)color=1;
                if(k==4&&rnd()<.5f)color=1;
                plate(sample(u,v),sample(r,v),sample(r,t),sample(u,t),n,color,.052f+rnd()*.045f,density);
            }
        }
    }
}
// Interior truss and cable trays are visible through the breaks in the armour.
inline void keel(){
    hull({{-41,0,0,2.65,2.4,.61},{-15,0,0,3.35,3.5,.47},{22,0,0,3.35,3.5,.47},
        {33,0,0,5,4.3,.44}},2,1.55,.53);
    for(int i=0;i<8;i++){
        V a=ring(i*tau/8)*3.58f;
        tube(a-Z*17,a+Z*22,.32f,i%2?1:4,10);
    }
    for(int s:{-1,1}){
        for(int b:{-1,1}){
            V rail=X*(3.97f*s)+Y*(2.91f*b);
            tube(rail-Z*17,rail+Z*25,.25,14,10);
            for(int j=0;j<10;j++){
                float z=-16+j*3.75f;
                girder(rail+Z*z,rail+Z*(z+3.75f)-Y*(2.92f*b),.24,1,X);
                girder(rail+Z*z,rail+Z*(z+3.75f)-X*(3.97f*s),.26,0);
            }
        }
        for(int j=0;j<6;j++){
            V p=X*(s*2.45f)+Y*3.75f+Z*(-13.f+j*6.4f);
            box(p,V{1.97,.66,5.93},2);
            for(int k=-2;k<=2;k++)box(p+Y*.37f+X*(k*.36f),V{.28,.22,5.8},k==0?4:1);
            for(int k=-1;k<=1;k++)box(p+Y*.51f+Z*(k*2.3f),V{2,.13,.15},0);
        }
    }
    for(int i=0;i<9;i++){
        float z=-16+i*4.6f;
        hull({{z,0,0,4.41,4.39,.36},{z+.56f,0,0,4.41,4.39,.36}},i%4==0?4:1,1.2,.25);
        box(V{0,4.4f,z+.33f},V{3.7,.31,.7},0);
        for(int k=0;k<6;k++)box(V{(k-2.5f)*.49f,4.57f,z+.28f},V{.23,.034,.055},k%3?6:7);
    }
    // Offset communications instruments on the dorsal beam
    for(int i=0;i<4;i++){
        float z=-10.f+i*8.f;
        tube(V{0,3.72f,z},V{0,4.46f,z},1.21,2,16);
        tube(V{0,4.46f,z},V{0,4.68f,z},1.16,0,16);
        tube(V{0,4.68f,z},V{0,4.84f,z},.84,1,16);
        tube(V{0,4.84f,z},V{0,4.96f,z},.55,3,16);
        tube(V{0,4.96f,z},V{0,4.97f,z},.38,7,16,.25f);
    }
}
inline void bow(){
    // A stepped ice shield leading into the observation gallery.
    hull({{-49.81,0,.15,2.98,1.54,.55},{-44,0,.15,4.81,2.38,.49},{-32,0,.08,6.83,3.81,.63},
          {-23,0,0,7.85,4.59,.61},{-17,0,0,6.42,3.96,.52},{-14.6,0,0,4.01,3.72,.52}},2,1.42,.65);
    hull({{-50,0,.21,2.85,1.35,.48},{-46.4,0,.23,4.46,2.13,.49},{-33,0,.25,6.83,3.68,.55},
          {-24,0,.31,7.78,4.65,.55},{-19,0,.31,7.44,4.45,.59}},0,1.85,.35);
    for(int s:{-1,1}){
        float k=s;
        hull({{-44,4.07f*k,-.52,1.12,.98,.56},{-36,5.52f*k,-.54,1.45,1.65,.64},
              {-23,6.66f*k,-.61,1.89,2.64,.67},{-16,6.37f*k,-.75,1.5,1.97,.43},
              {-14,5.6f*k,-1,.93,1.45,.42}},0,1.38,.54);
        V a=V{5.72f*k,0,-43},b=V{8.69f*k,0,-23};
        for(int j=0;j<3;j++){
            tube(a+Y*((j-1)*.32f),b+Y*((j-1)*.32f),.115,j==2?4:1);
        }
        for(int j=0;j<26;j++){
            V p=blend(a,b,j/26.f);
            box(p,V{.47,1.32,.3},j%5?2:1,1,Z*(-.146f*k)+X*.989f,Y,Z*.989f+X*(.146f*k));
            box(p+X*(.24f*k),V{.022,.13,.18},j%8==0?7:6,.75);
        }
        V p=V{3.4f*k,2.12,-41};
        girder(p,V{4.92f*k,4.14,-25},.38,4);
        girder(p+X*(.48f*k),V{5.4f*k,4.14,-25},.13,14);
        tube(V{4.85f*k,1,-19},V{4.85f*k,1,-13.8f},1.45,2,10);
        for(int i=0;i<8;i++)tube(V{4.85f*k,1,-18.95f+i*.61f},V{4.85f*k,1,-18.66f+i*.61f},1.64,i==2?4:1,10);
    }
    hull({{-34,0,3.62,1.65,.6,.48},{-27,0,4.79,3.52,1.4,.49},
          {-20.5,0,4.74,3.89,1.83,.54},{-17.4,0,4.2,2.62,1.3,.54}},0,1.28,.52);
    hull({{-28,0,5.78,1.96,.53,.48},{-23,0,6.28,3.49,.76,.46},
          {-20.8,0,6.36,3.16,.66,.39}},3);
    for(int s:{-1,1})for(int j=0;j<17;j++){
        V q=V{(2.02f+j*.09f)*s,5.95f+.034f*j,-27.78f+j*.29f};
        box(q,V{.07,.21,.185},j%6==0?7:6,1.1f);
    }
    hull({{-27.98,0,6.33,1.85,.23,.49},{-23,0,7.05,3.68,.46,.61},
          {-20.5,0,7.08,3.05,.36,.57}},0,1.31,.35);
    for(int i=-3;i<=3;i++)aerial(V{i*.61f,7.18,-22.15f+.35f*(i%2)},1.52f+2.33f*(1-abs(i)/3.f),.045f+.04f*(i==0));
    tube(V{0,7.31,-23.95},V{0,7.93,-23.95},.72,1,12,.9,.53);
    tube(V{0,7.93,-23.95},V{0,8.1,-23.95},.53,0,12);
}
inline void vanes(float s){
    // Each radiator is a two-sided laminate with copper coolant manifolds,
    // a foldable truss underneath and a ceramic guard on the leading edge.
    for(int side:{-1,1}){
        V t=unit(X*s+Y*(side*.66f)),n=unit(Y*float(side)-X*(s*.66f));
        for(int j=0;j<6;j++){
            float z=-6.2f+j*4.53f,w=j==0?7.8f:(j==5?8.14f:9.24f);
            V root=V{12.31f*s,-.31f+side*1.02f,z},tip=root+t*w+Z*1.23f;
            V p=(root+tip)*.5f;
            auto panel=[&](float start,float end,float v,float width,float h,float th,int m,float f=1){
                V a=blend(root,tip,start)+n*h+Z*v;
                V b=blend(root,tip,end)+n*h+Z*v;
                slab(a,b,b+Z*width,a+Z*width,n,th,m,f);
                face(a,b,b+Z*width,a+Z*width,-n,m,f*.84f);
            };
            panel(0,1,-1.94,3.88,-.095,.19,3);
            for(int a=0;a<4;a++){
                panel(.02f+a*.245f,.257f+a*.245f,-1.8,3.6,.093,.052,5,.75f+rnd()*.32f);
                panel(.02f+a*.245f,.257f+a*.245f,-1.8,3.6,-.142,.052,5,.78);
            }
            // Recesses hold parallel tube spirals. Crossing straps read at distance.
            for(int i=-8;i<=8;i++){
                girder(root+Z*(i*.202f)+n*.154f,tip+Z*(i*.202f)+n*.154f,
                       i%4?.036f:.054f,i%4?2:1);
            }
            for(int i=-1;i<=1;i+=2){
                V a=root+Z*(1.89f*i),b=tip+Z*(1.89f*i);
                girder(a,b,.35f,1);
                tube(a+n*.205f,b+n*.205f,.066f,4,6);
                girder(root-n*.2f,b-n*.2f,.17f,2);
                girder(root-Z*(1.81f*i)-n*.09f,p-n*.83f,.12f,1);
                girder(b-n*.09f,p-n*.83f,.12f,1);
                if(j==0||j==5)girder(a+Z*(i*.24f),b+Z*(i*.24f),.22f,0);
            }
            for(int i=1;i<=4;i++){
                V c=blend(root,tip,i*.25f);
                box(c,V{.083,i==4?.49f:.39f,3.91},i==4?0:1,1,t,n,Z);
                if(i==4){
                    box(c+t*.058f,V{.105,.36,.63},4,1,t,n,Z);
                    box(c+t*.143f,V{.079,.127,.33},j==5?8:9,1,t,n,Z);
                }
            }
            box(root+n*.2f,V{2.85,.67,2.33},2,1,t,n,Z);
            tube(root+n*.5f-Z*1.83f,root+n*.5f+Z*1.83f,.39,1,8);
            for(int k=-2;k<=2;k++)box(root+n*.67f+Z*(k*.6f),V{1.2,.44,.26},0,1,t,n,Z);
        }
    }
}
inline void outrigger(float s){
    float x=s*10;
    // Restraint saddles and feed lines span the negative space at the keel.
    for(int j=0;j<4;j++){
        float z=-8.f+j*9.6f;
        hull({{z-1.72f,s*6,.03,2.8,1.25,.53},{z+1.72f,s*6,.03,2.8,1.25,.53}},2,1.3,.33);
        for(int k:{-1,1}){
            V a={3.4f*s,3.13f*k,z-1.65f},b={8.1f*s,2.48f*k,z+1.65f};
            girder(a,b,.35,0);
            girder(a+Z*3.3f,b-Z*3.3f,.33,1);
            tube(a+Z*1.83f-Y*(k*.48f),b-Z*1.47f-Y*(k*.48f),.28,4,8);
        }
    }
    for(int i=0;i<4;i++){
        V a={s*(5.32f+i*.29f),-1.6f+i*.65f,-13.f};
        tube(a,a+Z*38,.19,i%2?1:4,8);
    }
    hull({{-14.35,x*.83f,.16,1.25,1.12,.58},{-10.63,x*.96f,.15,2.65,2.46,.64},
        {-6.4,x,.02,3.15,3.12,.59},{21,x,-.17,3.17,3.21,.56},{27.3,x,-.47,2.96,2.95,.52}},2,1.74,.61);
    hull({{-14.56,x*.84f,.42,1.19,1.01,.54},{-10.55,x*.96f,.63,2.84,2.39,.52},
        {-6.48,x,.83,3.24,2.98,.66},{-5.82,x,.83,3.24,2.98,.66}},0,1.38,.46);
    V nose={x*.84f,.42,-14.57};
    tube(nose,nose-Z*.14f,.8,1,18);
    tube(nose-Z*.14f,nose-Z*.24f,.58,3,18);
    tube(nose-Z*.24f,nose-Z*.26f,.43,9,18,.6);
    for(int i=0;i<3;i++){
        float z=-4.99f+i*9.75f;
        hull({{z,x,.47,3.07,2.81,.55},{z+1.53f,x,.57,3.43,3.38,.58},
            {z+7.22f,x,.57,3.43,3.38,.58},{z+8.79f,x,.45,3.25,2.98,.53}},0,1.59,.51);
        hull({{z+.12f,x,-2.19,2.87,1.07,.53},{z+6.69f,x,-2.57,3.02,1.27,.46},
            {z+8.79f,x,-2.24,2.51,1.12,.61}},1,1.63,.35);
        V p={x,4.08f,z+4.44f};
        // Main deck access cover and paired copper bands.
        box(p,V{2.59,.12,4.99},1);
        box(p+Y*.09f,V{2.43,.11,4.76},0,.84f);
        for(int j:{-1,1}){
            box(p+X*(j*1.07f)+Y*.15f,V{.13,.017,4.72},13);
            for(int k=-3;k<=3;k++)
                box(p+X*(j*.89f)+Y*.174f+Z*(k*.65f),V{.07,.085,.18},2);
            V a=V{x+j*2.2f,3.66f,z+.88f};
            tube(a,a+Z*7.31f,.133,2,8);
            tube(a+Y*.16f,a+Z*7.31f+Y*.16f,.053,4,6);
            for(int k=0;k<8;k++)
                box(a+Z*(k*.93f+.37f),V{.35,.43,.13},1);
        }
        if(i!=1){
            tube(p+Y*.12f,p+Y*.33f,.7,2,16);
            tube(p+Y*.33f,p+Y*.44f,.58,1,16);
            tube(p+Y*.44f,p+Y*.49f,.5,3,16);
            for(int k=0;k<8;k++){
                V t=X*cosf(k*tau/8)+Z*sinf(k*tau/8);
                box(p+Y*.51f+t*.43f,V{.07,.04,.16},k%2?7:1,1,t,Y,windfilm::crossProduct(t,Y));
            }
        }else for(int k=0;k<15;k++){
            box(p+Z*((k-7)*.245f)+Y*.23f,V{1.4,.21,.17},2);
        }
        V e=V{x,3.24f,z-.46f};
        box(e,V{4.24,.58,.67},2);
        for(int k=-6;k<=6;k++)box(e+Y*.31f+X*(k*.27f),V{.15,.051,.13},k%4?6:7);
    }
    vanes(s);
}
inline void stern(){
    hull({{19,0,-.59,5,3.74,.41},{23,0,-.47,9.8,4.44,.42},{28,0,-.49,13.58,5.08,.51},
         {34.4,0,-.91,14.05,5.38,.53}},2,1.8,.53);
    hull({{17.4,0,3.36,3.45,1.24,.66},{24,0,3.25,5.32,3.05,.54},{30,0,3.19,5.61,3.45,.53},
         {35,0,2.82,4.51,3.66,.55}},0,1.71,.49);
    // Heat exchangers crest the crown of the propulsion module.
    for(int j=0;j<27;j++){
        float z=24.12f+j*.368f,y=6.13f+.46f*sinf((z-23)*.203f);
        box(V{0,y,z},V{4.86,.65,.26},j%6?2:1);
        box(V{0,y+.36f,z},V{3.72,.14,.15},j%6?1:4);
    }
    for(int s:{-1,1}){
        float x=10.f*s;
        hull({{20,x,.12,2.92,3.51,.5},{27,x,.08,4.14,4.72,.55},
            {32,x,-.18,4.88,4.98,.52},{35.2,x,-.49,4.16,4.23,.54}},0,1.61,.55);
        V a={s*3.1f,5.15,21},b={s*7.1f,4.11,33.8};
        for(int i=0;i<6;i++){
            V d=X*((i-2.5f)*.31f);
            tube(a+d,b+d,.145f,i==0?4:1,8);
        }
        for(int j=0;j<10;j++)box(blend(a,b,j/10.f),V{2.23,.51,.22},2);
        for(int i=0;i<3;i++){
            V h=V{x+(i-1)*.43f,4.21,29.7};
            aerial(h,1.95f+.54f*i,.091f);
        }
        for(int i=0;i<25;i++){
            V q=V{x+2.19f*s,3.45f,26.5f+i*.31f};
            box(q,V{1.26,.89,.22},i%4?1:2);
            box(q+Y*.47f,V{.94,.21,.16},i%6==1?7:2);
        }
        hull({{27,13.18f*s,-1.74,1.41,1.69,.54},{32,14.1f*s,-1.74,1.54,2.52,.56},
              {39,14.79f*s,-1.38,.91,1.88,.52}},1,1.58,.27);
    }
}
struct Rim{float z,r;int m;};
// Surface of revolution, winding from outside to inside along the bell profile.
inline void turn(V p,std::initializer_list<Rim> points,int N){
    const Rim*stop=points.end()-1;
    for(auto u=points.begin();u<stop;u++){
        auto v=u+1;
        float dr=v->r-u->r,dz=v->z-u->z;
        V e=X;
        for(int i=1;i<=N;i++){
            V g=ring(i*tau/N);
            V a=p+e*u->r+Z*u->z, b=p+g*u->r+Z*u->z, c=p+g*v->r+Z*v->z, d=p+e*v->r+Z*v->z;
            V m=unit(e*dz-Z*dr),n=unit(g*dz-Z*dr);
            tri(a,b,c,m,n,n,u->m,1);tri(c,d,a,n,m,m,u->m,1);
            e=g;
        }
    }
}
inline void motor(int id){
    V p=V{(id-1)*10.f,id==1?2.f:-1.f,0};
    turn(p,{{31,4.18,2},{37.85,4.18,1},{38.78,4.38,1},{39.05,4.38,2},{39.05,3.79,2},
        {43.1,3.79,1},{43.44,4.22,1},{44.5,4.22,3},{44.85,3.62,2},{46.52,3.62,2},
        {49.32,4.11,1},{49.74,4.07,14},{49.78,3.94,2},{49.79,3.91,4},{49.81,3.72,3},
        {49.72,3.69,1},{49.72,3.59,14},{50,3.55,14},{50,3.46,3},{49.94,3.38,3}},96);
    // Smooth aperture carries the animated emissive shader.
    for(int j=0;j<128;j++){
        V center=p+Z*49.94f;
        tri(center,center+ring(j*tau/128)*3.4f,center+ring((j+1)*tau/128)*3.4f,Z,Z,Z,10+id,1);
    }
    // Induction coils.
    for(int j=0;j<11;j++){
        float z=39.18f+j*.355f;
        turn(p,{{z,3.78,2},{z+.02f,4.17,4},{z+.14f,4.17,2},{z+.18f,3.78,2}},48);
    }
    for(int i=0;i<24;i++){
        float a=i*tau/24;
        V n=ring(a),u=windfilm::crossProduct(Z,n);
        auto cover=[&](float z,float end,float w,float r,float h,int m,float tone=1){
            box(p+n*r+Z*(.5f*(z+end)),V{w,h,end-z},m,tone,u,n,Z);
        };
        // Lapped launch fairing, service trench, thermal blanket.
        cover(32.1,38.25,1.05,4.19,.58,2);
        if(i%4){
            cover(32.18,37.84,1.11,4.51,.21,0,.77f+.33f*rnd());
            cover(37.92,38.95,1.12,4.52,.24,i%3?0:13,.96f);
            if(i%2){
                cover(33.34,36.69,.87,4.66,.11,1);
                for(int j=0;j<7;j++)cover(33.43f+j*.46f,33.61f+j*.46f,.74,4.75,.15,2);
            }else{
                cover(33.5,35.57,.19,4.624,.034,13);
                cover(36,36.28,.51,4.624,.034,3);
                cover(36.06,36.19,.32,4.645,.009,7);
            }
        }else{
            for(int sign:{-1,1}){
                V f=p+n*4.57f+u*(.24f*sign);
                tube(f+Z*32.16f,f+Z*39.17f,.16,14,8);
                tube(f+Z*39.08f,f-n*.47f+Z*39.67f,.161,1,8);
            }
            for(int j=0;j<5;j++)cover(32.58f+j*1.53f,32.79f+j*1.53f,.95,4.64,.39,1);
        }
        // Bus bars bridge the exposed copper coils.
        cover(38.81,43.7,.48,4.2,.35,2);
        if(i%2==0){
            cover(38.76,43.9,.27,4.41,.11,14);
            for(int j=0;j<3;j++)cover(39.26f+j*1.42f,39.56f+j*1.42f,.59,4.34,.27,1);
        }
        cover(43.15,44.63,1.06,4.35,.41,1);
        cover(43.28,44.37,.98,4.59,.16,(i%6==0)?13:0,.68f+.36f*rnd());
        cover(44.48,44.69,.71,4.51,.13,i%4?2:7);
        // Individual fluted leaves with inset cooling channels.
        for(int sign:{-1,1}){
            V m=ring(a+sign*tau/96),t=windfilm::crossProduct(Z,m);
            V A=p+m*3.79f+Z*44.49f,B=p+m*4.15f+Z*49.39f;
            V k=unit(B-A),h=unit(windfilm::crossProduct(t,k));
            box((A+B)*.5f,V{.454,.35,dist(B-A)},i%3?1:2,.85f+.22f*rnd(),t,h,k);
            box((A+B)*.5f+h*.235f,V{.073,.28,dist(B-A)*.93f},2,1,t,h,k);
            box(B+Z*.126f,V{.463,.59,.37},1,1,t,m,Z);
            box(B+Z*.334f,V{.226,.36,.06},i%6==0?4:2,1,t,m,Z);
        }
        cover(49.44,49.78,.08,3.83,.37,2);
        if(i%3==0){
            V base=p+n*4.39f;
            tube(base+Z*43.89f,base+Z*47.63f,.145,14,7);
            tube(base+Z*47.59f,base-n*.21f+Z*48.46f,.151,1,7);
        }
    }
}
inline void auxiliary(V p){
    V a=p+Z*34.f,b=p+Z*42.f;
    tube(a,b,1.7,1,16,1,1.21);
    turn(p,{{35,1.5,0},{37.73,1.66,2},{38.9,1.19,1},{40.77,1.18,1},
            {42.2,1.51,0},{42.6,1.51,2},{42.6,1.21,4},{42.5,.97,3},{42.34,.83,3}},32);
    tube(b,b+Z*.35f,.86,9,32,.43);
    for(int i=0;i<14;i++){
        V n=ring(i*tau/14),u=windfilm::crossProduct(Z,n);
        box(p+n*1.48f+Z*38.43f,V{.51,.49,2.4},i%4?1:4,1,u,n,Z);
        box(p+n*1.38f+Z*41.19f,V{.22,.37,2.29},2,1,u,n,Z);
    }
    for(int j=0;j<4;j++){
        V t=p+Z*(35.f+j*.6f);
        tube(t,t+Z*.15f,1.8,2,16);
    }
}
inline void fins(float s){
    V root=V{s*14.76f,-1.26,37.5};
    for(int i=-1;i<=1;i++){
        V n=unit(X*s+Y*(1.6f*i)),u=windfilm::crossProduct(Z,n);
        V a=root+n*.54f-Z*4,b=root+n*4.35f+Z*(i==0?1.f:-.15f);
        V c=b+Z*7.76f,d=root-X*s+Z*6.48f;
        a-=X*(s*1.37f);
        for(int k=-1;k<=1;k++){
            V v=u*(k*.42f);
            slab(a+v,b+v,c+v,d+v,u,.26,k==0?1:5);
            face(a+v,b+v,c+v,d+v,-u,2);
        }
        girder(a,b,.65,0);girder(b,c,.46,0);girder(c,d,.32,1);
        for(int j=0;j<12;j++){
            float t=(j+.5f)/12;
            V m=blend(a,d,t),f=blend(b,c,t);
            for(int k:{-1,1})girder(m+u*(k*.56f),f+u*(k*.56f),.16,j%3?1:4);
        }
        box(c,V{.51,.59,.63},2,1,u,n,Z);
        box(c+Z*.36f,V{.28,.24,.13},s<0?8:9,1,u,n,Z);
    }
}
inline void gallery(float s){
    // Maintenance deck following the upper bevel of the bow. Every conduit
    // seats in a bracket, with two lateral paths dropping into the plating.
    V A={4.033f*s,1.821f,-46.4},B={5.818f*s,2.918f,-33},C={6.501f*s,3.681f,-24};
    auto span=[&](V a,V b,float width,int count){
        V z=unit(b-a), x=unit(windfilm::crossProduct(V{s,1,0},z))*s,y=unit(windfilm::crossProduct(z,x))*s;
        V p=(a+b)*.5f;
        float l=dist(a-b);
        box(p+y*.103f,V{width,.25,l+.01f},2,.88f,x,y,z);
        for(int k:{-1,1}){
            V rail=p+x*(k*width*.47f)+y*.233f;
            box(rail,V{.073,.091,l-.03f},1,1,x,y,z);
            box(rail+y*.052f,V{.024,.017,l-.055f},14,1,x,y,z);
        }
        for(int j=0;j<6;j++){
            V d=x*((j-2.5f)*width*.127f)+y*(.273f+.014f*(j%3));
            float r=width*(j==2?.061f:.045f);
            tube(a+d+z*.21f,b+d-z*.21f,r,j%3?14:4,10);
            tube(a+d-y*.24f,a+d+z*.23f,r,j%3?1:4,10);
            tube(b+d-z*.23f,b+d-y*.24f,r,j%3?1:4,10);
        }
        for(int j=0;j<count;j++){
            V q=blend(a,b,(j+.5f)/count)+y*.342f;
            box(q,V{width*.92f,.16,.106},j%4?1:0,1,x,y,z);
            for(int k:{-1,1}){
                V r=q+x*(k*width*.38f);
                tube(r+y*.066f,r+y*.114f,.026,14,6);
                box(r-y*.091f,V{.12,.18,.21},2,1,x,y,z);
            }
            if(j%4==1){
                box(q+y*.089f,V{width*.68f,.071,.24},3,1,x,y,z);
                for(int k=-3;k<=3;k++)box(q+y*.136f+x*(k*.085f*width),V{.042,.023,.089},k%3?6:7,1,x,y,z);
            }
            if(width>1.2f){
                V r=q+x*1.108f-y*.182f;
                box(r,V{.69,.212,.76},2,1,x,y,z);
                for(int k=-2;k<=2;k++){
                    box(r+x*(k*.119f)+y*.087f,V{.084,.13,.695},k%2?1:14,1,x,y,z);
                    box(r+x*(k*.119f)+y*.147f+z*.206f,V{.057,.074,.126},2,1,x,y,z);
                }
            }
        }
    };
    span(A,B,.844f,13); span(B,C,1.512f,9);
    // An identification plaque with an embossed chevron and the hull number 07.
    V p=V{3.34f*s,4.445,-29.87},z=unit(V{0,.115,1}),y=windfilm::crossProduct(z,X),x=X;
    box(p,V{2.05,.44,2.71},1,1,x,y,z);
    box(p+y*.235f,V{1.944,.047,2.587},0,1,x,y,z);
    p+=y*.26f;
    auto stroke=[&](float a,float b,float w,float h,int m=2){
        box(p+x*a+z*b,V{w,.011,h},m,.84f,x,y,z);
    };
    for(float i:{-.74f,-.19f})stroke(i,-.24,.129,1.119);
    for(float i:{-.742f,.261f})stroke(-.465,i,.528,.116);
    stroke(.391,-.742,.659,.116);
    stroke(.663,-.535,.115,.312);
    girder(p+x*.66f-z*.405f,p+x*.274f+z*.277f,.113,2,y);
    stroke(0,.559,1.67,.183,13);
    for(int j=0;j<23;j++)stroke(-.76f+j*.069f,.87f,.019f+.025f*rnd(),.29f,3);
    for(int k:{-1,1})for(int j:{-1,1}){
        V a=p+x*(k*.858f)+z*(j*1.133f);
        tube(a,a+y*.041f,.053f,1,8);
    }
    // Repeated cabin ports in the aft wall of the raised bridge.
    for(int deck=0;deck<2;deck++){
        V q=V{s*1.28f,4.48f+.57f*deck,-17.366f};
        box(q,V{2.21,.29,.206},3);
        for(int k=-7;k<8;k++){
            V r=q+X*(k*.14f);
            box(r+Z*.112f,V{.069,.087,.035},(k+deck)%5?6:7,.60f+rnd()*.58f);
            box(r+Y*.186f,V{.078,.11,.275},1);
        }
    }
    // Mixed-length LED raceways and service conduits along each outer pod.
    for(int i=0;i<3;i++){
        V p=V{10.f*s,4.02f,-.55f+i*9.75f};
        for(int side:{-1,1}){
            V a=p+X*(1.48f*side)-Z*2.8f;
            for(int k=-1;k<=1;k++){
                V d=X*(k*.078f);
                tube(a+d,a+d+Z*5.6f,.031f,k==0?4:1,6);
            }
            for(int k=-6;k<=6;k++){
                V r=p+X*(1.48f*side)+Z*(k*.45f);
                box(r-Y*.084f,V{.32,.314,.059},2);
                box(r+Y*.089f,V{.25,.049,.051},1);
            }
        }
        for(int b:{-1,1}){
            V a=p+Z*(b*2.95f)-Y*.032f;
            box(a-Y*.174f,V{2.53,.719,.47},1);
            box(a+Y*.192f,V{2.43,.071,.34},3);
            for(int k=-9;k<=9;k++){
                V q=a+X*(k*.118f)+Y*.248f;
                box(q,V{.079,.041,.073},k%6==0?7:6,.87f);
                box(q+Z*.094f,V{.065,.087,.082},1);
            }
        }
    }
}
}
inline void buildShip(){
    longnight::state=350;
    longnight::keel();longnight::bow();
    for(int s:{1,-1})longnight::outrigger(s);
    longnight::stern();
    for(int j=0;j<3;j++)longnight::motor(j);
    for(int s:{1,-1}){
        longnight::gallery(s);
        longnight::fins(s);
        longnight::auxiliary(V{s*5.f,-4.89f,0});
        longnight::auxiliary(V{s*6.48f,3.85f,0});
    }
}
