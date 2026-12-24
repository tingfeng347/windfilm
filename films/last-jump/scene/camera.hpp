#include <numbers>
// World units are 40 m.  The camera travels in the ship's inertial frame.
using Q = windfilm::Vec4;
V unit(V a){return windfilm::normalized(a);}
V crossV(V a,V b){return windfilm::crossProduct(a,b);}
float ease(float a,float b,float t){float x=std::clamp((t-a)/(b-a),0.f,1.f);return x*x*(3-2*x);}
Q pack(V v,float w){return {v.x,v.y,v.z,w};}
struct Shot{ Q eye, right, up, ahead, light, lx, ly, info, time; };
Shot camera(float t, int width, int height, float jx, float jy){
    V p, dir;
    float tilt=0, lens=.70f, shake=0;
    // lens is the tangent of the horizontal half angle.
    if(t<3.25f){
        float a=t/3.25f;
        p={11.6f+3.4f*std::sin(2.4f*a)-4*ease(.66f,1.f,a),8.1f+2.6f*ease(.5f,1.f,a),-24+88*a};
        dir={-.49f+.31f*a,-.245f-.10f*a,-1};
        tilt=-.17f+.27f*a;
        lens=.845f;
    }else if(t<5){
        float a=(t-3.25f)/1.75f;
        p={103-11*a,33+4*a,73+6*a};
        dir=V{0,6,4}-p;
        lens=.535f;
        tilt=.105f-.035f*a;
    }else if(t<10){
        float a=(t-5)/5;
        p={56-36*a,25-9*a,105+11*a};
        dir={-.396f+.227f*a,-.116f+.063f*a,-1};
        lens=.688f-.052f*a;
        tilt=.095f-.14f*a;
    }else if(t<15){
        float a=t-10;
        float d=ease(10.65f,15.75f,t);
        p={12.2f-12.2f*ease(10.f,14.4f,t),5.1f+10.5f*d,82.f+3.7f*a+36*d};
        dir=V{0,3+4*d,47-66*d}-p;
        tilt=-.065f+.09f*ease(10.f,15.f,t);
        lens=.635f+.12f*d;
        shake=.0015f*ease(10.3f,12.f,t);
    }else if(t<23){
        float a=(t-15)/8;
        float s=std::sin(float(std::numbers::pi)*a);
        p={s*(22*std::sin(a*6.f+.72f)),15.5f+8*std::sin(7*a),136-33*s+32*ease(.57f,1.f,a)};
        dir=V{0,7-5*s,-19+37*s}-p;
        tilt=.025f+.17f*std::sin(a*7.85f);
        lens=.755f+.075f*s;
        shake=.0011f+.0011f*a;
    }else if(t>=27){
        float u=(t-27)/3;
        float drift=(1.22f-.22f*u)*u;
        p={-3+4*drift,74+67*drift,236+150*drift};
        dir=V{0,26+13*drift,-100}-p;
        lens=.85f+.11f*drift;
        tilt=.009f*(1-drift);
    }else{
        float u=(t-23)/7;
        float a=std::max(t-26.68f,0.f)/3.32f;
        float d=a*a*(2-a);
        p={-28+29*u,18+12*u+23*d,144+45*u+180*d};
        dir=V{0,16+13*u+7*d,-35}-p;
        tilt=-.07f+.083f*u;
        lens=.624f+.102f*d;
    }
    dir=unit(dir);dir.x+=shake*sinf(t*40);dir.y+=shake*cosf(51*t);dir=unit(dir);
    V right=unit(crossV(dir,V{0,1,0})), up=unit(crossV(right,dir));
    right=cosf(tilt)*right+sinf(tilt)*up; up=unit(crossV(right,dir));
    V sun=unit(V{.24,.32,-1.f});
    if(t>=15&&t<23) sun=unit(V{cosf(t*1.57f),sinf(t*1.57f),-.46f});
    if(t>=23) sun=unit(V{-.30,.115,-1});
    V sx=unit(crossV(sun,V{0,1,0})), sy=crossV(sx,sun);
    return {pack(p,lens),pack(right,float(height)/width),pack(up,t),pack(dir,1),pack(sun,1),pack(sx,0),pack(sy,0),Q{float(width),float(height),jx,jy}, Q{t,float(int(t*24)),0,0}};
}
