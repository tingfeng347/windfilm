#pragma once
#include "mesh.hpp"
#include "shared.h"
constexpr int JOINTS=512;
using Poses=std::array<Frame,JOINTS>;
inline int stageFor(float t){return t<6?STREET:t<11?CLOSE:t<17?ORBIT:t<24?CLIMB:RING;}
enum Rig { PARASOL=1, PEARL=2 };
