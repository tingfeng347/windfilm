#pragma once
#include "gpu.hpp"
#include "vec.hpp"
#include <array>
#include <span>

namespace windfilm {
// Columns of an affine transform, including scale. The free components carry
// per-instance material parameters without a separate storage buffer.
struct Instance {
    Vec4 origin, x, y, z;
    Instance(Vec3 p, Vec3 u, Vec3 v, Vec3 w, float material, float tone = 1)
        : origin{p.x,p.y,p.z,material}, x{u.x,u.y,u.z,tone},
          y{v.x,v.y,v.z,0}, z{w.x,w.y,w.z,0} {}
};
static_assert(sizeof(Instance) == 64);

// Vertices are addressed by face and corner in the material pass. The depth
// pass only needs the eight distinct positions. Corner bits encode +X,+Y,+Z.
struct UnitBox {
    struct Vertex { Vec4 position, normal; };
    std::array<Vertex,24> vertices{};
    std::array<uint32_t,36> indices{}, corners{};

    constexpr UnitBox() {
        constexpr unsigned faces[][4] = {
            {2,6,7,3}, {0,1,5,4}, {0,2,3,1}, {1,3,7,5}, {5,7,6,4}, {4,6,2,0}
        };
        constexpr Vec4 normals[] = {
            {0,1,0,1}, {0,-1,0,1}, {0,0,-1,.91f}, {1,0,0,.93f},
            {0,0,1,.91f}, {-1,0,0,.93f}
        };
        constexpr unsigned order[] = {0,1,2,2,3,0};
        for (unsigned side=0;side<6;++side) {
            for (unsigned i=0;i<4;++i) {
                unsigned c=faces[side][i];
                vertices[4*side+i]={{(c&1)?.5f:-.5f,(c&2)?.5f:-.5f,(c&4)?.5f:-.5f,0},normals[side]};
            }
            for (unsigned i=0;i<6;++i) {
                indices[6*side+i]=4*side+order[i];
                corners[6*side+i]=faces[side][order[i]];
            }
        }
    }
};

struct BoxBatch {
    Binding vertices, transforms;
    Range surface, depth;

    BoxBatch(GPU& gpu, std::span<const Instance> boxes, uint32_t vertexSlot, uint32_t transformSlot) {
        static constexpr UnitBox box;
        vertices=gpu.storage(vertexSlot,box.vertices.data(),box.vertices.size());
        transforms=gpu.storage(transformSlot,boxes.data(),boxes.size());
        auto count=static_cast<uint32_t>(boxes.size());
        surface={36,0,count,gpu.indices(box.indices)};
        depth={36,0,count,gpu.indices(box.corners)};
    }
};
}
