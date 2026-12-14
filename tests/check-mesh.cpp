#include "mesh.hpp"
#include <bit>

// Web exports serialize all 16 bytes of each aligned bone vector.
static_assert(std::bit_cast<std::array<float,4>>(V{1,2,3})[3] == 0.f);

int main() {
    Frame a=move({1,2,3})*turn(Z,Pi*0.5f);
    if (len(a(X)-V{1,3,3})>1e-5f) return 1;
    {
        Scope scoped(a,2);
        channel=0.75f;
        point(X,Y,9,0.5f,{0,1});
    }
    const auto& v=verts.front();
    if (len(v.p.xyz()-V{1,3,3})>1e-5f || len(v.n.xyz()+X)>1e-5f) return 2;
    if (v.p.w!=9 || v.n.w!=0.5f || v.a.z!=2 || v.a.w!=0.75f) return 3;
    if (joint!=0 || channel!=0 || len(local(X)-X)>1e-5f) return 4;
    return 0;
}
