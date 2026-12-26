#pragma once
#include "station_access.hpp"

namespace chaochi::site {

constexpr Coat broadleaf{0x5a7544,Leaf}, mangrove{0x5f7747,Leaf}, bark{0x61513d,Wood};
inline Vec spoke(float angle) { return {std::sin(angle),0,std::cos(angle)}; }

// Separate chunks of weathered rock. A sheared, irregular belt forms the
// joint between the salt-darkened base and the sun-bleached upper surface.
inline void outcrop(Builder g, Random& rng, Vec p, Vec radii, Coat stone=basalt, bool intertidal=false) {
    float angle=rng(0,turn);
    Vec shear=spoke(angle)*rng(.06f,.392f);
    float roll=rng(0,turn), drift=rng(.113f,.321f);
    int n=int(rng(5,9));
    auto scale=[&](Vec v){return p+Vec{v.x*radii.x,v.y*radii.y,v.z*radii.z};};
    Vec foot=scale(-Y), crown=scale(shear+Y);
    if(intertidal)foot.y=std::min(foot.y,-1.28f);
    std::array<Vec,8> lower{},middle{},upper{};
    for(int i=0;i<n;++i){
        float a=roll+turn*(i+rng(-.18f,.18f))/n;
        Vec delta=spoke(a);
        float r=rng(.76f,1.176f), heave=std::cos(a)*drift;
        lower[i]=scale(delta*(r*(intertidal?1.39f:.774f))-Y*.782f-shear*.541f);
        if(intertidal)lower[i].y=std::min(lower[i].y,-.638f);
        middle[i]=scale(delta*r+Y*(heave+rng(-.165f,.175f)));
        float w=r*rng(.48f,.817f),y=heave*.482f+rng(.556f,.802f);
        upper[i]=scale(delta*w+Y*y+shear*.777f);
    }
    for(int i=0;i<n;++i){
        int j=(i+1)%n;
        g.triangle(foot,lower[j],lower[i],tone(stone,.615f));
        g.triangle(lower[i],lower[j],middle[i],tone(stone,.674f));
        g.triangle(middle[i],lower[j],middle[j],tone(stone,.843f));
        g.triangle(middle[i],middle[j],upper[i],tone(stone,rng(.89f,1.03f)));
        g.triangle(upper[i],middle[j],upper[j],tone(stone,rng(.96f,1.087f)));
        g.triangle(upper[i],upper[j],crown,tone(stone,rng(1.f,1.206f)));
    }
}

inline void rockLine(Builder g, Random& rng, Vec a, Vec b, float width, int pieces,
                     Coat stone={0x857a6a,Rock}) {
    Vec sideway=unit(cross(b-a,Y));
    for(int i=0;i<pieces;++i){
        float t=(i+rng(0,.986f))/pieces;
        Vec p=a+(b-a)*t+sideway*rng(-width,width);
        float r=rng(.24f,1.056f)*width;
        Vec radii{r,r*rng(.581f,1.088f),r*rng(.587f,1.127f)};
        outcrop(g,rng,p,radii,tone(stone,rng(.764f,1.223f)),true);
    }
}

// Irregular leaf crowns use curved normals and per-vertex shade, so distant
// trees have soft edges without a single view-dependent card or alpha mask.
inline void crown(Builder g, Random& rng, Vec p, Vec radii, Coat c, int sides=7) {
    float phase=rng(0,turn);
    auto base=g.vertex(p-Y*radii.y,-Y,tone(c,.57f));
    auto apex=g.vertex(p+Y*radii.y, Y,tone(c,1.286f));
    for(int i=0;i<sides;++i){
        float angle=phase+turn*(i+rng(-.228f,.228f))/sides;
        Vec v=spoke(angle);
        float breadth=rng(.684f,1.241f);
        auto edge=[&](Vec radial, float y, float r, float light){
            Vec d=radial*(r*breadth)+Y*y;
            Vec q{radii.x*d.x,radii.y*d.y,radii.z*d.z};
            return g.vertex(p+q,unit(d),tone(c,light));
        };
        float y0=rng(-.743f,-.211f), y1=rng(.163f,.748f);
        auto a=edge(v,y0,1.f,rng(.659f,.983f));
        auto b=edge(v,y1,.878f,rng(.838f,1.281f));
        auto j=i?a-2:a+2*(sides-1);
        g.tri(base,a,j);
        g.quad(j,a,b,j+1);
        g.tri(j+1,b,apex);
    }
}

// Small layered leaf sprays break up the spherical outline at eye level.
// Each cluster has a branching shape and a light and shaded face.
inline void spray(Builder g, Random& rng, Vec center, float radius, Coat leaf, int count) {
    float phase=rng(0,turn);
    for(int i=0;i<count;++i){
        Vec d=spoke(phase+i*2.39996f), sideway=cross(d,Y);
        float y=rng(-.548f,.747f), r=std::sqrt(1-y*y);
        Vec base=center+(d*(r*.763f)+Y*(y*.714f))*radius;
        Vec branch=base+(d*.337f+Y*.116f)*radius;
        auto c=tone(leaf,rng(.812f,1.246f));
        for(float s:{-1.f,0.f,1.f}){
            Vec a=base+sideway*(s*.057f*radius);
            Vec b=branch+sideway*(s*.181f*radius);
            Vec tip=b+(d*rng(.144f,.429f)+sideway*(s*.173f)-Y*.312f)*radius;
            Vec left=b-sideway*(.109f*radius), right=b+sideway*(.119f*radius);
            Vec under=Y*(radius*.026f);
            g.triangle(a,b,left,c);
            g.triangle(a,right,b,tone(c,.937f));
            g.triangle(left,right,tip,tone(c,1.067f));
            g.triangle(a-under,left-under,right-under,tone(c,.777f));
            g.triangle(right-under,left-under,tip-under,tone(c,.811f));
        }
    }
}

inline void tree(Builder g, Random& rng, Vec foot, float h, bool detail=false,
                 Coat color=broadleaf) {
    Vec start=foot-Y*.24f;
    Vec bend=start+Vec{rng(-.039f,.039f),.238f,rng(-.036f,.036f)}*h;
    g.rod(start,bend,h*.032f,bark,7,h*.024f,false);
    float seed=rng(0,turn);
    Coat foliage=tone(color,rng(.72f,1.142f));
    int count=detail?7:4;
    for(int i=0;i<count;++i){
        float angle=seed+i*2.39996f;
        Vec delta=spoke(angle);
        float height=i?rng(.319f,.478f):.591f;
        float length=i?rng(.149f,.306f):0;
        Vec end=bend+(delta*length+Y*height)*h;
        g.rod(bend,end,h*.019f,bark,5,h*.007f,false);
        float radius=h*rng(.154f,.25f);
        Vec a=end+Y*(radius*.221f);
        auto leaf=tone(foliage,rng(.923f,1.139f));
        crown(g,rng,a,{radius,radius*.612f,radius},leaf);
        if(!detail) {
            for(int k=0;k<4;++k){
                Vec b=a+(spoke(k*2.4f+seed)*.661f+Y*rng(-.152f,.529f))*radius;
                auto shade=tone(leaf,rng(.849f,1.137f));
                crown(g,rng,b,Vec{.526f,.363f,.549f}*radius,shade,5);
                spray(g,rng,b,radius*.491f,shade,2);
            }
            continue;
        }
        for(int j=0;j<5;++j){
            Vec o=spoke(j*turn/5+angle);
            Vec b=a+o*(radius*.795f)+Y*(radius*rng(-.285f,.483f));
            auto shade=tone(leaf,rng(.812f,1.119f));
            crown(g,rng,b,Vec{.672f,.58f,.553f}*radius,shade,5);
            spray(g,rng,b,radius*.712f,shade,7);
        }
    }
}

// Curved leaf stems divide into narrow paired blades. No billboard rotation is
// required on approach or when looking back from the other side of the pier.
inline void palm(Builder g, Random& rng, Vec base, float h, int leaves=16) {
    Vec mid=base+Vec{.029f,.56f,.043f}*h, head=base+Y*h;
    g.rod(base,mid,.03f*h,bark,8,.022f*h);
    g.rod(mid,head,.022f*h,tone(bark,1.184f),8,.027f*h);
    for(int i=0;i<6;++i){
        Vec p=head-Y*(.077f+i*.115f);
        g.rod(p-Y*.059f,p,h*.031f,tone(bark,1.24f),8,h*.028f,false);
    }
    float phase=rng(0,turn);
    for(int i=0;i<leaves;++i){
        Vec direction=spoke(phase+i*2.39996f), sideway=cross(direction,Y);
        float upper=float(i)/leaves;
        float reach=h*rng(.352f,.501f)*(1-.526f*upper);
        float rise=h*(.188f+.18f*upper);
        float fall=h*(.507f-.387f*upper);
        auto stem=[&](float t){
            return head+direction*(reach*t)+Y*(rise*t-fall*t*t);
        };
        Coat c=tone({0x55773f,Leaf},rng(.853f,1.329f));
        for(int j=0;j<7;++j){
            float t=j/7.f;
            Vec a=stem(t), b=stem(t+1/7.f);
            g.beam(a,b,.016f,.021f,c);
            if(j==0)continue;
            float w=h*.084f*std::sin((t+.127f)*turn*.433f);
            for(float s:{-1.f,1.f}){
                Vec tip=b+sideway*(s*w)+direction*(w*.64f)-Y*(w*.505f);
                auto leaf=tone(c,s>0?1.13f:.921f);
                leafFace(g,a,b,tip,leaf);
            }
        }
    }
}

// Coastal undergrowth at the feet of trunks and around the edge of landings.
inline void broadLeaves(Builder g, Random& rng, Vec p, float scale, int count=32) {
    for(int i=0;i<count;++i){
        Vec d=spoke(i*2.4f), sideway=cross(d,Y);
        float len=rng(.426f,1.12f)*scale;
        Vec start=p+d*(len*.09f);
        Vec center=start+(d*.47f+Y*rng(.57f,1.18f))*len;
        Vec tip=center+(d*.611f-Y*.217f)*len;
        auto color=tone({0x638149,Leaf},rng(.691f,1.228f));
        frond(g,start,center,tip,sideway*(.117f*len),color);
    }
}

} // namespace chaochi::site
