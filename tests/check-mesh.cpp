#include "mesh.hpp"
#include <bit>
#include <stdexcept>
#include <type_traits>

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
    const auto v=verts.front();
    if (len(v.p.xyz()-V{1,3,3})>1e-5f || len(v.n.xyz()+X)>1e-5f) return 2;
    if (v.p.w!=9 || v.n.w!=0.5f || v.a.z!=2 || v.a.w!=0.75f) return 3;
    if (joint!=0 || channel!=0 || len(local(X)-X)>1e-5f) return 4;

    // An independent model can be built while a transformed mesh is unfinished.
    static_assert(!std::is_copy_constructible_v<windfilm::MeshScope>);
    static_assert(!std::is_move_constructible_v<windfilm::MeshScope>);
    Scope outer(a, 3);
    channel = .25f;
    seed = 719;
    box(O, {2,2,2}, 5);
    const auto* original = verts.data();
    const auto savedIndices = inds;
    const auto savedCount = verts.size();
    {
        windfilm::MeshScope model;
        if (!verts.empty() || !inds.empty() || joint || channel || seed!=1 || len(local(X)-X)>1e-5f) return 5;
        panel(O,X,Y,8);
        if (verts.size()!=4 || inds.size()!=6 || inds.front()!=0 || verts.front().p.w!=8) return 6;
        seed = 42;
        try {
            windfilm::MeshScope nested;
            if (!verts.empty() || !inds.empty() || seed!=1) return 7;
            seed = 99;
            joint = 11;
            channel = 1;
            local = move(Z);
            box(O,{1,1,1},2);
            throw std::runtime_error("interrupted mesh");
        } catch (const std::runtime_error&) {}
        if (verts.size()!=4 || inds.size()!=6 || seed!=42 || joint || channel || len(local(O))>1e-5f) return 8;
    }
    if (verts.data()!=original || verts.size()!=savedCount || inds!=savedIndices) return 9;
    if (joint!=3 || channel!=.25f || seed!=719 || len(local(X)-a(X))>1e-5f) return 10;
    if (point(Y,X,1,1)!=savedCount) return 11;
    return 0;
}
