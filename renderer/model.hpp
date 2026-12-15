#pragma once
#include "gpu.hpp"
#include "mesh.hpp"
#include <stdexcept>

namespace windfilm {
// Finish the current procedural mesh and release its CPU copy before building another set.
struct Model {
    Binding vertices;
    Buffer indices;
    uint32_t count = 0;

    // Build and upload one independent model without consuming the caller's mesh.
    template<class Build>
    static Model build(GPU& gpu, int bones, Build&& generate) {
        MeshScope isolated;
        std::forward<Build>(generate)();
        return bake(gpu, bones);
    }

    static Model bake(GPU& gpu, int bones) {
        for (const auto& v : verts) {
            auto sum = v.p + v.n + v.a;
            if (!std::isfinite(sum.x+sum.y+sum.z+sum.w) || v.a.z<0 || v.a.z>=bones)
                throw std::runtime_error("Invalid position, normal or joint at vertex " +
                                         std::to_string(&v - verts.data()));
        }
        if (inds.size()>UINT32_MAX || inds.size()%3 ||
            std::any_of(inds.begin(),inds.end(),[](auto i) { return i>=verts.size(); }))
            throw std::runtime_error("Invalid triangle indices");
        Model model{};
        if (!inds.empty()) {
            model.vertices = gpu.storage(1,verts.data(),verts.size());
            model.indices = gpu.indices(inds);
            model.count = uint32_t(inds.size());
        }
        std::vector<Vertex>().swap(verts);
        std::vector<uint32_t>().swap(inds);
        local = {};
        joint = 0;
        channel = 0;
        return model;
    }

    Range range(uint32_t first, uint32_t end) const {
        if (first>end || end>count) throw std::out_of_range("Invalid draw range");
        return {end-first, first, 1, indices};
    }
    Range range() const { return range(0,count); }
};
} // namespace windfilm
