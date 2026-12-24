#pragma once
namespace terrain {
float fb(float x,float z,int k){
    float sum=0,amp=.729f;
    for(int i=0;i<k;i++){
        float a=noise2(x,z);sum+=amp*(1-2*fabsf(2*a-1));
        float q=x*1.78f+z*1.01f;
        z=z*1.78f-x*1.01f+18;x=q-1; amp*=.568f;
    }
    return sum;
}
void mountain(float dist,float height,float phase,int n,int m,bool panoramic){
    // Preserve the original angular density when closing the ridge behind the viewer.
    const float arc=panoramic ? T : 3.86f;
    patch(panoramic ? int(n*T/3.86f) : n,m,[=](float u,float v){
        float a=(u-.5f)*arc;
        float x=sinf(a),z=-cosf(a);
        float r=dist*(.77f+.62f*v+.095f*fb(2*x+phase,z+v*1.36f,5));
        float off=phase+v*2.6f, y=fb(x*6+phase,z*6-off,6);
        float detail=fb(24*x+off*1.6f,24*z+off,5);
        float bank=fb(x*3+phase*2,z*3-.67f*off,4);
        float w=.346f+.65f*bank+.33f*y+.135f*detail;
        float s=powf(sinf(sat(v)*3.14159f),.81f);
        float scale=.29f+.53f*ease(.04f,1.31f,fabsf(a-.21f));
        return V{x*r,height*(scale*w*s-.034f),z*r};
    },ICE_WALL,phase,1,panoramic);
}
// The margin of a plate is made up of irregular, tilted prismatic ice blocks.
// A broken lip on their upper edges catches low angle sunlight.
void block(V pos,float w,float h,float d,float tilt,int mat){
    int n=5+int(rnd()*4);
    float chroma=rnd(.54f,1.21f);
    float pitch=rnd(-.32f,.32f);
    Scope S(move(pos)*turn(Y,tilt)*turn(X,pitch)*turn(Z,rnd(-.35f,.35f)));
    V ring[8],rim[8],base[8];V peak{w*rnd(-.28f,.28f),h*rnd(.82f,1.16f),d*rnd(-.34f,.34f)};
    for(int i=0;i<n;i++){
        float a=T*(i+rnd(-.21f,.21f))/n;
        V v=V{w*cosf(a),0,d*sinf(a)}*rnd(.75f,1.16f);
        ring[i]=v+rnd(.28f,.71f)*h*Y;
        float slope=rnd(.121f,.36f);
        rim[i]=mixLinear(ring[i],peak,slope)+Y*h*rnd(.07f,.29f);
        base[i]=v*rnd(.8f,1.34f)-Y*h*.91f;
    }
    auto shard=[&](V a,V b,V c,float v){
        V n=norm(cross(b-a,c-a));
        auto j=point(a,n,mat,v,{0,0});point(b,n,mat,v,{1,0});point(c,n,mat,v,{0,1});tri(j,j+1,j+2);
    };
    for(int i=0;i<n;i++){
        int j=(i+1)%n;
        shard(base[i],ring[i],ring[j],chroma);shard(base[i],ring[j],base[j],chroma);
        shard(ring[i],rim[i],rim[j],chroma);shard(ring[i],rim[j],ring[j],chroma);
        shard(rim[i],peak,rim[j],chroma);
    }
}
void pressure(V a,V b,float width,float height,float warp,int count){
    float k=rnd(1,19);
    V d=b-a,r=norm(cross(d,Y));
    auto center=[=](float t){return a+t*d+r*(warp*fb(t*4.6f,k,5));};
    patch(std::min(490,count),33,[&](float u,float v){
        V p=center(u)+r*((v-.5f)*width*2);
        float shape=bell((v-.5f)*5)*ease(0,.14f,u)*ease(1,.79f,u)*(.69f+.43f*sinf(21.f*u+k)),h=noise2(u*31,k)*.77f+fb(u*32,v*2+k,5)*.5f+.19f;
        return p+Y*(height*(shape*h-.11f));
    },SERAC,k,-1);
    for(int i=0;i<count;i++){
        float u=rnd(),x=rnd(-1,1),s=rnd(.063f,.94f)*height*(.25f+.86f*bell(x*2.4f));
        V p=center(u)+r*x*width;
        if(fabsf(p.z)<.66f&&fabsf(p.x+2)<5.73f)continue;
        V size{s*rnd(.42f,1.49f),s*rnd(.34f,1.26f),s*rnd(.27f,1.f)};
        block(p,size.x,size.y,size.z,rnd(-.9f,.9f),FLOE);
    }
}
void build(bool panoramic){
    seed=295;
    mountain(2250,247,7.4f,1330,74,panoramic);
    mountain(936,58,5.7f,1014,69,panoramic);
    mountain(497,21,1.9f,994,51,panoramic);
    pressure(V{-123,0,-46},V{89,0,-31},6,1.175f,4.17f,1934);
    pressure(V{-94,0,-8.5f},V{14,0,-18.5f},4,.63f,1.4f,920);
    pressure(V{5.8f,0,-9},V{112,0,5},3.4f,.966f,.94f,812);
    pressure(V{-31,0,2.6f},V{-6.52f,0,-3.16f},1.6f,.417f,.64f,427);
    pressure(V{-4.3f,0,-4.9f},V{10,0,-2.91f},.62f,.078f,.193f,291);
    pressure(V{-24,0,5.7f},V{3.23f,0,4.23f},.83f,.153f,.39f,458);
    pressure(V{-21,0,23},V{14,0,12.86f},.96f,.182f,.72f,590);
    pressure(V{-38,0,28},V{4.2f,0,29.9f},.48f,.121f,.22f,435);
    for(int i=0;i<1500;i++){
        V a=V{rnd(-31,34),0,rnd(-18,33)};
        float scale=rnd(.018f,.14f);
        if(i<221){a=V{rnd(-4,3),0,rnd(-4,2.8f)};scale*=.29f;}
        if(fabsf(a.z)<.54f&&fabsf(a.x+2.3f)<3.33f)continue;
        for(int j=0;j<5;j++){
            float s=scale*(j?.32f:.89f)*rnd(.37f,1.05f);
            V p=a+V{rnd(-6,6),0,rnd(-3,3)}*scale;
            float height=s*rnd(.32f,.83f),depth=s*rnd(.58f,1.29f);
            block(p,s*1.19f,height,depth,rnd(0,T),ICE_EDGE);
        }
    }
}
}
