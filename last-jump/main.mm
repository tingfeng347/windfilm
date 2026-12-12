#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <simd/simd.h>
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdlib>
#include <cstdio>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <random>
#include <string>
#include <vector>
using V=simd_float3;
struct Vertex{simd_float4 p,n;};
std::vector<Vertex> mesh;
void tri(V a,V b,V c,V na,V nb,V nc,int mat,float tone=1){
    auto point=[=](V p,V n){
        mesh.push_back({{p.x,p.y,p.z,float(mat)}, {n.x,n.y,n.z,tone}});
    };
    point(a,na);point(b,nb);point(c,nc);
}
#include "camera.hpp"
#include "ship.hpp"
#include "fleet.hpp"
using Tex=id<MTLTexture>;using PS=id<MTLRenderPipelineState>; using Cmd=id<MTLCommandBuffer>;
using Buf=id<MTLBuffer>;using Pass=id<MTLRenderCommandEncoder>;
id<MTLDevice> gpu; id<MTLLibrary> lib;id<MTLCommandQueue> queue;
auto hdr=MTLPixelFormatRGBA16Float, depthFmt=MTLPixelFormatDepth32Float, rgb=MTLPixelFormatBGRA8Unorm;
void check(NSError *err, bool ok){if(!ok){NSLog(@"%@",err); exit(1);}}
PS makePS(NSString *v,NSString *f, MTLPixelFormat fmt,bool depth=false){
    auto p=[MTLRenderPipelineDescriptor new]; p.vertexFunction=[lib newFunctionWithName:v];
    if(f) p.fragmentFunction=[lib newFunctionWithName:f];
    if(fmt!=MTLPixelFormatInvalid)p.colorAttachments[0].pixelFormat=fmt;
    if(depth)p.depthAttachmentPixelFormat=depthFmt;
    NSError *err=nil; auto pipe=[gpu newRenderPipelineStateWithDescriptor:p error:&err];check(err,pipe!=nil);return pipe;
}
Tex texture(int w,int h,MTLPixelFormat fmt,bool mip=false,bool shared=false){
    auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:fmt width:w height:h mipmapped:mip];
    d.storageMode=shared?MTLStorageModeShared:MTLStorageModePrivate;
    d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;
    return [gpu newTextureWithDescriptor:d];
}
Pass begin(Cmd cb,Tex color, Tex depth, PS ps,const Shot& shot){
    auto d=[MTLRenderPassDescriptor renderPassDescriptor];
    if(color){auto c=d.colorAttachments[0]; c.texture=color;c.loadAction=MTLLoadActionDontCare;c.storeAction=MTLStoreActionStore;}
    if(depth){auto c=d.depthAttachment;c.texture=depth;c.clearDepth=1;c.loadAction=MTLLoadActionClear;c.storeAction=MTLStoreActionStore;}
    Pass e=[cb renderCommandEncoderWithDescriptor:d];[e setRenderPipelineState:ps];[e setVertexBytes:&shot length:sizeof(shot) atIndex:1];
    if(color)[e setFragmentBytes:&shot length:sizeof(shot) atIndex:1]; return e;
}
void quad(Pass p){[p drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];}
void finish(Cmd cb){ [cb commit];[cb waitUntilCompleted]; check(cb.error,cb.status==MTLCommandBufferStatusCompleted); }
int main(int argc,char**argv){@autoreleasepool{
    if(argc!=6){fprintf(stderr,"usage: film width height samples startFrame count > frames.bgra\n");return 2;}
    int w=atoi(argv[1]),h=atoi(argv[2]),samples=atoi(argv[3]),start=atoi(argv[4]),frames=atoi(argv[5]);
    if(w<256||h<128||samples<1||samples>64||start<0||frames<1||start+frames>720)return 2;
    gpu=MTLCreateSystemDefaultDevice(); if(!gpu)return 1;queue=[gpu newCommandQueue];
    std::string src;
    for(std::string file:{"common.metal","planets.metal","cosmos.metal","surface.metal","optics.metal"}){
        std::ifstream stream(file);if(!stream){std::cerr<<"missing "<<file<<"\n";return 1;}
        src+="\n#line 1 \""+file+"\"\n"+std::string(std::istreambuf_iterator<char>(stream),{});
    }
    NSError *err=nil;lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:src.c_str()] options:nil error:&err];check(err,lib!=nil);
    auto skyPS=makePS(@"screen",@"drawSky",hdr,true), starsPS=makePS(@"screen",@"atlas",hdr);
    auto hullPS=makePS(@"model",@"material",hdr,true), shadePS=makePS(@"shadow",nil,MTLPixelFormatInvalid,true);
    auto compPS=makePS(@"screen",@"composite",hdr),blurPS=makePS(@"screen",@"downsample",hdr), endPS=makePS(@"screen",@"grade",rgb);
    auto ds=[MTLDepthStencilDescriptor new];ds.depthWriteEnabled=YES;ds.depthCompareFunction=MTLCompareFunctionLess;
    auto dsState=[gpu newDepthStencilStateWithDescriptor:ds];
    buildShip();auto nShip=mesh.size();buildFleet();auto nAlien=mesh.size()-nShip;
    auto fleets=fleetPositions();
    fprintf(stderr,"%s. %zu ship tris, %zu alien tris, %zu vessels.\n",[gpu.name UTF8String],nShip/3,nAlien/3,fleets.size());
    Buf vb=[gpu newBufferWithBytes:mesh.data() length:mesh.size()*sizeof(Vertex) options:MTLResourceStorageModeShared];mesh.clear();mesh.shrink_to_fit();
    Buf instances=[gpu newBufferWithBytes:fleets.data() length:fleets.size()*sizeof(Q) options:MTLResourceStorageModeShared];
    auto noise=texture(512,512,MTLPixelFormatRGBA8Unorm,false,true);
    std::mt19937 gen(83);std::vector<uint32_t> randbuf(512*512);for(auto& v:randbuf)v=gen();
    [noise replaceRegion:MTLRegionMake2D(0,0,512,512) mipmapLevel:0 withBytes:randbuf.data() bytesPerRow:512*4];
    auto sphere=texture(8192,4096,hdr,true);auto color=texture(w,h,hdr), depth=texture(w,h,depthFmt), shadow=texture(4096,4096,depthFmt);
    Tex layer[2]={texture(w,h,hdr),texture(w,h,hdr)}, bloom[7];
    for(int l=0;l<7;l++)bloom[l]=texture(std::max(1,w>>(l+1)),std::max(1,h>>(l+1)),hdr);
    auto output=texture(w,h,rgb,false,true);
    auto cb=[queue commandBuffer];auto pass=begin(cb,sphere,nil,starsPS,camera(0,8192,4096,0,0));
    [pass setFragmentTexture:noise atIndex:0];quad(pass);[pass endEncoding];
    // Twelve static depth maps approximate the visible hemisphere for each
    // shaded point. A single dynamic depth map handles direct sunlight.
    constexpr int probes=12;
    Tex ambient[probes];Q env[probes*3];const float gr=(1.f+sqrtf(5.f))*.5f;
    int at=0;
    for(int a:{-1,1})for(int b:{-1,1})for(int c=0;c<3;c++){
        V light=V{};light[(c+1)%3]=float(a);light[(c+2)%3]=gr*b;
        light=unit(light); V lX=unit(crossV(light,V{0,1,0})),lY=crossV(lX,light);
        Shot setup={};
        env[at*3]=setup.light=pack(light,0);env[at*3+1]=setup.lx=pack(lX,0);env[at*3+2]=setup.ly=pack(lY,0);
        ambient[at]=texture(1536,1536,depthFmt);
        Pass e=begin(cb,nil,ambient[at],shadePS,setup);
        [e setDepthStencilState:dsState];[e setVertexBuffer:vb offset:0 atIndex:0];
        [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:nShip];[e endEncoding];at++;
    }
    auto blit=[cb blitCommandEncoder]; [blit generateMipmapsForTexture:sphere]; [blit endEncoding];finish(cb);
    std::vector<uint32_t> pixels(w*h);
    auto clockStart=std::chrono::steady_clock::now();
    bool shadowReady=false;
    for(int frame=start;frame<start+frames;frame++) @autoreleasepool{
        if(frame>=714){memset(pixels.data(),0,pixels.size()*4);fwrite(pixels.data(),4,pixels.size(),stdout);continue;}
        auto cmd=[queue commandBuffer];Shot s;
        for(int j=0;j<samples;j++){
            float timeOffset=(j+.5f)/samples-.5f;
            float u=fmodf(.5f+(j-(samples-1)*.5f)*.754877666f+36.f,1.f)-.5f;
            float v=fmodf(.5f+(j-(samples-1)*.5f)*.569840296f+36.f,1.f)-.5f;
            if(samples==1)v=0; if(samples==2){u=timeOffset;v=-u;}
            float ft=frame+.24f+timeOffset*(frame<78?.34f:.46f);
            s=camera(ft/24,w,h,u,v);s.time.z=j;s.time.w=samples;
            if(!shadowReady||(frame>=360&&frame<=552)){
                Pass e=begin(cmd,nil,shadow,shadePS,s);
                [e setDepthStencilState:dsState];[e setVertexBuffer:vb offset:0 atIndex:0];
                [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:nShip];[e endEncoding];shadowReady=true;
            }
            Pass e=begin(cmd,color,depth,skyPS,s); [e setFragmentTexture:noise atIndex:0];[e setFragmentTexture:sphere atIndex:1];quad(e);
            [e setRenderPipelineState:hullPS];[e setDepthStencilState:dsState];[e setVertexBuffer:vb offset:0 atIndex:0];
            [e setVertexBuffer:instances offset:0 atIndex:2];[e setFragmentTexture:shadow atIndex:2];
            [e setFragmentBytes:env length:sizeof(env) atIndex:3];
            for(int i=0;i<probes;i++) [e setFragmentTexture:ambient[i] atIndex:i+3];
            [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:nShip];
            if(frame>=648)[e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:nShip vertexCount:nAlien instanceCount:fleets.size()];
            [e endEncoding];
            e=begin(cmd,layer[j%2],nil,compPS,s);
            [e setFragmentTexture:color atIndex:0];[e setFragmentTexture:depth atIndex:1];[e setFragmentTexture:layer[1-j%2] atIndex:2];
            quad(e);[e endEncoding];
        }
        Tex img=layer[(samples-1)%2], prev=img;
        for(int l=0;l<7;l++){
            Pass e=begin(cmd,bloom[l],nil,blurPS,s); [e setFragmentTexture:prev atIndex:0];quad(e);[e endEncoding];prev=bloom[l];
        }
        Pass e=begin(cmd,output,nil,endPS,s);[e setFragmentTexture:img atIndex:0];
        for(int l=0;l<7;l++) [e setFragmentTexture:bloom[l] atIndex:l+1];
        quad(e);[e endEncoding];finish(cmd);
        [output getBytes:pixels.data() bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
        if(fwrite(pixels.data(),4,pixels.size(),stdout)!=pixels.size())return 3;
        if(frame==start||frame%24==23||frame==start+frames-1)fprintf(stderr,"frame %d | %.3fs total | %.1f ms gpu\n",frame,std::chrono::duration<double>(std::chrono::steady_clock::now()-clockStart).count(),(cmd.GPUEndTime-cmd.GPUStartTime)*1000);
    }
    return 0;
}}
