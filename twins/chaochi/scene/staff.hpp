#pragma once
#include "station_mesh.hpp"

namespace chaochi {
// The cm marks are actual geometry in both the web and the exported models.
// Keep the front surface near z=0. A row supplies the marker, never the paint.
inline Mesh makeStaff() {
    using namespace site;
    constexpr Coat white{0xf6f1de,14}, ink{0x162328,14}, red{0xb33828,14};
    Mesh staff;
    Builder g{staff};
    g.box({0,1.65f,-.004f},{.240f,5.3f,.010f},white,.002f);
    auto print=[&](float x,float y,float width,float height,Coat c){
        g.panel({x,y,.00165f},X*width,Y*height,c);
    };
    // Digits use a small stencil cut from a single sheet of enamel.
    auto digit=[&](int d,float x,float y, Coat c) {
        constexpr int mask[]={0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f};
        constexpr float r=.012f, t=.0059f;
        for(int k=0;k<7;++k){
            if(!(mask[d] & (1<<k))) continue;
            if(k%3==0) print(x,y+(k==0?2:k==3?-2:0)*r,2*r,t,c);
            else print(x+(k<3?r:-r),y+(k==1||k==5?r:-r),t,2*r-t*.71f,c);
        }
    };
    for(int cm=-99;cm<430;++cm){
        float y=cm*.01f;
        Coat c=cm%50==0?red:ink;
        float w=cm%10==0?.062f:cm%5==0?.043f:.024f;
        print(-.118f+w*.5f,y,w,cm%10==0?.006f:.0038f,c);
        if(cm%10) continue;
        if(cm<0) print(-.039f,y,.017f,.005f,ink);
        digit(std::abs(cm)/100,-.007f,y,c);
        print(.018f,y-.022f,.008f,.008f,c);
        digit((std::abs(cm)/10)%10,.046f,y,c);
        print(.10f,y,.036f,.006f,c);
    }
    for(int dm=-10;dm<43;++dm){
        for(int j=0;j<5;++j){
            float y=dm*.1f+(2*j+1)*.01f;
            float w=j%2==0?.034f:.012f;
            print(.118f-w*.5f,y,w,.009f,dm%2?ink:red);
        }
    }
    return staff;
}
} // namespace chaochi
