#pragma once
#include "suit.hpp"
#include "hand.hpp"

namespace contacts {
constexpr int before=7, after=3;
constexpr int span=before+GAP_ONE+GAP_TWO+after+1;
using Measurements=std::array<float,span>;

Shot midFrame(int frame) {
    return camera(frame+.24f,4032,1728,0,0,0,0);
}

Measurements glove() {
    Measurements m;
    suit::build();
    std::vector<V> glove;
    for(auto& v:verts) if(int(v.a.z)==suit::GLOVE) glove.push_back(v.p.xyz());
    if (glove.empty()) throw std::runtime_error("Missing glove geometry");
    verts.clear();
    inds.clear();
    for(int i=0;i<span;i++){
        Poses bones{};
        suit::pose(midFrame(HUMAN_CALL-before+i),bones);
        m[i]=INFINITY;
        for(auto p:glove) m[i]=std::min(m[i],bones.f[suit::GLOVE](p).y);
    }
    return m;
}

Measurements finger(windfilm::GPU& gpu) {
    // Use the rendered skin vertices, not the control points.
    hand::skin();
    std::vector<V> pad;
    for(auto& v:verts) if(v.p.x<4 && fabsf(v.p.z)<2.8f) pad.push_back(v.p.xyz());
    if (pad.empty()) throw std::runtime_error("Missing fingertip geometry");
    std::array<Shot,span> shots;
    for(int i=0;i<span;i++) shots[i]=midFrame(OCEAN_CALL-before+i);

    std::vector<float> distances(pad.size()*span);
    gpu.compute("probe",{gpu.storage(26,shots.data(),span),gpu.storage(27,pad.data(),pad.size())},
                28,distances,uint32_t((pad.size()+63)/64),span);
    Measurements m;
    for (int i=0; i<span; ++i) {
        auto start=distances.begin()+i*pad.size();
        m[i]=*std::min_element(start,start+pad.size());
    }
    return m;
}

void report(const Measurements& m,int start,float limit) {
    std::vector<int> hits;
    for (int i=1; i<span-1; ++i) {
        if (!std::isfinite(m[i])) throw std::runtime_error("Invalid contact measurement");
        if (m[i]<limit && m[i]<m[i-1] && m[i]<m[i+1]) hits.push_back(i);
    }
    if (hits!=std::vector<int>{before,before+GAP_ONE,before+GAP_ONE+GAP_TWO})
        throw std::runtime_error("Contact minima do not match the score");
    printf("[");
    for (int i:hits) {
        printf("%s{\"frame\":%d,\"distance_m_before_at_after\":[%.6f,%.6f,%.6f]}",
               i==hits.front()?"":",",start-before+i,m[i-1],m[i],m[i+1]);
    }
    printf("]");
}

void check(windfilm::GPU& gpu) {
    static_assert(OCEAN_CALL+GAP_ONE+GAP_TWO==CUT_BLACK);
    auto calls=glove();
    auto replies=finger(gpu);
    printf("{\n  \"glove_lowest_y\": ");
    report(calls,HUMAN_CALL,.001f);
    printf(",\n  \"finger_to_glove_contact_point\": ");
    report(replies,OCEAN_CALL,.6f);
    printf(",\n  \"first_black_frame\": %d\n}\n",CUT_BLACK);
}
} // namespace contacts
