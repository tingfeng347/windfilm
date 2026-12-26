#pragma once
#include "station_fittings.hpp"

namespace chaochi::site {

inline constexpr Coat whitewash{0xe6e5dc,Concrete}, paleSteel{0xa6b3b4,Metal},
    blueSteel{0x4d686e,Metal}, basalt{0x6b6961,Rock}, tarred{0x3c403d,Rubber};

// a and b lie on the walking surface. Intermediate uprights follow the slope.
// At corners only the first rail supplies the common post and steel shoe.
enum class SharedPost { None, Start, End, Both };
inline void handrail(Builder g, Vec a, Vec b, int bays, Coat m=zinc,
                     SharedPost shared=SharedPost::None, float h=1.064f) {
    int first=shared==SharedPost::Start||shared==SharedPost::Both?1:0;
    int last=shared==SharedPost::End||shared==SharedPost::Both?bays-1:bays;
    for(int i=first;i<=last;++i){
        Vec p=a+(b-a)*(float(i)/bays);
        g.rod(p-Y*.051f,p+Y*h,.034f,m,7);
        g.box(p+Y*.014f,{.108f,.04f,.113f},tone(m,.72f));
    }
    for(float y:{.437f,.737f,1.f})
        g.rod(a+Y*(h*y),b+Y*(h*y),y==1.f?.039f:.026f,m,8);
}

// A vertical service ladder, held off the wall by steel brackets. Top returns
// run over the parapet, so the two handholds also read in a rooftop view.
inline void ladder(Builder g, Vec base, float height, float reach=.224f) {
    for(float x:{-.276f,.276f}){
        Vec p=base+X*x+Z*reach;
        g.rod(p,p+Y*(height+.523f),.029f,paleSteel);
        Vec q=p+Y*(height+.517f);
        g.cable(q,q+Y*.513f,q-Z*(reach+.183f)+Y*.503f,q-Z*(reach+.183f),
                .029f,paleSteel,10);
        g.rod(q-Z*(reach+.183f),p-Z*(reach+.183f)+Y*(height-.056f),.029f,zinc);
        for(float y=.413f;y<height-.16f;y+=1.483f){
            Vec r=p+Y*y;
            g.rod(r-Z*reach,r,.026f,zinc);
            g.box(r-Z*reach,{.132f,.162f,.038f},iron);
            for(float v:{-.048f,.048f})bolt(g,r-Z*(reach-.019f)+Y*v,Z,.009f);
        }
    }
    for(float y=.23f;y<height+.063f;y+=.284f){
        Vec p=base+Y*y+Z*reach;
        g.rod(p-X*.274f,p+X*.274f,.019f,paleSteel,7);
    }
}

inline void serviceDoor(Builder g, Vec p, Coat finish) {
    g.box(p+Y*1.12f,{1.211f,2.24f,.099f},tone(finish,.52f),.012f);
    g.box(p+Y*1.095f+Z*.048f,{1.059f,2.182f,.048f},tarred);
    for(float s:{-.5f,.5f}){
        Vec c=p+Vec{.53f*s,1.096f,.076f};
        for(float x:{-.237f,.237f})g.box(c+X*x,{.044f,2.146f,.049f},finish,.003f);
        for(float y:{-1.046f,0.f,.361f,1.044f})g.box(c+Y*y,{.517f,.053f,.061f},finish,.006f);
        for(int j=0;j<35;++j){
            Vec a=c+Y*(-1.004f+j*.059f)+Z*.005f;
            g.beam(a-Y*.023f+Z*.009f,a+Y*.027f-Z*.01f,.438f,.028f,finish);
        }
        g.box(c-Y*.055f+Z*.048f,{.481f,.066f,.032f},zinc);
    }
    Vec q=p+Vec{-.076f,1.088f,.115f};
    g.box(q,{.086f,.244f,.038f},iron,.007f);
    g.cable(q-Y*.085f,q-Y*.081f+Z*.104f,q+Y*.091f+Z*.104f,q+Y*.091f,.015f,inox);
    g.rod(q+Y*.078f,q+Y*.078f+Z*.056f,.019f,paleSteel);
    g.box(p+Y*.021f+Z*.089f,{1.236f,.046f,.182f},cement,.008f);
}

inline void solarArray(Builder g, Vec p, float scale=1) {
    Vec slope=unit(Vec{0,.35f,1}), normal=cross(slope,X);
    g.beam(p-slope*(scale*.518f),p+slope*(scale*.518f),1.57f*scale,.067f,inox);
    for(int j=0;j<6;++j)for(int i=0;i<9;++i){
        Vec q=p+normal*.035f+(X*((i-4)*.167f)+slope*((j-2.5f)*.16f))*scale;
        g.panel(q,slope*(scale*.155f),X*(scale*.161f),{0x334765,Glass});
    }
    for(float i:{-.438f,.438f}){
        Vec a=p+X*(i*scale);
        g.beam(a-slope*(.4f*scale),a-Y*.353f,.039f,.041f,zinc);
        g.beam(a+slope*(.4f*scale),a-Y*.353f,.039f,.041f,zinc);
    }
    g.box(p-Y*.351f,{1.13f*scale,.039f,.041f},iron);
}

inline void postLight(Builder g, Vec base, float h, bool solar=false) {
    g.rod(base,base+Y*h,.075f,enamel,12,.048f);
    g.rod(base,base+Y*.31f,.129f,paleSteel,10,.088f);
    g.rod(base,base+Y*.078f,.158f,iron,10);
    Vec p=base+Y*h;
    if(solar){
        solarArray(g,p+Y*.341f,.739f);
        g.cable(p-Y*.472f,p+Z*.284f-Y*.305f,p+Z*.428f-Y*.305f,p+Z*.626f-Y*.305f,
                .028f,paleSteel,8);
        Vec a=p-Y*.329f+Z*.72f;
        g.box(a,{.309f,.082f,.457f},whitewash,.026f);
        g.box(a-Y*.047f,{.264f,.031f,.361f},{0xffeac0,Light},.011f);
    } else {
        g.rod(p-Y*.103f,p,.087f,iron,12,.132f);
        constexpr float r=.186f;
        float last=.098f;
        for(int i=-5;i<6;++i){
            float u=(i+1)/6.f;
            float next=std::sqrt(1.005f-u*u)*r;
            g.rod(p+Y*((1+i/6.f)*r-.034f),p+Y*((1+u)*r-.034f),
                  last,{0xffedc3,Light},12,next,false);
            last=next;
        }
        g.rod(p+Y*.327f,p+Y*.357f,.064f,enamel,12,.024f);
    }
}

// Top of deck in p. Batter piles rake outwards, leaving the water visible
// between the supports. Cross-heads and longitudinal girders are separate.
inline void pierSlab(Builder g, Vec p, float w, float d, float rake, Coat supports=cement) {
    g.box(p-Y*.126f,{w,.252f,d},cement,.017f);
    for(float z:{-.384f,0.f,.384f}){
        Vec a=p+Z*(z*d)-Y*.341f;
        g.box(a,{w-.124f,.269f,.232f},tone(cement,.859f));
        for(float x:{-.381f,.381f}){
            Vec b=a+X*(x*w), c=b+X*(x*rake)-Y*6.034f;
            g.rod(c,b,.223f,supports,12);
            g.rod(b+(c-b)*.104f,b+(c-b)*.071f,.249f,tone(supports,.74f),12);
        }
    }
}

inline void walkway(Builder g, Vec start, float width, float length, Coat m=zinc) {
    int bays=int(std::ceil(length/2));
    for(int i=0;i<bays;++i){
        Vec p=start+Z*(length*(i+.5f)/bays);
        g.box(p-Y*.118f,{width,.236f,length/bays-.004f},cement);
        if(i%2==0){
            g.box(p-Y*.306f,{width,.244f,.246f},tone(cement,.74f));
            for(float x:{-.384f,.384f}){
                Vec b=p+X*(width*x);
                g.rod(b-Y*6.5f,b-Y*.307f,.155f,tone(cement,.862f),8);
            }
        }
    }
    for(float x:{-.5f,.5f}){
        Vec a=start+X*(x*(width-.164f));
        g.box(a+Z*(length*.5f)-Y*.219f,{.203f,.36f,length},tone(cement,.908f));
        handrail(g,a,a+Z*length,bays,m);
    }
}

inline void slatBench(Builder g, Vec p) {
    for(float x:{-.822f,.822f}) {
        Vec q=p+X*x;
        g.beam(q+Z*.184f,q+Z*.193f+Y*.426f,.073f,.063f,iron);
        g.beam(q-Z*.146f,q-Z*.312f+Y*.852f,.074f,.064f,iron);
        g.beam(q-Z*.246f+Y*.404f,q+Z*.251f+Y*.403f,.068f,.071f,iron);
        g.cable(q+Y*.408f+Z*.186f,q+Y*.722f+Z*.195f,q+Y*.61f,q+Y*.608f-Z*.232f,
                .023f,zinc,5,5);
    }
    for(int j=0;j<5;++j)
        g.box(p+Y*.449f+Z*(j*.094f-.179f),{2.124f,.037f,.082f},timber);
    for(int j=0;j<3;++j)
        g.box(p+Y*(.589f+.114f*j)-Z*(.213f+.023f*j),{2.124f,.099f,.046f},timber);
}

} // namespace chaochi::site
