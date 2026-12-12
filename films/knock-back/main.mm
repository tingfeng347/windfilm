#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <chrono>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <string>
#include "camera.hpp"
#include "suit.hpp"
#include "terrain.hpp"
#include "ocean.hpp"
#include "fracture.hpp"

using Tex=id<MTLTexture>; using PS=id<MTLRenderPipelineState>; using Cmd=id<MTLCommandBuffer>;
using Buf=id<MTLBuffer>; using Pass=id<MTLRenderCommandEncoder>;
id<MTLDevice> gpu; id<MTLLibrary> lib; id<MTLCommandQueue> queue;
auto hdr=MTLPixelFormatRGBA16Float, depthFmt=MTLPixelFormatDepth32Float;
void check(NSError *err,bool ok){if(!ok){NSLog(@"%@",err);exit(1);}}
PS makePS(NSString *v,NSString *f,MTLPixelFormat fmt,bool depth=false,bool add=false){
    auto p=[MTLRenderPipelineDescriptor new]; p.vertexFunction=[lib newFunctionWithName:v];
    if(f)p.fragmentFunction=[lib newFunctionWithName:f];
    auto c=p.colorAttachments[0];
    if(fmt!=MTLPixelFormatInvalid)c.pixelFormat=fmt;
    if(depth)p.depthAttachmentPixelFormat=depthFmt;
    if(add){
        c.blendingEnabled=YES;
        c.sourceRGBBlendFactor=c.sourceAlphaBlendFactor=MTLBlendFactorOne;
        c.destinationRGBBlendFactor=c.destinationAlphaBlendFactor=MTLBlendFactorOne;
    }
    NSError *err=nil;auto pipe=[gpu newRenderPipelineStateWithDescriptor:p error:&err];check(err,pipe!=nil);return pipe;
}
Tex texture(int w,int h,MTLPixelFormat fmt,bool mip=false,bool shared=false){
    auto d=[MTLTextureDescriptor texture2DDescriptorWithPixelFormat:fmt width:w height:h mipmapped:mip];
    d.storageMode=shared?MTLStorageModeShared:MTLStorageModePrivate;
    d.usage=MTLTextureUsageRenderTarget|MTLTextureUsageShaderRead;
    auto t=[gpu newTextureWithDescriptor:d];check(nil,t!=nil);return t;
}
Pass begin(Cmd cb,Tex color,Tex depth,PS ps,const Shot& shot,bool clear=false){
    auto d=[MTLRenderPassDescriptor renderPassDescriptor];
    if(color){
        auto c=d.colorAttachments[0];c.texture=color;
        c.loadAction=clear?MTLLoadActionClear:MTLLoadActionDontCare;c.storeAction=MTLStoreActionStore;
        c.clearColor=MTLClearColorMake(0,0,0,0);
    }
    if(depth){auto c=d.depthAttachment;c.texture=depth;c.clearDepth=color?0:1;c.loadAction=MTLLoadActionClear;c.storeAction=MTLStoreActionStore;}
    Pass e=[cb renderCommandEncoderWithDescriptor:d];[e setRenderPipelineState:ps];[e setVertexBytes:&shot length:sizeof(shot) atIndex:1];
    if(color)[e setFragmentBytes:&shot length:sizeof(shot) atIndex:1];return e;
}
void quad(Pass e){[e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];}
void finish(Cmd cb){[cb commit];[cb waitUntilCompleted];check(cb.error,cb.status==MTLCommandBufferStatusCompleted);}
void mips(Cmd cmd,Tex t){auto blit=[cmd blitCommandEncoder];[blit generateMipmapsForTexture:t];[blit endEncoding];}
struct Mesh {
    Buf vb=nil,ib=nil; size_t n=0;
    void bake(const char* label){
        for(auto &v:verts)if(!std::isfinite(simd_reduce_add(v.p+v.n+v.a))||v.a.z<0||v.a.z>=bones){
            fprintf(stderr,"%s: vertex %tu invalid material %.0f bone %.0f\n",label,&v-verts.data(),v.p.w,v.a.z);exit(1);
        }
        fprintf(stderr,"%s: %zu vertices, %zu faces\n",label,verts.size(),inds.size()/3);
        n=inds.size();
        if(n){
            vb=[gpu newBufferWithBytes:verts.data() length:verts.size()*sizeof(Vertex) options:MTLResourceStorageModeShared];
            ib=[gpu newBufferWithBytes:inds.data() length:inds.size()*sizeof(uint32_t) options:MTLResourceStorageModeShared];
        }
        verts.clear();inds.clear();verts.shrink_to_fit();inds.shrink_to_fit();
        local={};joint=0;channel=0;
    }
    void draw(Pass e,Buf palette,int j,size_t from=0,size_t to=0){
        size_t stopAt=to?to:n;if(stopAt<=from)return;
        [e setVertexBuffer:vb offset:0 atIndex:0];[e setVertexBuffer:palette offset:j*sizeof(Poses) atIndex:2];
        [e drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:stopAt-from indexType:MTLIndexTypeUInt32 indexBuffer:ib indexBufferOffset:from*4];
    }
};
int main(int argc,char**argv){@autoreleasepool{
    bool list=argc>7&&std::string(argv[6])=="list";
    if(argc!=6&&argc!=7&&!list){fprintf(stderr,"film width height samples startFrame count [step | list frames...] > frames.bgra\n");return 2;}
    int w=atoi(argv[1]),h=atoi(argv[2]),samples=atoi(argv[3]),start=atoi(argv[4]),frames=atoi(argv[5]),step=argc==7?atoi(argv[6]):1;
    if(w<280||h<120||samples<1||samples>128||start<0||frames<1||step<1||(list?argc!=7+frames:start+(frames-1)*step>=NFRAMES))return 2;
    bool deep=getenv("FILM16")!=nullptr;
    auto outputFmt=deep?MTLPixelFormatRGBA16Unorm:MTLPixelFormatBGRA8Unorm;
    gpu=MTLCreateSystemDefaultDevice();if(!gpu){fprintf(stderr,"Metal device unavailable\n");return 1;}
    fprintf(stderr,"%s | %dx%d | %d samples\n", [gpu.name UTF8String],w,h,samples);
    queue=[gpu newCommandQueue];
    std::string src;
    for(std::string file:{"common.metal","beats.h","shared.h","surface.metal","jupiter.metal","materials.metal","hand.metal","ocean.metal","ice.metal","optics.metal"}){
        std::ifstream stream(file);if(!stream){std::cerr<<"missing "<<file<<"\n";return 1;}
        src+="\n#line 1 \""+file+"\"\n"+std::string(std::istreambuf_iterator<char>(stream),{});
    }
    NSError *err=nil;lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:src.c_str()] options:nil error:&err];check(err,lib!=nil);
    auto skyPS=makePS(@"screen",@"world",hdr,true),planetPS=makePS(@"screen",@"gasGiant",hdr);
    auto geomPS=makePS(@"model",@"material",hdr,true),shadePS=makePS(@"shadowVert",nil,MTLPixelFormatInvalid,true);
    auto seaPS=makePS(@"submerge",@"plankton",hdr,false,true);
    auto compPS=makePS(@"screen",@"composite",hdr),blurPS=makePS(@"screen",@"downsample",hdr);
    auto endPS=makePS(@"screen",@"grade",outputFmt),dofPS=makePS(@"screen",@"aperture",hdr);
    auto ds=[MTLDepthStencilDescriptor new]; ds.depthWriteEnabled=YES;ds.depthCompareFunction=MTLCompareFunctionGreater;
    auto dsMain=[gpu newDepthStencilStateWithDescriptor:ds];ds.depthCompareFunction=MTLCompareFunctionLess;
    auto dsLight=[gpu newDepthStencilStateWithDescriptor:ds];
    ds.depthCompareFunction=MTLCompareFunctionAlways;
    auto dsBG=[gpu newDepthStencilStateWithDescriptor:ds];
    auto noise=texture(512,512,MTLPixelFormatRGBA8Unorm,false,true);
    std::mt19937 gen(467);std::vector<uint32_t> randbuf(512*512);for(auto& p:randbuf)p=gen();
    [noise replaceRegion:MTLRegionMake2D(0,0,512,512) mipmapLevel:0 withBytes:randbuf.data() bytesPerRow:512*4];
    auto cracks=texture(plates::D,plates::D,MTLPixelFormatRGBA8Unorm,true,true);
    {
        auto grid=plates::build();
        [cracks replaceRegion:MTLRegionMake2D(0,0,plates::D,plates::D) mipmapLevel:0 withBytes:grid.data() bytesPerRow:plates::D*4];
    }
    Mesh eva,land,life;
    suit::build();eva.bake("EVA");
    terrain::build();land.bake("Europan ice");
    auto color=texture(w,h,hdr),depth=texture(w,h,depthFmt),focused=texture(w,h,hdr);
    auto ocean=texture(w,h,hdr,true);
    int mw=w/2,mh=h/2;
    auto mirror=texture(mw,mh,hdr,true),mirrorZ=texture(mw,mh,depthFmt);
    auto planet=texture(3072,3072,hdr,true);
    auto shadow=texture(3072,3072,depthFmt),terrainZ=texture(5120,5120,depthFmt);
    // Hemispherical visibility from an icosahedron around the moving EVA suit.
    constexpr int probes=12;
    Tex ambient[probes];Q axes[3*probes];
    int at=0;
    for(float i:{-1.f,1.f})for(float j:{-1.f,1.f})for(int w=0;w<3;w++){
        V dir={0,0,0};dir[(w+1)%3]=i;dir[(w+2)%3]=j*1.618034f;
        dir=turn(Y,.31f).vec(norm(dir));
        V u=norm(cross(dir,Y)),v=cross(u,dir);
        axes[3*at]=q(dir);axes[3*at+1]=q(u);axes[3*at+2]=q(v);
        ambient[at++]=texture(928,928,depthFmt);
    }
    Tex layer[2]={texture(w,h,hdr),texture(w,h,hdr)},bloom[8];
    for(int l=0;l<8;l++)bloom[l]=texture(std::max(1,w>>(l+1)),std::max(1,h>>(l+1)),hdr);
    auto output=texture(w,h,outputFmt,false,true);
    {
        auto cb=[queue commandBuffer];Shot setup=camera(0,w,h,0,0,0,0);setup.take.w=2;
        Poses rest{};Buf still=[gpu newBufferWithBytes:&rest length:sizeof(rest) options:MTLResourceStorageModeShared];
        Pass e=begin(cb,nil,terrainZ,shadePS,setup);[e setDepthStencilState:dsLight];land.draw(e,still,0);[e endEncoding];
        e=begin(cb,planet,nil,planetPS,setup);[e setFragmentTexture:noise atIndex:0];quad(e);[e endEncoding];
        mips(cb,planet);mips(cb,cracks);
        e=begin(cb,ocean,nil,seaPS,setup,true);[e endEncoding];mips(cb,ocean);
        e=begin(cb,mirror,mirrorZ,geomPS,setup,true);[e endEncoding];mips(cb,mirror);finish(cb);
    }
    const int pixelBytes=deep?8:4;
    std::vector<uint8_t> pixels(w*h*pixelBytes);
    auto clockStart=std::chrono::steady_clock::now();
    int last=-1;
    for(int fi=0,frame=start;fi<frames;fi++,frame+=step)@autoreleasepool{
        if(list)frame=atoi(argv[7+fi]);if(frame<0||frame>=NFRAMES)return 2;
        if(frame>=CUT_BLACK){memset(pixels.data(),0,pixels.size());if(fwrite(pixels.data(),1,pixels.size(),stdout)!=pixels.size())return 3;continue;}
        int take=camera(frame,w,h,0,0,0,0).take.x;
        if(take!=last){
            life={};if(take>=BENEATH){sea::build(take);life.bake("Below");} last=take;
        }
        int n=samples;
        if(auto v=getenv(("SAMPLES"+std::to_string(take+1)).c_str()))n=std::clamp(atoi(v),1,128);
        auto cmd=[queue commandBuffer];Shot s;
        auto palette=[gpu newBufferWithLength:n*sizeof(Poses) options:MTLResourceStorageModeShared];
        bool useAmbient=take==LISTEN||take==BENEATH||frame<462;
        auto inputs=[&](Pass e){
            [e setFragmentTexture:noise atIndex:0];[e setFragmentTexture:planet atIndex:1];
            [e setFragmentTexture:shadow atIndex:2];[e setFragmentTexture:terrainZ atIndex:3];
            [e setFragmentTexture:ocean atIndex:6];
            [e setFragmentBytes:axes length:sizeof(axes) atIndex:3];
            for(int k=0;k<probes;k++)[e setFragmentTexture:ambient[k] atIndex:7+k];
        };
        for(int j=0;j<n;j++){
            float dt=(j+.5f)/n-.5f,idx=j-(n-1)*.5f;
            float u=idx*.754877666f;u-=roundf(u);float v=idx*.569840296f;v-=roundf(v);
            if(n==2){u=dt;v=-u;}
            float phase=T*.381966011f*j;
            float blade=cosf(Pi/9)/cosf(remainderf(phase,T/9));
            float ap=n==1?0:blade*sqrtf(fmodf((j+.5f)*.438579f+.0881f,1));
            float ft=frame+.24f+dt*(take==ASCENT?.323f:.458f);
            s=camera(ft,w,h,u,v,ap*cosf(phase),ap*sinf(phase));s.time.z=j;s.time.w=n;
            auto *pose=new((char*)palette.contents+j*sizeof(Poses))Poses{};
            suit::pose(s,*pose);
            if(take>=BENEATH)sea::pose(s,*pose);
            Pass e;
            if(!j&&useAmbient){
                Shot r=s;r.shadow.w=1.36f;
                for(int k=0;k<probes;k++){
                    r.light=axes[3*k];r.lx=axes[3*k+1];r.ly=axes[3*k+2];
                    e=begin(cmd,nil,ambient[k],shadePS,r);
                    [e setDepthStencilState:dsLight];eva.draw(e,palette,0);[e endEncoding];
                }
            }
            if(!j||take==LISTEN||take==BENEATH){
                e=begin(cmd,nil,shadow,shadePS,s);[e setDepthStencilState:dsLight];eva.draw(e,palette,j);[e endEncoding];
            }
            if(!j&&take<=BENEATH){
                Shot r=s;r.take.w=1;r.eye.y*=-1;r.right.y*=-1;r.up.y*=-1;r.ahead.y*=-1;
                r.info.x=mw;r.info.y=mh;r.info.z=0;r.info.w=0;
                e=begin(cmd,mirror,mirrorZ,geomPS,r,true);inputs(e);[e setDepthStencilState:dsMain];
                eva.draw(e,palette,j);if(take!=BENEATH)land.draw(e,palette,j);[e endEncoding];mips(cmd,mirror);
            }
            if(take>=BENEATH&&life.n){
                e=begin(cmd,ocean,nil,seaPS,s,true);[e setFragmentTexture:noise atIndex:0];
                life.draw(e,palette,j);[e endEncoding];mips(cmd,ocean);
            }
            e=begin(cmd,color,depth,skyPS,s);
            inputs(e);[e setFragmentTexture:cracks atIndex:4];[e setFragmentTexture:mirror atIndex:5];[e setFragmentTexture:ocean atIndex:6];
            [e setDepthStencilState:dsBG];quad(e);
            [e setRenderPipelineState:geomPS];[e setDepthStencilState:dsMain];
            eva.draw(e,palette,j);
            if(take!=BENEATH)land.draw(e,palette,j);
            [e endEncoding];
            e=begin(cmd,layer[j%2],nil,compPS,s);
            [e setFragmentTexture:color atIndex:0];[e setFragmentTexture:depth atIndex:1];[e setFragmentTexture:layer[1-j%2] atIndex:2];
            quad(e);[e endEncoding];
        }
        Tex img=layer[(n-1)%2],prev=img;
        if(s.take.y>0){
            Pass e=begin(cmd,focused,nil,dofPS,s);[e setFragmentTexture:img atIndex:0];quad(e);[e endEncoding];img=prev=focused;
        }
        for(int l=0;l<8;l++){
            Pass e=begin(cmd,bloom[l],nil,blurPS,s);[e setFragmentTexture:prev atIndex:0];quad(e);[e endEncoding];prev=bloom[l];
        }
        Pass e=begin(cmd,output,nil,endPS,s);[e setFragmentTexture:img atIndex:0];
        for(int l=0;l<8;l++)[e setFragmentTexture:bloom[l] atIndex:l+1];quad(e);[e endEncoding];finish(cmd);
        [output getBytes:pixels.data() bytesPerRow:w*pixelBytes fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
        if(fwrite(pixels.data(),1,pixels.size(),stdout)!=pixels.size())return 3;
        if(fi==0||fi%12==11||fi==frames-1)fprintf(stderr,"frame %d | %.3fs elapsed | %.1f ms gpu\n",frame,std::chrono::duration<double>(std::chrono::steady_clock::now()-clockStart).count(),(cmd.GPUEndTime-cmd.GPUStartTime)*1000);
    }
}}
