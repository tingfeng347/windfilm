#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <numbers>
#include <vector>

namespace chaochi {

// Packed attributes for interchange. Positions are local metres above chart
// datum, Y up. Front faces wind counterclockwise. Colors are sRGB 0xRRGGBB.
struct Vec { float x, y, z; };
struct Vertex { Vec position, normal; std::uint32_t color; int material; };
struct Mesh {
    std::vector<Vertex> vertices;
    std::vector<std::uint32_t> indices;
};
struct Camera {
    Vec eye, target;
    float fov; // Vertical, degrees.
};
struct Station {
    Mesh mesh;
    Mesh afloat; // Waterline y=0. Translate this group using the observed level.
    Camera aerial, walk, reverse, close;
    Vec walkMin, walkMax;
};

namespace site {
enum Surface : int {
    Paint = 0, Metal, Wood, Brick, Rock, Concrete, Glass, Leaf, Rubber, Roof, Light, StationSign
};
struct Coat { std::uint32_t color; int material = Paint; };
inline constexpr float turn = 2 * std::numbers::pi_v<float>;
inline constexpr Vec X{1,0,0}, Y{0,1,0}, Z{0,0,1};
constexpr Vec operator+(Vec a, Vec b) { return {a.x+b.x,a.y+b.y,a.z+b.z}; }
constexpr Vec operator-(Vec a, Vec b) { return {a.x-b.x,a.y-b.y,a.z-b.z}; }
constexpr Vec operator-(Vec a) { return {-a.x,-a.y,-a.z}; }
constexpr Vec operator*(Vec a, float s) { return {a.x*s,a.y*s,a.z*s}; }
constexpr float dot(Vec a, Vec b) { return a.x*b.x+a.y*b.y+a.z*b.z; }
constexpr Vec cross(Vec a, Vec b) {
    return {a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x};
}
inline Vec unit(Vec a) { return a*(1/std::sqrt(dot(a,a))); }
inline Vec side(Vec axis) {
    return unit(cross(std::abs(axis.y)>.96f?Z:Y,axis));
}
inline Vec bend(Vec a, Vec b, Vec c, Vec d, float t) {
    float s=1-t;
    return a*(s*s*s)+b*(3*s*s*t)+c*(3*s*t*t)+d*(t*t*t);
}
inline Coat tone(Coat c, float k) {
    auto channel=[&](int i){
        return std::uint32_t(std::clamp(float((c.color>>i)&255)*k,0.f,255.f))<<i;
    };
    return {channel(16)|channel(8)|channel(0),c.material};
}
struct Random {
    std::uint32_t state;
    float operator()(float a=0, float b=1) {
        state=state*1664525u+1013904223u;
        return a+(b-a)*float(state>>8)/16777216.f;
    }
};

// Rigid local frames keep station pieces reusable without touching the film
// renderer's global mesh, bone, transform, or RNG state.
struct Builder {
    Mesh& out;
    Vec origin{}, right=X, up=Y, front=Z;
    Vec dir(Vec v) const { return right*v.x+up*v.y+front*v.z; }
    Vec at(Vec p) const { return origin+dir(p); }
    Builder placed(Vec p, float yaw=0) const {
        float a=std::cos(yaw), b=std::sin(yaw);
        return {out,at(p),right*a-front*b,up,right*b+front*a};
    }
    std::uint32_t vertex(Vec p, Vec n, Coat c) const {
        out.vertices.push_back({at(p),dir(n),c.color,c.material});
        return std::uint32_t(out.vertices.size()-1);
    }
    void tri(std::uint32_t a, std::uint32_t b, std::uint32_t c) const {
        out.indices.insert(out.indices.end(),{a,b,c});
    }
    void quad(std::uint32_t a, std::uint32_t b, std::uint32_t c, std::uint32_t d) const {
        out.indices.insert(out.indices.end(),{a,b,c,a,c,d});
    }
    void triangle(Vec a, Vec b, Vec c, Coat m) const {
        Vec n=unit(cross(b-a,c-a));
        auto i=vertex(a,n,m);
        vertex(b,n,m); vertex(c,n,m);
        tri(i,i+1,i+2);
    }
    void face(Vec a, Vec b, Vec c, Vec d, Coat m) const {
        Vec n=unit(cross(b-a,d-a));
        auto i=vertex(a,n,m);
        vertex(b,n,m); vertex(c,n,m); vertex(d,n,m);
        quad(i,i+1,i+2,i+3);
    }
    void panel(Vec p, Vec width, Vec height, Coat m) const {
        Vec w=width*.5f, h=height*.5f;
        face(p-w-h,p+w-h,p+w+h,p-w+h,m);
    }
    // A true clipped edge remains visible under grazing light and when exported.
    void box(Vec p, Vec size, Coat m, float bevel=0) const {
        float r=std::min({bevel,size.x*.45f,size.y*.45f,size.z*.45f});
        Vec a=X*(size.x*.5f-r), b=Y*(size.y*.5f-r), c=Z*(size.z*.5f-r);
        for(float i:{-1.f,1.f}){
            panel(p+(c+Z*r)*i,a*(2*i),b*2,m);
            panel(p+(a+X*r)*i,c*(-2*i),b*2,m);
            panel(p+(b+Y*r)*i,a*(2*i),c*(-2),m);
        }
        if(r<=0) return;
        for(float i:{-1.f,1.f}) for(float j:{-1.f,1.f}){
            auto edge=[&](Vec base,Vec u,Vec v,Vec along){
                Vec t=along*(i*j);
                face(base+u-t,base+v-t,base+v+t,base+u+t,m);
            };
            edge(p+a*i+b*j,X*(r*i),Y*(r*j),c);
            edge(p+b*i+c*j,Y*(r*i),Z*(r*j),a);
            edge(p+c*i+a*j,Z*(r*i),X*(r*j),b);
            for(float k:{-1.f,1.f}){
                Vec e=p+a*i+b*j+c*k;
                Vec u=e+X*(r*i), v=e+Y*(r*j), w=e+Z*(r*k);
                if(i*j*k>0) triangle(u,v,w,m);
                else triangle(v,u,w,m);
            }
        }
    }
    void beam(Vec a, Vec b, float width, float height, Coat m, float bevel=0) const {
        Vec z=unit(b-a), x=side(z);
        Builder f{out,at((a+b)*.5f),dir(x),dir(cross(z,x)),dir(z)};
        f.box({},{width,height,std::sqrt(dot(b-a,b-a))},m,bevel);
    }
    void rod(Vec a, Vec b, float radius, Coat m, int n=10, float endRadius=-1, bool cap=true) const {
        Vec z=unit(b-a), x=side(z), y=cross(z,x);
        if(endRadius<0) endRadius=radius;
        float slope=(radius-endRadius)/std::sqrt(dot(b-a,b-a));
        auto start=std::uint32_t(out.vertices.size());
        auto stride=cap?4u:2u;
        for(int i=0;i<n;++i){
            float t=turn*i/n;
            Vec u=x*std::cos(t)+y*std::sin(t), normal=unit(u+z*slope);
            Vec lo=a+u*radius, hi=b+u*endRadius;
            auto j=vertex(lo,normal,m);
            vertex(hi,normal,m);
            if(cap){
                vertex(lo,-z,m); vertex(hi,z,m);
                if(i>1){
                    tri(start+2,j+2,j+2-stride);
                    tri(start+3,j+3-stride,j+3);
                }
            }
            auto k=i?j-stride:start+(n-1)*stride;
            quad(k,j,j+1,k+1);
        }
    }
    void oval(Vec p, Vec radii, Coat m, int sides=10, int rings=5) const {
        auto bottom=vertex(p-Y*radii.y,-Y,m);
        auto top=vertex(p+Y*radii.y,Y,m);
        for(int k=1;k<rings;++k){
            float a=turn*(.5f*k/rings-.25f);
            for(int i=0;i<sides;++i){
                float azimuth=turn*i/sides;
                Vec d{std::cos(a)*std::sin(azimuth),std::sin(a),std::cos(a)*std::cos(azimuth)};
                Vec h{d.x*radii.x,d.y*radii.y,d.z*radii.z};
                auto j=vertex(p+h,unit({d.x/radii.x,d.y/radii.y,d.z/radii.z}),m);
                auto prev=i?j-1:j+sides-1;
                if(k==1)tri(bottom,j,prev);
                else quad(prev-sides,j-sides,j,prev);
                if(k==rings-1)tri(prev,j,top);
            }
        }
    }
    // Parallel transport avoids corkscrewing cable sections around a bend.
    template<class Path>
    void tube(Path path, float radius, Coat m, int steps=12, int sides=6) const {
        Vec tangent{};
        for(int i=0;i<=steps;++i){
            float t=float(i)/steps;
            Vec p=path(t), z=unit(path(std::min(1.f,t+.001f))-path(std::max(0.f,t-.001f)));
            tangent=i?unit(tangent-z*dot(tangent,z)):side(z);
            Vec y=cross(z,tangent);
            for(int j=0;j<sides;++j){
                float a=turn*j/sides;
                Vec n=tangent*std::cos(a)+y*std::sin(a);
                auto u=vertex(p+n*radius,n,m),v=j?u-1:u+sides-1;
                if(i) quad(v-sides,u-sides,u,v);
            }
        }
    }
    void cable(Vec a, Vec b, Vec c, Vec d, float r, Coat m, int steps=10, int sides=6) const {
        tube([&](float t){return bend(a,b,c,d,t);},r,m,steps,sides);
    }
    void ring(Vec p, Vec axis, float radius, float width, Coat m, int n=24, int sides=8) const {
        Vec x=side(axis), y=cross(axis,x);
        tube([&](float t){return p+x*(radius*std::cos(t*turn))+y*(radius*std::sin(t*turn));},
             width,m,n,sides);
    }
};
} // namespace site
} // namespace chaochi
