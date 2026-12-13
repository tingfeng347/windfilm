#pragma once
#include <algorithm>
#include <cmath>
#include <concepts>
#include <type_traits>

namespace windfilm {
// A vec3 in a transform starts on a 16-byte boundary, including in arrays of bones.
struct Vec2 {
    static constexpr int components = 2;
    float x, y;
    constexpr float& operator[](int i) { return i == 0 ? x : y; }
};
struct alignas(16) Vec3 {
    static constexpr int components = 3;
    float x, y, z;
    float padding = 0; // Bone buffers are serialized verbatim, including the fourth word.
    constexpr float& operator[](int i) { return i == 0 ? x : i == 1 ? y : z; }
};
struct alignas(16) Vec4 {
    static constexpr int components = 4;
    float x, y, z, w;
    constexpr float& operator[](int i) { return i == 0 ? x : i == 1 ? y : i == 2 ? z : w; }
    constexpr Vec3 xyz() const { return {x,y,z}; }
    constexpr void setXYZ(Vec3 v) { x=v.x; y=v.y; z=v.z; }
};
static_assert(sizeof(Vec3) == 16 && sizeof(Vec4) == 16 && alignof(Vec4) == 16);

template<class T>
concept Vector = std::same_as<T,Vec2> || std::same_as<T,Vec3> || std::same_as<T,Vec4>;

template<Vector T>
constexpr T splat(float value) {
    T v{};
    for (int i=0; i<T::components; ++i) v[i]=value;
    return v;
}
template<Vector T>
constexpr T operator+(T a, T b) {
    for (int i=0; i<T::components; ++i) a[i]+=b[i];
    return a;
}
template<Vector T>
constexpr T operator-(T a, T b) {
    for (int i=0; i<T::components; ++i) a[i]-=b[i];
    return a;
}
template<Vector T>
constexpr T operator*(T a, T b) {
    for (int i=0; i<T::components; ++i) a[i]*=b[i];
    return a;
}
template<Vector T>
constexpr T operator/(T a, T b) {
    for (int i=0; i<T::components; ++i) a[i]/=b[i];
    return a;
}
template<Vector T> constexpr T operator-(T v) { return T{} - v; }
template<Vector T> constexpr T operator+(T v, float s) { return v + splat<T>(s); }
template<Vector T> constexpr T operator-(T v, float s) { return v - splat<T>(s); }
template<Vector T> constexpr T operator*(T v, float s) { return v * splat<T>(s); }
template<Vector T> constexpr T operator*(float s, T v) { return v * s; }
template<Vector T> constexpr T operator/(T v, float s) { return v / splat<T>(s); }
template<Vector T> constexpr T& operator+=(T& a, T b) { return a = a+b; }
template<Vector T> constexpr T& operator-=(T& a, T b) { return a = a-b; }
template<Vector T> constexpr T& operator*=(T& a, float s) { return a = a*s; }
template<Vector T> constexpr T& operator/=(T& a, float s) { return a = a/s; }

template<Vector T>
constexpr float inner(T a, T b) {
    float sum=0;
    for (int i=0; i<T::components; ++i) sum+=a[i]*b[i];
    return sum;
}
template<Vector T> inline float length(T v) { return std::sqrt(inner(v,v)); }
template<Vector T> inline T normalized(T v) { return v * (1.0f / length(v)); }
constexpr Vec3 crossProduct(Vec3 a, Vec3 b) {
    return {a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x};
}
inline Vec3 clampPoint(Vec3 p, Vec3 low, Vec3 high) {
    for (int i=0; i<3; ++i) p[i] = std::clamp(p[i],low[i],high[i]);
    return p;
}
} // namespace windfilm
