// Check the deformed glove and the submerged pad independently of sound.
// Use exactly the same poses, contact point, skin and Metal deformation as main.mm.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <cassert>
#include <fstream>
#include <string>
#include "suit.hpp"
#include "hand.hpp"

namespace {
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
    for(auto& v:verts) if(v.a.z==suit::GLOVE) glove.push_back(v.p.xyz);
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

Measurements finger() {
    // Use the rendered skin vertices, not the control points.
    hand::skin();
    std::vector<V> pad;
    for(auto& v:verts) if(v.p.x<4 && fabsf(v.p.z)<2.8f) pad.push_back(v.p.xyz);
    assert(!pad.empty());
    std::array<Shot,span> shots;
    for(int i=0;i<span;i++) shots[i]=midFrame(OCEAN_CALL-before+i);

    std::string source;
    for(auto path:{"common.metal","beats.h","shared.h","surface.metal","hand.metal"}){
        std::ifstream f(path);
        assert(f);
        source+=std::string(std::istreambuf_iterator<char>(f),{})+"\n";
    }
    // Test the fingertip's closest approach to the exact point previously
    // struck by the glove. A small distance remains, occupied by the ice.
    source+=R"metal(
        kernel void probe(constant Shot *timeline [[buffer(0)]],
                          device const float3 *pad [[buffer(1)]],
                          device float *dst [[buffer(2)]],
                          uint2 i [[thread_position_in_grid]],
                          uint2 n [[threads_per_grid]]) {
            constant Shot& s=timeline[i.y];
            dst[i.y*n.x+i.x]=distance(reach(pad[i.x],s),s.contact.xyz);
        }
    )metal";
    auto gpu=MTLCreateSystemDefaultDevice();
    NSError *error=nil;
    auto lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:source.c_str()] options:nil error:&error];
    if(!lib){NSLog(@"%@",error);exit(2);}
    auto state=[gpu newComputePipelineStateWithFunction:[lib newFunctionWithName:@"probe"] error:&error];
    if(!state){NSLog(@"%@",error);exit(2);}
    auto frames=[gpu newBufferWithBytes:shots.data() length:sizeof(shots) options:MTLResourceStorageModeShared];
    auto points=[gpu newBufferWithBytes:pad.data() length:pad.size()*sizeof(V) options:MTLResourceStorageModeShared];
    auto result=[gpu newBufferWithLength:pad.size()*span*sizeof(float) options:MTLResourceStorageModeShared];
    auto queue=[gpu newCommandQueue];
    auto cmd=[queue commandBuffer];
    auto encoder=[cmd computeCommandEncoder];
    [encoder setComputePipelineState:state];
    [encoder setBuffer:frames offset:0 atIndex:0];
    [encoder setBuffer:points offset:0 atIndex:1];
    [encoder setBuffer:result offset:0 atIndex:2];
    [encoder dispatchThreads:MTLSizeMake(pad.size(),span,1) threadsPerThreadgroup:MTLSizeMake(32,1,1)];
    [encoder endEncoding];
    [cmd commit];[cmd waitUntilCompleted];
    if(cmd.status!=MTLCommandBufferStatusCompleted){NSLog(@"%@",cmd.error);exit(2);}
    Measurements m;
    float *dist=(float*)result.contents;
    for(int i=0;i<span;i++){
        float *begin=dist+pad.size()*i;
        m[i]=*std::min_element(begin,begin+pad.size());
    }
    return m;
}

bool check(const Measurements& m,int start,float limit){
    std::vector<int> hits;
    for(int i=1;i<span-1;i++) {
        if(!std::isfinite(m[i]))return false;
        if(m[i]<limit && m[i]<m[i-1] && m[i]<m[i+1]) hits.push_back(i);
    }
    if(hits!=std::vector<int>{before,before+GAP_ONE,before+GAP_ONE+GAP_TWO}){
        for(int i=0;i<span;i++) fprintf(stderr,"%d  %g\n",start-before+i,m[i]);
        return false;
    }
    printf("[");
    for(int i:hits){
        printf("%s{\"frame\":%d,\"distance_m_before_at_after\":[%.6f,%.6f,%.6f]}",
               i==hits.front()?"":",",start-before+i,m[i-1],m[i],m[i+1]);
    }
    printf("]");
    return true;
}
}

int main(){@autoreleasepool{
    static_assert(OCEAN_CALL+GAP_ONE+GAP_TWO==CUT_BLACK);
    const auto g=glove();
    const auto p=finger();
    printf("{\n  \"glove_lowest_y\": ");
    if(!check(g,HUMAN_CALL,.001f))return 1;
    printf(",\n  \"finger_to_glove_contact_point\": ");
    if(!check(p,OCEAN_CALL,.6f))return 1;
    printf(",\n  \"first_black_frame\": %d\n}\n",CUT_BLACK);
    return 0;
}}
