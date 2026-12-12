#pragma once
#include "sparks.hpp"
#include "catwalk.hpp"
namespace engine {void manifold();}
namespace workshop {

void build(){
    engine::manifold();embers::build();caretaker::build();shop::kit();shop::cabinet();shop::ratchet();
    scaffold::deck();scaffold::cabinetStand();scaffold::lamp();
}
void pose(Shot &s,Poses &p){
    embers::pose(s,p);caretaker::pose(s,p);shop::moveProps(s,p);s.working=q(scaffold::bulb,1);
}
}
