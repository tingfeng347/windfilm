#pragma once
#include "station_pier.hpp"

namespace chaochi::site {

// A station plate is part of the real geometry. Only this quad uses the red
// and blue bytes as UV coordinates for the caller's station-name texture.
inline void signboard(Builder g, Vec p, float width=.93f) {
    float h=width/2.4f;
    g.box(p,{width+.04f,h+.04f,.044f},iron,.012f);
    g.box(p+Z*.022f,{width+.019f,h+.018f,.023f},enamel,.006f);
    p=p+Z*.0345f;
    Vec a=X*(width*.5f),b=Y*(h*.5f);
    auto i=g.vertex(p-a-b,Z,{0x0000ff,StationSign});
    g.vertex(p+a-b,Z,{0xff00ff,StationSign});
    g.vertex(p+a+b,Z,{0xff0000,StationSign});
    g.vertex(p-a+b,Z,{0x000000,StationSign});
    g.quad(i,i+1,i+2,i+3);
    for(float u:{-1.f,1.f})for(float v:{-1.f,1.f}){
        Vec q=p+X*((width*.5f-.025f)*u)+Y*((h*.5f-.025f)*v);
        g.rod(q,q+Z*.005f,.017f,oxide,9);
        bolt(g,q+Z*.005f,Z,.008f);
    }
}

inline void bulkheadLamp(Builder g, Vec p) {
    g.rod(p,p+Z*.054f,.101f,iron,12);
    g.rod(p,p+Z*.257f,.03f,iron,9);
    Vec q=p+Z*.257f;
    g.rod(q-Y*.065f,q,.052f,iron);
    g.rod(q-Y*.118f,q-Y*.055f,.164f,iron,18,.081f);
    g.rod(q-Y*.318f,q-Y*.123f,.069f,{0xffd084,Light},16,.093f);
    g.rod(q-Y*.334f,q-Y*.307f,.061f,iron,12,.086f);
    for(float d:{.122f,.225f})g.ring(q-Y*d,Y,.110f,.008f,iron,16,5);
    for(int i=0;i<6;++i){
        float angle=turn*i/6;
        Vec r=X*std::cos(angle)+Z*std::sin(angle);
        g.cable(q+r*.108f-Y*.117f,q+r*.108f-Y*.221f,q+r*.112f-Y*.313f,
                q+r*.048f-Y*.33f,.006f,iron,4,4);
    }
}

inline void windowFrame(Builder g, Vec p, float w, float h, Coat frame, int panes=3) {
    Coat glass{0x41575e,Glass};
    g.box(p,{w+.126f,h+.146f,.07f},tone(frame,.52f));
    for(int i=0;i<panes;++i){
        float ww=w/panes;
        Vec mid=p+X*(ww*(i+.5f)-w*.5f)+Z*.041f;
        g.panel(mid,X*ww,Y*h,tone(glass,i%2?.92f:1.18f));
    }
    for(int j=0;j<=panes;++j)
        g.box(p+X*(w*(float(j)/panes-.5f))+Z*.044f,{.052f,h+.11f,.061f},frame);
    for(float v:{-.5f,.058f,.5f})
        g.box(p+Y*(h*v)+Z*.076f,{w+.114f,.047f,.046f},frame);
    g.box(p-Y*(h*.5f+.058f)+Z*.068f,{w+.18f,.054f,.18f},tone(frame,.83f));
}

inline void crate(Builder g, Vec p, Coat finish) {
    g.box(p+Y*.016f,{.53f,.032f,.36f},finish);
    for(float side:{-.244f,.244f}) {
        g.box(p+Vec{side,.162f,0},{.036f,.304f,.355f},finish);
        for(float z:{-.155f,.155f})g.box(p+Vec{side,.16f,z},{.061f,.322f,.045f},tone(finish,.8f));
    }
    for(float z:{-.177f,.177f}) for(int i=0;i<4;++i)
        g.box(p+Vec{0,.053f+.071f*i,z},{.54f,.052f,.028f},finish);
}

// Bifacial leaves, each folded along its midrib to pick up grazing light.
inline void leafFace(Builder g, Vec a, Vec b, Vec c, Coat m) {
    if(cross(b-a,c-a).y<0)std::swap(b,c);
    Vec under=Y*.006f;
    g.triangle(a,b,c,m);
    g.triangle(a-under,c-under,b-under,tone(m,.83f));
}

inline void frond(Builder g, Vec start, Vec middle, Vec tip, Vec span, Coat c) {
    for(float s:{1.f,-1.f}){
        Vec rim=middle+span*s-Y*(.32f*std::sqrt(dot(span,span)));
        auto m=tone(c,s>0?1.f:.86f);
        leafFace(g,start,rim,middle,m);
        leafFace(g,middle,rim,tip,m);
    }
}

inline void planter(Builder g, Vec p, bool flowers) {
    Coat clay{0xaa6e50,Brick};
    g.rod(p,p+Y*.337f,.144f,clay,12,.217f);
    g.rod(p+Y*.285f,p+Y*.356f,.218f,tone(clay,1.15f),12,.223f);
    g.rod(p+Y*.352f,p+Y*.360f,.197f,{0x44392f,Rock},12);
    Random rng{940};
    for(int i=0;i<29;++i){
        float a=2.39996f*i, len=rng(.125f,.356f);
        Vec radial{std::sin(a),0,std::cos(a)};
        Vec base=p+Y*.357f+radial*.07f;
        Vec b=base+Y*rng(.213f,.626f)+radial*len;
        g.rod(base,b,.0065f,{0x516c35,Leaf},4);
        frond(g,base+(b-base)*.57f,b,b+radial*.174f-Y*.07f,cross(radial,Y)*.059f,
              tone({0x69873f,Leaf},rng(.68f,1.35f)));
        if(flowers&&i%2) {
            g.rod(b,b+Y*.059f,.042f,tone({0xcf5c57,Leaf},rng(.89f,1.08f)),5,.03f);
            g.rod(b+Y*.058f,b+Y*.067f,.014f,{0xf0c985,Leaf},5);
        }
    }
}

// Floor is the Y origin of this frame. The ridge runs parallel to local Z.
inline void pitchedRoof(Builder g, float width, float depth, float eave, float rise,
                        Coat wall, Coat covering, bool detailed=false) {
    Vec apex=Y*(eave+rise);
    float x=width*.5f,z=depth*.5f;
    for(float s:{1.f,-1.f}){
        g.triangle({-x*s,eave,z*s},{x*s,eave,z*s},{0,eave+rise,z*s},wall);
        Vec edge={s*(x+.208f),eave-.208f*rise/x,0};
        Vec span=Z*(z+.264f);
        g.beam(edge,apex,depth+.528f,.086f,covering);
        for(float end:{1.f,-1.f})
            g.beam(edge+span*end,apex+span*end,.067f,.152f,tone(covering,.76f));
        if(detailed){
            for(float d=-z-.23f;d<=z+.22f;d+=.097f){
                Vec ridge=Z*d+Y*.053f;
                g.beam(edge+ridge,apex+ridge,.036f,.024f,tone(covering,1.081f));
            }
            g.rod(edge-span,edge+span,.069f,zinc,10);
            g.rod(edge-span+Z*.196f,edge-span+Z*.196f-Y*(eave+.257f),.058f,zinc,10);
        }
    }
    g.box(apex+Y*.049f,{.124f,.104f,depth+.601f},tone(covering,.90f));
}

inline void plankSupport(Builder g, Vec p, float width, float depth) {
    g.box(p-Y*.087f,{width,.174f,depth},pile);
    for(float x:{-.43f,0.f,.43f}){
        Vec base=p+X*(x*width);
        g.box(base-Y*.207f,{.176f,.196f,depth+.10f},tone(pile,.69f));
        for(float z:{-.45f,0.f,.45f}){
            Vec leg=base+Z*(depth*z);
            g.rod(leg-Y*6,leg-Y*.22f,.117f,tone(pile,.844f),7,-1,false);
            g.beam(leg-Y*1.088f,leg+Vec{0,-.208f,z>0?-.835f:.835f},.11f,.112f,pile);
        }
    }
}

} // namespace chaochi::site
