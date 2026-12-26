#pragma once
#include "station_mesh.hpp"
#include <ostream>

// Regional aids to orientation, assembled in the same east / south frame as
// the terrain. Approximate alignments and profiles, no traffic observations.
namespace chaochi::map {
using namespace site;
inline void crossing(Builder g) {
    constexpr Coat porcelain{0xe3ded2}, steel{0x8e9aa0,Metal}, cable{0xe2e1d8};
    // Ma Wan to Tsing Yi. Main span 1377 m, side spans 495 and 288 m.
    g.box({-103.5f,65,0},{2160,12,41},steel);
    g.box({-103.5f,72,0},{2160,2.2f,41.8f},{0x686e70});
    for(float side:{-1.f,1.f}){
        float z=side*20.f;
        g.box({-103.5f,74,z},{2160,2.1f,1.4f},porcelain);
        g.box({-103.5f,61,z},{2160,3.7f,2.5f},porcelain);
        for(float x:{-688.5f,688.5f}){
            g.box({x,6,z},{44,19,31},steel);
            g.beam({x,10,z*1.17f},{x,206,z},14,18,porcelain);
            if(side>0)for(float h:{54.f,113.f,159.f,196.f})
                g.box({x,h,0},{11,8,44},porcelain);
        }
        auto point=[&](float t){return Vec{688.5f*t,88+118*t*t,z};};
        Vec p=point(-1);
        for(int i=1;i<=44;++i){
            Vec q=point(i/22.f-1);
            g.rod(p,q,1.84f,cable,6);
            if(i<44)g.rod({q.x,74,z},q,1.1f,porcelain,4);
            p=q;
        }
        for(float s:{-1.f,1.f}){
            float end= s<0?495.f:288.f;
            g.rod({688.5f*s,206,z},{(688.5f+end)*s,65,z},1.83f,cable,6);
            for(int j=1;j<=4;++j){
                float x=(688.5f+end*.2f*j)*s;
                g.rod({x,74,z},{x,206-28.2f*j,z},1.12f,porcelain,5);
            }
        }
    }
    for(float x:{-1140.f,-954.f,-820.f,790.f,907.f,973.f}){
        g.box({x,26,0},{13,66,32},steel);
        g.box({x,55,0},{17,8,42},porcelain);
    }
}

inline void strip(Builder g) {
    // Keep the footprint of the published terrain. Only the existing two
    // strips in that grid are outlined. This is not an aerodrome chart.
    g.box({0,5.5f,0},{3810,10,83},{0x6f7679});
    g.box({0,5.5f,-149},{3780,9,31},{0x9d9b8d});
    for(float z:{-36.f,36.f})g.box({0,10.5f,z},{3800,.7f,3.2f},{0xf3edd9});
    for(int k=-15;k<=15;++k)g.box({k*117.f,10.5f,0},{67,.76f,5.4f},{0xefece4});
    for(int k=-4;k<=4;++k)g.box({k*412.f,9.7f,-93},{27,.95f,135},{0xa39b85});
}

inline void ship(Builder g,std::uint32_t seed) {
    constexpr Coat hull{0x334048}, shell{0xe9e5d4};
    g.box({0,6,0},{297,21,43},hull);
    g.box({0,2,0},{298,5,44},{0x943e2e});
    for(float s:{-1.f,1.f}){
        g.face({148.5f,-4,s*21.5f},{177,-4,0},{184,17,0},{148.5f,16.5f,s*21.5f},hull);
    }
    g.triangle({148.5f,16.6f,-21.5f},{148.5f,16.6f,21.5f},{184,17,0},hull);
    g.box({-114,31,0},{28,33,31},shell);
    g.box({-114,46,0},{33,7,45},shell);
    g.box({-114,46,0},{34,3,46},{0x5f706e});
    g.box({-136,30,0},{12,31,14},{0xa54533});
    constexpr std::uint32_t colors[]={0x964733,0x415e70,0x57736b,0xb28047,0xd8d8cb,0xb45537};
    Random rand{seed};
    for(int i=0;i<10;++i)for(int j=-1;j<=1;++j){
        if(rand()>.9f)continue;
        float h=rand(8,19);
        g.box({-83+i*23.2f,16.5f+h*.5f,j*13.f},{22,h,12.3f},{colors[rand.state%6]});
    }
}

inline void channel(Mesh& m,std::ostream& tiles){
    auto tile=[&](int x,int z,float yaw,auto generate){
        auto first=m.indices.size();
        generate(Builder{m}.placed({float(x),0,float(z)},yaw));
        tiles<<",["<<x<<','<<z<<','<<first<<','<<m.indices.size()-first<<']';
    };
    tile(-6340,448,.312f,crossing);
    tile(-22922,4336,.3314f,strip);
    tile(-22600,5854,.3314f,strip);
    // Static scenery, independent of the observed gauges.
    constexpr int locations[][3]={
        {-3285,6630,73},{-3916,4820,71},{-1600,5620,81},{-5850,9580,109},
        {-5163,11100,106},{-6275,12950,89},{-7560,14000,72},{-5848,15419,75},
        {-5997,16771,58},{-4580,18636,43},{-3401,19400,15},{-8085,21047,58},
        {-1215,20905,-3},{5487,19650,-28},{7800,20650,-27},{8495,19320,-14},
        {-13648,19077,-4},{-15112,21111,-1},{18850,14950,-41},{23109,12104,-74}};
    for(auto& p:locations)tile(p[0],p[1],turn*(p[2]/360.f),[&](Builder g){ship(g,std::uint32_t(p[0]));});
}
} // namespace chaochi::map
