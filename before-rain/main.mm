#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <chrono>
#include <cstdlib>
#include <fstream>
#include <iostream>
#include <string>
#include "camera.hpp"
#include "parasol.hpp"
#include "street.hpp"
size_t opaque,streetCount,glassStart;
void buildScene(int stage){
    verts.clear(); inds.clear();seed=719;local={};joint=0;channel=0;
    if(stage==RING){
        finale::build();

        opaque=glassStart=streetCount=inds.size();
    }else{
        street::build(stage);
        streetCount=inds.size();
        local={};joint=0;channel=0;seed=735;
        prop::build(stage);
        opaque=inds.size();
        panel(O,X*2300,Z*2300,ROAD);
        glassStart=inds.size();
        prop::glass(stage);
    }
    for(auto &v:verts) if(!std::isfinite(simd_reduce_add(v.p+v.n+v.a))||v.a.z<0||v.a.z>=JOINTS){fprintf(stderr,"nonfinite vertex %tu material %.0f bone %.0f position %g %g %g\n",&v-verts.data(),v.p.w,v.a.z,v.p.x,v.p.y,v.p.z);exit(1);}
}
void pose(Shot &s,Poses &p){
    if(s.stage.x==RING){
        finale::pose(s,p);
    }else{
        street::pose(s,p);
        prop::pose(s,p);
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
Pass begin(Cmd cb,Tex color, Tex depth, PS ps,const Shot& shot,bool load=false){
    auto d=[MTLRenderPassDescriptor renderPassDescriptor];
    if(color){auto c=d.colorAttachments[0]; c.texture=color;c.loadAction=MTLLoadActionDontCare;c.storeAction=MTLStoreActionStore;}
    if(depth){auto c=d.depthAttachment;c.texture=depth;c.clearDepth=color?0:1;c.loadAction=load?MTLLoadActionLoad:MTLLoadActionClear;c.storeAction=MTLStoreActionStore;}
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
    gpu=MTLCreateSystemDefaultDevice();if(!gpu)return 1;queue=[gpu newCommandQueue];
    std::string src;
    for(std::string file:{"common.metal","shared.h","street_ids.h","finale_ids.h","surface.metal","street.metal","finale.metal","chrome.metal","atmosphere.metal","env.metal","water.metal","optics.metal"}){
        std::ifstream stream(file);
        if(!stream){std::cerr<<"missing "<<file<<"\n";return 1;}
        src+="\n#line 1 \""+file+"\"\n"+std::string(std::istreambuf_iterator<char>(stream),{});
    }
    NSError *err=nil;lib=[gpu newLibraryWithSource:[NSString stringWithUTF8String:src.c_str()] options:nil error:&err];check(err,lib!=nil);
    auto skyPS=makePS(@"screen",@"drawSky",hdr,true);
    auto geomPS=makePS(@"model",@"material",hdr,true),copyPS=makePS(@"screen",@"copyBase",hdr,true),glassPS=makePS(@"model",@"clearCoat",hdr,true);
    auto compPS=makePS(@"screen",@"composite",hdr),blurPS=makePS(@"screen",@"downsample",hdr),endPS=makePS(@"screen",@"grade",rgb);
    auto rainPS=makePS(@"precip",@"rainPixel",hdr,true),dofPS=makePS(@"screen",@"aperture",hdr);
    auto ds=[MTLDepthStencilDescriptor new];ds.depthWriteEnabled=YES;
    ds.depthCompareFunction=MTLCompareFunctionGreater;
    auto dsMain=[gpu newDepthStencilStateWithDescriptor:ds];
    auto noise=texture(512,512,MTLPixelFormatRGBA8Unorm,false,true);
    std::mt19937 gen(482); std::vector<uint32_t> randbuf(512*512); for(auto& v:randbuf)v=gen();
    [noise replaceRegion:MTLRegionMake2D(0,0,512,512) mipmapLevel:0 withBytes:randbuf.data() bytesPerRow:512*4];
    auto color=texture(w,h,hdr),depth=texture(w,h,depthFmt),wet=texture(w,h,hdr);
    int mw=w*2/3,mh=h*2/3;
    auto focused=texture(w,h,hdr);
    auto mirror=texture(mw,mh,hdr),mirrorZ=texture(mw,mh,depthFmt);
    Tex layer[2]={texture(w,h,hdr),texture(w,h,hdr)},bloom[8];
    for(int l=0;l<8;l++)bloom[l]=texture(std::max(1,w>>(l+1)),std::max(1,h>>(l+1)),hdr);
    auto output=texture(w,h,rgb,false,true);
    std::vector<uint32_t> pixels(w*h);auto clockStart=std::chrono::steady_clock::now();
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
        if(stage==RING&&getenv("RING_SAMPLES"))n=std::max(1,atoi(getenv("RING_SAMPLES")));
        auto cmd=[queue commandBuffer];Shot s;
        auto palette=[gpu newBufferWithLength:n*sizeof(Poses) options:MTLResourceStorageModeShared];
        auto geometry=[&](Pass e,int j,size_t from,size_t to){
            if(to<=from)return;
            [e setVertexBuffer:vb offset:0 atIndex:0];[e setVertexBuffer:palette offset:j*sizeof(Poses) atIndex:2];
            [e drawIndexedPrimitives:MTLPrimitiveTypeTriangle indexCount:to-from indexType:MTLIndexTypeUInt32 indexBuffer:ib indexBufferOffset:from*4];
        };
        for(int j=0;j<n;j++){
            float timeOffset=(j+.5f)/n-.5f,idx=j-(n-1)*.5f;
            float u=idx*.754877666f;u-=roundf(u);float v=idx*.569840296f;v-=roundf(v);
            if(n==2){u=timeOffset;v=-u;}
            float phase=T*.381966011f*j;
            float blade=cosf(Pi/9)/cosf(remainderf(phase,T/9));
            float ap=n==1?0:blade*sqrtf(fmodf((j+.5f)*.438579f+.0881f,1));
            float ft=frame+.26f+timeOffset*.492f;
            s=camera(ft/24,w,h,u,v,ap*cosf(phase),ap*sinf(phase));s.time.z=j;s.time.w=n;
            auto *bones=new((char*)palette.contents+j*sizeof(Poses))Poses{};
            pose(s,*bones);
            if(stage!=RING && s.eye.y<240 && j==0){
                Shot r=s;r.stage.w=1;r.eye.y*=-1;r.right.y*=-1;r.up.y*=-1;r.ahead.y*=-1;r.info.x=mw;r.info.y=mh;
                if(stage==CLOSE){
                    r.eye=q(V{0,.31f,-1.45f},.655f);
                    r.right=q(-X,1.f);r.ahead=q(norm(Z+.31f*Y));r.up=q(norm(Y-.31f*Z),.03f);
                    r.info.z=0;r.info.w=0;
                }
                Pass e=begin(cmd,mirror,mirrorZ,skyPS,r);
                [e setFragmentTexture:noise atIndex:0];quad(e);
                [e setRenderPipelineState:geomPS];[e setDepthStencilState:dsMain];
                [e setFragmentTexture:noise atIndex:1];geometry(e,j,0,stage==CLOSE?streetCount:opaque);[e endEncoding];
            }
            Pass e=begin(cmd,color,depth,skyPS,s);
            [e setFragmentTexture:noise atIndex:0];quad(e);
            [e setRenderPipelineState:geomPS];[e setDepthStencilState:dsMain];
            [e setFragmentTexture:mirror atIndex:1];geometry(e,j,0,glassStart);[e endEncoding];
            Tex image=color;
            if(stage!=RING){
                e=begin(cmd,wet,depth,copyPS,s,true);
                [e setFragmentTexture:color atIndex:0];quad(e);
                [e setDepthStencilState:dsMain];[e setRenderPipelineState:glassPS];
                [e setFragmentTexture:noise atIndex:1];[e setFragmentTexture:mirror atIndex:2];geometry(e,j,glassStart,count);
                [e endEncoding];
                e=begin(cmd,color,depth,copyPS,s,true);
                [e setFragmentTexture:wet atIndex:0];quad(e);
                [e setDepthStencilState:dsMain];[e setRenderPipelineState:rainPS];
                [e drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:(s.time.x>19?54000:59000)];
                [e endEncoding];
            }
            e=begin(cmd,layer[j%2],nil,compPS,s);
            [e setFragmentTexture:noise atIndex:3];[e setFragmentTexture:image atIndex:0];[e setFragmentTexture:depth atIndex:1];[e setFragmentTexture:layer[1-j%2] atIndex:2];
            quad(e);[e endEncoding];
        }
        Tex img=layer[(n-1)%2],prev=img;
        if(stage!=RING){
            Pass ap=begin(cmd,focused,nil,dofPS,s);[ap setFragmentTexture:img atIndex:0];
            quad(ap);[ap endEncoding];img=prev=focused;
        }
        for(int l=0;l<8;l++){
            Pass e=begin(cmd,bloom[l],nil,blurPS,s);[e setFragmentTexture:prev atIndex:0];quad(e);[e endEncoding];prev=bloom[l];
        }
        Pass e=begin(cmd,output,nil,endPS,s);[e setFragmentTexture:img atIndex:0];
        for(int l=0;l<8;l++)[e setFragmentTexture:bloom[l] atIndex:l+1];
        quad(e);[e endEncoding];finish(cmd);
        [output getBytes:pixels.data() bytesPerRow:w*4 fromRegion:MTLRegionMake2D(0,0,w,h) mipmapLevel:0];
        if(fwrite(pixels.data(),4,pixels.size(),stdout)!=pixels.size())return 3;
        if(fi==0||fi%12==11||fi==frames-1)fprintf(stderr,"frame %d | %.3fs total | %.1f ms gpu\n",frame,std::chrono::duration<double>(std::chrono::steady_clock::now()-clockStart).count(),(cmd.GPUEndTime-cmd.GPUStartTime)*1000);
    }
}}
