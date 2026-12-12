#pragma once
#include "camera.hpp"
#include "hand.hpp"
namespace sea {
constexpr int lamp=22;
// A small ciliated photophore protrudes from the anterior sensory field.
// It is the only part of the colony visible through the first fissure.
void photophore(){
    Scope S({},lamp);
    auto bell=[](float u,float v){
        float a=u*T,h=v*Pi,s=sinf(h);
        float rad=.105f*s*(.93f+.078f*sinf(8*a+3.74f*v)+.032f*cosf(16*a+3*v));
        return V{rad*cosf(a),.064f*cosf(h)+.022f*s*s,.81f*rad*sinf(a)};
    };
    patch(141,63,bell,IRIS,1,1,true);
    orb(O,V{.064f,.053f,.042f},INNER,63,.61f);
    for(int i=0;i<16;i++){
        float u=(i+.182f)/16;
        auto arc=[&](float t){return bell(u+.012f*sinf(6.04f*t),.07f+.78f*t);};
        strand(54,6,arc,[&](float v){return (.00054f+.0005f*sinf(v*Pi))*(i%2?.39f:1.f);},FIBER,rnd(.27f,.94f));
        for(int j=0;j<27;j++){
            float d=(j+.34f)/27;
            float radius=rnd(.00077f,.00155f);
            ball(arc(d),radius,EMBER,7,rnd(.25f,1.f));
        }
        float a=u*T,rad=rnd(.122f,.207f);
        V c=bell(u,.54f);
        float l=rnd(.07f,.32f);
        float p=rnd(-1,1);
        auto barb=[&](float t){
            float b=a+.51f*sinf(6*t+p*3)*t;
            return mixLinear(c,V{cosf(b)*rad+.129f*t,-l*t+.037f*sinf(4*t+p),sinf(b)*rad*.81f-.21f*t},t);
        };
        strand(61,5,barb,[](float t){return .0015f*(1.04f-t);},FIBER,rnd(.16f,.54f));
        for(int j=0;j<19;j++){
            V p=barb(rnd());
            float radius=rnd(.00053f,.0014f);
            ball(p,radius,EMBER,6,rnd(.18f,.68f));
        }
    }
    for(int j=0;j<630;j++){
        V pt=randV();
        if(len(pt)>1)continue;
        float radius=rnd(.00053f,.00189f);
        ball(pt*V{.071f,.05f,.052f},radius,EMBER,7,rnd(.36f,1.47f));
    }
}
V fin(float u,float v,float side,bool inner=false){
    // Radial combs stretch over a free, scalloped rear edge.
    float w=v*(1.24f-.24f*v),z=mixLinear(8.1f,inner?64.f:96.f,w);
    float front=inner?9.f+73.f*v: -86.f+39.f*sinf(2.12f*v)+67.f*v*v+23.f*v;
    float trailing=inner?mixLinear(119.f,84.f,v)+9.f*sinf(v*7):82.f-38.f*sinf(3.08f*v)+6.f*sinf(v*7.9f)-33.f*v;
    if(!inner)trailing+=6.1f*sinf(v*11.83f+.1f)*sinf(v*Pi)+2.4f*sinf(31*v)*sinf(v*Pi);
    trailing=mixLinear(trailing,front,ease(.83f,1.f,v));
    float x=mixLinear(front,trailing,u);
    z+=-5.5f*u+2.6f*sinf(8*u+3*v)*v+.87f*sinf(v*39+4*u)*u*u;
    float y=(inner?-39.f:-22.f)-8.f*v+8.34f*sinf(4.72f*v+u-.4f)
          -17.f*u*u-2.2f*cosf(29*v+1.9f*u)*u+.87f*sinf(11*u+19*v);
    return V{x,y,side*z};
}
V flank(float u,float v){
    float a=u*T,h=(v-.5f)*(Pi-.0002f),l=cosf(h);
    float x=-4.f+sinf(h)*86.f;
    float waist=(1.25f-.61f*v+.1f*cosf(9.f*v));
    float z=34.5f*cosf(a)*l*waist;
    float y=-34.3f+18.7f*sinf(a)*l-7.f*v*v;
    y+=4.7f*bell((x+34)*.045f)*sinf(a)+1.7f*sinf(6*a+3*v)*l;
    return V{x,y,z};
}
void creature(){
    seed=883;
    joint=0;
    patch(174,150,flank,MANTLE,1,1,true);
    // A luminous ganglion behind a translucent, ribbed cranial bell.
    orb(V{-42,-32,0},V{38,16.7f,18.3f},INNER,92,1);
    orb(V{7,-31,0},V{49,11.63f,16.f},INNER,86,.48f);
    for(float side:{-1.f,1.f}){
        for(int set=0;set<2;set++){
            channel=side*(1+set);
            auto ray=[&](float u,float v){return fin(u,v,side,set);};
            patch(136,194,ray,FIN,set?.54f:1.f,1);
            int rays=set?23:43;
            for(int i=0;i<rays;i++){
                float v=(i+rnd(.2f,.8f))/rays;
                auto arc=[&](float t){
                    float w=v*(.6f+.42f*t)+.12f*(1-t)+.007f*sinf(t*12.77f+v*8)*t;
                    return ray(t,w);
                };
                float r=rnd(.062f,.173f)*(set?.62f:1.f);
                float tone=rnd(.32f,.88f);
                strand(55,5,arc,[&](float u){return r*(1.18f-u);},CAPILLARY,tone);
                for(int j=0;j<4;j++){
                    float t=rnd(.1f,.73f),span=rnd(.16f,.34f),d=rnd(-.086f,.086f);
                    auto split=[&](float a){
                        return arc(t+span*a)+V{a*a*3.1f,.57f*sinf(a*Pi),side*53.f*d*a*a};
                    };
                    strand(12,4,split,[&](float a){return .064f*(1.09f-a);},CAPILLARY,tone*.48f);
                }
                if(i%2)for(int j=0;j<23;j++){
                    float w=(j+rnd(.3f,.86f))/23;
                    float radius=rnd(.074f,.271f);
                    ball(arc(w),radius,EMBER,7,rnd(.24f,1.f));
                }
            }
            for(int j=0;j<5;j++){
                float shift=.0061f*j;
                auto leading=[&](float t){return ray(shift+.013f*t*sin(7*t),t);};
                strand(116,8,leading,[&](float t){return (.284f-shift*6.f)*(1.229f-t);},CHORD,1.f/(1+j));
            }
        }
        for(int i=0;i<16;i++){
            channel=side;
            float angle=(i+.61f)/16;
            auto gill=[&](float u,float v){
                float t=u*.436f;
                float p=.25f+side*(t-.14f);
                return flank(p,.11f+.68f*angle+.046f*sinf(t*T)+.019f*cosf(t*8.3f+angle*2.82f)+.013f*v)+
                    V{-2*v,sinf(v*Pi)*2.1f,side*2.61f*sinf(v*Pi)};
            };
            patch(57,8,gill,GILL,rnd(.53f,1.f));
            strand(71,6,[&](float u){return gill(u,.5f);},
                [&](float u){return .028f+.103f*sq(sinf(u*Pi));},CHORD,rnd(.45f,.95f));
        }
        // A pair of swept cephalic fins.
        for(int j=0;j<2;j++){
            channel=side;
            auto crest=[&](float u,float v){
                V a=cubic(V{-42,-29,side*12},V{-98,-13,side*17},V{-116,-22,side*36},V{-146,-29,side*26},v);
                float r=(j?5.9f:9.6f)*(1.03f-v);
                return a+V{0.f,r*sinf(u*T)-j*11.f,r*side*cosf(u*T)+side*j*4*v};
            };
            patch(37,110,crest,KITE,j?.6f:1.f,1,true);
            for(int i=0;i<6;i++)strand(70,5,[&](float t){return crest((i+.25f*t)/6,t);},
                                      [&](float t){return .14f*(1.18f-t);},CAPILLARY,rnd(.24f,.56f));
        }
        // Layered transparent streamers and fine tendrils trail the bell.
        for(int i=0;i<32;i++){
            float w=rnd(.14f,1.18f),a=rnd(0,T),length=rnd(124.f,248.f);
            channel=side*(.61f+w);
            V anchor={rnd(-22.f,41.f),rnd(-47.f,-24.f),side*16*w};
            float r=i<9?rnd(1.8f,4.39f):rnd(.048f,.49f);
            auto tail=[&](float t){
                float drift=t*(1.32f-.32f*t);
                return anchor+V{length*t,8.1f*sinf(11*t+a)*drift-15*t,
                   side*(w*49*drift+15*sinf(7*t+a)*t+2.8f*sinf(24*t+a)*t)};
            };
            auto ribbon=[&](float u,float v){
                float b=T*u+3.1f*v+a;float s=r*(1.03f-v)*(.89f+.167f*sinf(11*v));
                return tail(v)+V{0,s*cosf(b)*.52f,s*sinf(b)};
            };
            if(i<9){
                patch(13,135,ribbon,KITE,rnd(.45f,.9f),1,true);
                for(float u:{.19f,.66f})strand(112,5,[&](float t){return ribbon(u,t);},
                    [](float t){return .176f*(1.12f-t);},FILAMENT,rnd(.38f,.92f));
            }else strand(120,5,tail,[&](float t){return r*(1.06f-t);},FILAMENT,rnd(.246f,1.12f));
            if(i%3==0)for(int j=0;j<67;j++){
                float radius=rnd(.072f,.31f);
                ball(tail(j/67.f),radius,EMBER,6,rnd(.36f,1.04f));
            }
        }
    }
    // Pores grouped in luminous constellations, embedded within the skin.
    for(int i=0;i<1902;i++){
        float a=rnd(.01f,.49f),v=rnd(.06f,.95f);
        float radius=rnd(.044f,.34f);
        ball(flank(a,v),radius,EMBER,7,rnd(.18f,1.21f));
    }
    for(int j=0;j<16;j++){
        float off=rnd(0,T);
        auto synapse=[&](float t){
            float r=2.141f*sqrtf(t);
            return V{-7.19f*t+r*sinf(t*8+off),-.71f-15.7f*t,.24f+t*5+r*cosf(t*7+off)};
        };
        strand(48,6,synapse,[&](float t){return .015f+.056f*t;},FIBER,rnd(.329f,.74f));
    }
}
void build(int take){
    seed=237;
    if(take==ASCENT||take==BENEATH)photophore();
    if(take==ASCENT||take==ANSWER)creature();
    if(take==ANSWER)hand::build();
}
void pose(const Shot &s,Poses &b){
    float t=s.time.x;
    b.f[lamp]=move(s.lure.xyz())*turn(Y,.96f*t)*turn(X,.219f*sinf(2*t)+.24f)*turn(Z,.197f*cosf(1.57f*t));
}
}
