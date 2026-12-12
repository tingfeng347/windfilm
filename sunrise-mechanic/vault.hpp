#pragma once
#include "habitat.hpp"
#include "gantry.hpp"
namespace vault {
void build(){
    workshop::build();support();hatch();
    { Scope a({});channel=701;habitat::landscape(); }
    { Scope a({});channel=702;habitat::superstructure();habitat::lightEngine(); }
}
void pose(Shot &s,Poses &p){
    workshop::pose(s,p);float t=s.time.x;
    p[ORRERY]=turn(Z,(t-22.f)*.19f,habitat::sunCentre);
    s.stage.z=ease(22.135f,23.52f,t);
    s.stage.w=ease(22.348f,25.266f,t);
}
}
