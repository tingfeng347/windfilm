#pragma once
#include "station_taimiu.hpp"
#include "station_taio.hpp"
#include "station_taipo.hpp"
#include "station_tsim.hpp"
#include "station_waglan.hpp"
#include <stdexcept>
#include <string_view>

namespace chaochi {

// Camera poses and architectural context are illustrative. The station
// location, time, level, ticks and missing-data state come from the caller.
// Scene orientation: -Z faces water, +Z leads to shore. The deck is y=4.35.
// The close camera tracks a nominal 3.4 m reading, translated by the caller.
inline Station makeStation(std::string_view id) {
    using namespace site;
    Station s{};
    // Build directly into the two export meshes. Repeated vector growth on
    // the six-figure vertex streams otherwise duplicates the largest buffers.
    s.mesh.vertices.reserve(236000);
    s.mesh.indices.reserve(360000);
    Builder g{s.mesh},water{s.afloat};
    constexpr float eye=5.947f;
    s.close={{.39f,3.65f,1.41f},{.175f,3.528f,0},28.4f};
    s.walkMin={-2.477f,eye,1.55f};
    s.walkMax={-1.123f,eye,12.9f};
    if(id=="tai_o"){
        jetty(g,true,4);
        taiO(g,water);
        s.aerial={{7.4f,10.8f,15.3f},{-2.74f,4.91f,2.35f},44.f};
        s.reverse={{-11.f,4.86f,-7.428f},{-1.91f,4.83f,3.21f},42.f};
        s.walk={{-1.144f,eye,7.731f},{-.371f,5.35f,0},46.f};
    }else if(id=="qby"){
        jetty(g,false,2);
        quarryBay(g,water);
        s.aerial={{9.8f,12.4f,16.3f},{-4.1f,4.763f,2.35f},45.f};
        s.reverse={{-10.953f,4.912f,-10.6f},{-2.32f,5.827f,2.407f},40.f};
        s.walk={{-1.144f,eye,7.73f},{-1.12f,5.04f,.04f},43.f};
    }else if(id=="tai_po"){
        jetty(g,false,3);
        taiPoKau(g,water);
        s.aerial={{10.819f,12.676f,14.7f},{-4.641f,5.823f,2.4f},43.f};
        s.reverse={{-12.138f,5.79f,-11.58f},{-4.295f,6.037f,3.521f},42.f};
        s.walk={{-1.144f,eye,7.527f},{-1.12f,5.173f,.04f},42.f};
    }else if(id=="tsim"){
        jetty(g,true,2);
        tsimBeiTsui(g);
        s.aerial={{8.128f,13.772f,14.619f},{-3.436f,6.461f,2.5f},44.f};
        s.reverse={{-9.997f,5.711f,-11.615f},{-3.277f,7.133f,2.68f},44.f};
        s.walk={{-1.144f,eye,7.801f},{-1.146f,5.274f,.04f},43.f};
    }else if(id=="sp"){
        jetty(g,false,2);
        shekPik(g,water);
        s.aerial={{10.668f,11.684f,18.414f},{-4.061f,5.283f,2.869f},41.f};
        s.reverse={{-9.523f,4.752f,-11.168f},{-2.149f,5.016f,4.36f},41.f};
        s.walk={{-1.144f,eye,7.876f},{-1.35f,5.164f,.04f},43.f};
    }else if(id=="tai_miu"){
        jetty(g,false,2);
        taiMiuWan(g,water);
        s.aerial={{8.537f,11.741f,15.119f},{-2.482f,4.96f,2.044f},43.f};
        s.reverse={{-7.285f,5.86f,-12.76f},{-1.674f,5.162f,4.221f},36.f};
        s.walk={{-1.144f,eye,7.762f},{-.973f,5.078f,.04f},43.f};
    }else if(id=="wag"){
        waglan(g);
        s.aerial={{-15.154f,14.552f,-8.914f},{-4.656f,5.401f,3.233f},43.f};
        s.reverse={{8.339f,5.56f,-13.727f},{-4.211f,7.05f,4.08f},48.6f};
        s.walk={{-1.144f,eye,6.414f},{-1.134f,5.142f,.04f},44.f};
    }else{
        throw std::invalid_argument("Unknown tide station");
    }
    instrument(g);
    return s;
}
} // namespace chaochi
