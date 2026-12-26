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
    // Single-stroke painted figures, 4.5 cm high. Label the upper side of
    // each decimetre rule so the measured height stays legible at the water.
    auto digit=[&](int d,float x,float y,Coat c) {
        constexpr const char* strokes[]={
            "0307193:6:8997938160301103",
            "184:5:50 1090",
            "082:6:899786110090",
            "082:6:8998866535 65849281602002",
            "707:6:0393",
            "9:1:053666859492702002",
            "896:4:290603113060819385663604",
            "0:9:995530",
            "351608193:6:8998866535140211306081928465",
            "113050719497896:3:190715346496"
        };
        // Coordinates use a compact 10 by 11 grid, with ':' denoting ten.
        auto stroke=[&](const char* text) {
            Vec last{};
            bool start=true;
            while(*text){
                if(*text==' '){ ++text; start=true; continue; }
                float px=(*text++-'0'-4.5f)*.00312f;
                float py=(*text++-'0'-5.f)*.00425f;
                Vec v{x+px,y+py,.00165f};
                if(!start){
                    Vec dir=unit(v-last);
                    Vec right=dir*.00162f, up=cross(Z,dir)*.00257f;
                    g.face(last-right-up,v+right-up,v+right+up,last-right+up,c);
                }
                start=false;
                last=v;
            }
        };
        stroke(strokes[d]);
    };
    for(int cm=-99;cm<430;++cm){
        float y=cm*.01f;
        Coat c=cm%50==0?red:ink;
        float w=cm%10==0?.062f:cm%5==0?.043f:.024f;
        print(-.118f+w*.5f,y,w,cm%10==0?.006f:.0038f,c);
        if(cm%10) continue;
        float label=y+.034f;
        if(cm<0) print(-.041f,label,.015f,.005f,ink);
        digit(std::abs(cm)/100,-.008f,label,c);
        print(.018f,label-.020f,.0067f,.0067f,c);
        digit((std::abs(cm)/10)%10,.045f,label,c);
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
