#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <chrono>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <string>
#include "camera.hpp"
#include "artwork.hpp"
#include "town.hpp"
#include "workshop.hpp"
#include "machine.hpp"

#include "vault.hpp"
#include "ark.hpp"
void buildScene(int stage){
    verts.clear(); inds.clear();seed=719;local={};joint=0;channel=0;
    switch(stage){
        case TOWN:town::build();break;
#ifdef KEY_ART
        case DECK:caretaker::build();break;
#else
        case DECK:workshop::build();break;
#endif
        case MACHINE:machine::build();break;
        case VAULT:vault::build();break;
        case ARK:ark::build();break;
    }
    if(verts.empty()||inds.empty()){std::cerr<<"Empty set "<<stage<<"\n";exit(1);}
    for(auto &v:verts) if(!std::isfinite(simd_reduce_add(v.p+v.n+v.a))||v.a.z<0||v.a.z>=JOINTS){fprintf(stderr,"nonfinite vertex %tu material %.0f bone %.0f position %g %g %g\n",&v-verts.data(),v.p.w,v.a.z,v.p.x,v.p.y,v.p.z);exit(1);}
}
void pose(Shot &s,Poses &p){
    switch(int(s.stage.x)){
        case TOWN:town::pose(s,p);break;
        case DECK:workshop::pose(s,p);break;
        case MACHINE:machine::pose(s,p);break;
        case VAULT:vault::pose(s,p);break;
        case ARK:ark::pose(s,p);break;
    }
}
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
    if(depth){auto c=d.depthAttachment;c.texture=depth;c.clearDepth=color?0:1;c.loadAction=MTLLoadActionClear;c.storeAction=MTLStoreActionStore;}
    Pass e=[cb renderCommandEncoderWithDescriptor:d];[e setRenderPipelineState:ps];[e setVertexBytes:&shot length:sizeof(shot) atIndex:1];
    if(color)[e setFragmentBytes:&shot length:sizeof(shot) atIndex:1]; return e;
}
void quad(Pass p){[p drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];}
void finish(Cmd cb){ [cb commit];[cb waitUntilCompleted]; check(cb.error,cb.status==MTLCommandBufferStatusCompleted); }
int main(int argc,char**argv){@autoreleasepool{
    bool list=argc>7&&std::string(argv[6])=="list";
    if(argc!=6&&argc!=7&&!list){fprintf(stderr,"film width height samples startFrame count [step] > frames.bgra\n");return 2;}
    int w=atoi(argv[1]),h=atoi(argv[2]),samples=atoi(argv[3]),start=atoi(argv[4]),frames=atoi(argv[5]),step=argc==7?atoi(argv[6]):1;
    if(w<256||h<128||samples<1||samples>128||start<0||frames<1||step<1||(list?argc!=7+frames:start+(frames-1)*step>=720))return 2;
    const bool deep=getenv("FILM_16BIT")!=nullptr;
    if(deep)rgb=MTLPixelFormatRGBA16Unorm;
    gpu=MTLCreateSystemDefaultDevice();if(!gpu)return 1;queue=[gpu newCommandQueue];
    std::string src;
    for(std::string file:{"common.metal","shared.h","sky.metal","surface.metal","town.metal","hull.metal","materials.metal","optics.metal"}){
        std::ifstream stream(file); if(!stream){std::cerr<<"missing "<<file<<"\n";return 1;}
        src+="\n#line 1 \""+file+"\"\n"+std::string(std::istreambuf_iterator<char>(stream),{});
    }
#ifdef KEY_ART
    std::ifstream printFile("poster.metal");
    src+="\n#line 1 \"poster.metal\"\n"+std::string(std::istreambuf_iterator<char>(printFile),{});
#endif
    NSError *err=nil;lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:src.c_str()] options:nil error:&err];check(err,lib!=nil);
    auto skyPS=makePS(@"screen",@"drawSky",hdr,true);
#ifdef KEY_ART
    auto platePS=makePS(@"screen",@"printBackdrop",hdr,true);
    Tex negative=nil;
#endif
    auto geomPS=makePS(@"model",@"material",hdr,true),shadePS=makePS(@"shadow",nil,MTLPixelFormatInvalid,true);
    auto compPS=makePS(@"screen",@"composite",hdr),blurPS=makePS(@"screen",@"downsample",hdr),endPS=makePS(@"screen",@"grade",rgb);
    auto ds=[MTLDepthStencilDescriptor new];ds.depthWriteEnabled=YES;ds.depthCompareFunction=MTLCompareFunctionLess;
    auto dsShadow=[gpu newDepthStencilStateWithDescriptor:ds];
    ds.depthCompareFunction=MTLCompareFunctionGreater;
    auto dsMain=[gpu newDepthStencilStateWithDescriptor:ds];
    auto noise=texture(512,512,MTLPixelFormatRGBA8Unorm,false,true);
    std::mt19937 gen(482); std::vector<uint32_t> randbuf(512*512); for(auto& v:randbuf)v=gen();
    [noise replaceRegion:MTLRegionMake2D(0,0,512,512) mipmapLevel:0 withBytes:randbuf.data() bytesPerRow:512*4];
    auto stamps=texture(2048,2048,MTLPixelFormatR8Unorm,true,true);
    auto masks=labels();[stamps replaceRegion:MTLRegionMake2D(0,0,2048,2048) mipmapLevel:0 withBytes:masks.data() bytesPerRow:2048];
    auto init=[queue commandBuffer];auto blit=[init blitCommandEncoder]; [blit generateMipmapsForTexture:stamps]; [blit endEncoding];finish(init);
    int sm=w>2200?4096:w>=1600?3072:2048;
    auto color=texture(w,h,hdr),depth=texture(w,h,depthFmt),shadow=texture(sm,sm,depthFmt);
    Tex layer[2]={texture(w,h,hdr),texture(w,h,hdr)},bloom[8];
    for(int l=0;l<8;l++)bloom[l]=texture(std::max(1,w>>(l+1)),std::max(1,h>>(l+1)),hdr);
    auto output=texture(w,h,rgb,false,true);
    const size_t stride=size_t(w)*(deep?8:4);
    std::vector<uint8_t> pixels(stride*h);
    auto clockStart=std::chrono::steady_clock::now();
    int current=-1;Buf vb=nil,ib=nil;size_t count=0;
    for(int fi=0,frame=start;fi<frames;fi++,frame+=step)@autoreleasepool{
        if(list)frame=atoi(argv[7+fi]);if(frame<0||frame>=720)return 2;
        int stage=stageFor((frame+.25f)/24);
        if(stage!=current){
            vb=nil;ib=nil;buildScene(stage);current=stage;
            fprintf(stderr,"%s | set %d | %zu vertices, %zu triangles\n", [gpu.name UTF8String],current,verts.size(),inds.size()/3);
            vb=[gpu newBufferWithBytes:verts.data() length:verts.size()*sizeof(Vertex) options:MTLResourceStorageModeShared];
            ib=[gpu newBufferWithBytes:inds.data() length:inds.size()*sizeof(uint32_t) options:MTLResourceStorageModeShared];
            count=inds.size();verts.clear();verts.shrink_to_fit();inds.clear();inds.shrink_to_fit();
        }
        int n=samples;
        if(getenv("MASTER")){
            if(stage==DECK)n=std::min(96,n*3);
            if(stage==MACHINE||stage==VAULT)n*=2;
        }
        auto cmd=[queue commandBuffer];Shot s; double elapsedGPU=0;
        auto palette=[gpu newBufferWithLength:n*sizeof(Poses) options:MTLResourceStorageModeShared];
        auto geometry=[&](Pass e,int j){
            [e setVertexBuffer:vb offset:0 atIndex:0];[e setVertexBuffer:palette offset:j*sizeof(Poses) atIndex:2];
            [e drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:count indexType:MTLIndexTypeUInt32 indexBuffer:ib indexBufferOffset:0];
        };
        // Limit the in-flight geometry on unified-memory Macs. The two HDR textures
        // keep accumulating across command buffers without an intermediate readback.
        for(int j=0;j<n;j++)@autoreleasepool{
            if(j>0&&j%6==0){
                finish(cmd);elapsedGPU+=cmd.GPUEndTime-cmd.GPUStartTime;
                cmd=[queue commandBuffer];
            }
            float timeOffset=(j+.5f)/n-.5f,idx=j-(n-1)*.5f;
            float u=idx*.754877666f;u-=roundf(u);float v=idx*.569840296f;v-=roundf(v);
            if(n==2){u=timeOffset;v=-u;}
            float phase=T*.381966011f*j;
            float blade=cosf(Pi/9)/cosf(remainderf(phase,T/9));
            float ap=n==1?0:blade*sqrtf(fmodf((j+.5f)*.438579f+.0881f,1));
            float ft=frame+.26f+timeOffset*.492f;
#ifdef KEY_ART
            ft=frame+.25f;
#endif
            s=camera(ft/24,w,h,u,v,ap*cosf(phase),ap*sinf(phase));s.time.z=j;s.time.w=n;
            auto *bones=new((char*)palette.contents+j*sizeof(Poses))Poses{};
            pose(s,*bones);
#ifdef KEY_ART
            // Clear the line behind the English lettering on the separate poster.
            if(stage==TOWN)(*bones)[TRAM].o.x+=61.4f;
#endif
            // A single shadow map for the skyline and ship. Refresh it for moving machinery.
            if(j==0||(stage!=TOWN&&stage!=ARK&&j%3==0)){
                Pass e=begin(cmd,nil,shadow,shadePS,s);
                [e setDepthStencilState:dsShadow];geometry(e,j);[e endEncoding];
            }
            PS backgroundPS=skyPS;
            Tex backgroundMap=noise;
#ifdef KEY_ART
            if(stage==DECK){backgroundPS=platePS;backgroundMap=negative;}
#endif
            Pass e=begin(cmd,color,depth,backgroundPS,s);
            [e setFragmentTexture:backgroundMap atIndex:0];quad(e);
            [e setRenderPipelineState:geomPS];[e setDepthStencilState:dsMain];
            [e setFragmentTexture:stamps atIndex:1];[e setFragmentTexture:shadow atIndex:2];
            geometry(e,j);[e endEncoding];
            e=begin(cmd,layer[j%2],nil,compPS,s);
            [e setFragmentTexture:color atIndex:0];[e setFragmentTexture:depth atIndex:1];[e setFragmentTexture:layer[1-j%2] atIndex:2];[e setFragmentTexture:noise atIndex:3];
            quad(e);[e endEncoding];
        }
        Tex img=layer[(n-1)%2],prev=img;
#ifdef KEY_ART
        if(stage==TOWN){
            // Keep one clean city plate before the lens halation and the grain.
            finish(cmd);
            negative=img;
            layer[(n-1)%2]=texture(w,h,hdr);
            continue;
        }
#endif
        for(int l=0;l<8;l++){
            Pass e=begin(cmd,bloom[l],nil,blurPS,s);[e setFragmentTexture:prev atIndex:0];quad(e);[e endEncoding];prev=bloom[l];
        }
        Pass e=begin(cmd,output,nil,endPS,s);[e setFragmentTexture:img atIndex:0];
        for(int l=0;l<8;l++)[e setFragmentTexture:bloom[l] atIndex:l+1];
        quad(e);[e endEncoding];finish(cmd);
        [output getBytes:pixels.data() bytesPerRow:stride fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
        if(fwrite(pixels.data(),1,pixels.size(),stdout)!=pixels.size())return 3;
        if(fi==0||fi%12==11||fi==frames-1)fprintf(stderr,"frame %d | %.3fs total | %.1f ms gpu\n",frame,std::chrono::duration<double>(std::chrono::steady_clock::now()-clockStart).count(),(elapsedGPU+cmd.GPUEndTime-cmd.GPUStartTime)*1000);
    }
}}
