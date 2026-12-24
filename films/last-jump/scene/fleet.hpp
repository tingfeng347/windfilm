#include <numbers>
// The waiting fleet. Tall split crescents, three nested spines, empty luminous hearts.
void buildFleet(){
    auto profile=[](float t,int side,float stride) -> V {
        float r=2.4f+stride+6.1f*powf(fmaxf(0,sinf(t*std::numbers::pi)),.78f)+3*(t-.5f);
        return {side*r,-17+t*36,(1-t)*7+7*cosf(4.2f*t)};
    };
    auto ribbon=[](V a,V b,float r,float q,int m,float f=1.f){
        V l=unit(b-a),x=unit(crossV(l,V{.01f,.05f,1})),y=crossV(l,x);
        V norm[4]={x,y,-x,-y};
        for(int k=0;k<4;k++){
            V u=norm[k],v=norm[(k+1)%4],n=unit(u+v);
            tri(a+u*r,b+u*q,a+v*r,n,n,n,m,f);
            tri(a+v*r,b+u*q,b+v*q,n,n,n,m,f);
        }
    };
    for(int i:{-1,1}){
        for(int s=0;s<15;s++){
            float a=s/15.f,b=(s+1)/15.f;
            auto r=[](float t){return .03f+powf(fmaxf(0,sinf(std::numbers::pi*t)),1.75f)*3.16f;};
            V p=profile(a,i,0),q=profile(b,i,0);
            ribbon(p,q,r(a),r(b),s%3==0?20:21);
            if(s>1&&s<14)ribbon(p+V{-.3f*i,0,r(a)},q+V{-.3f*i,0,r(b)},.17f,.19f,22);
            if(s>=2&&s<=11){
                V g=profile(a,i,2.4f)+V{0,0,.7f};
                V h=profile(b,i,2.5f)+V{0,0,1.9f};
                ribbon(g,h,.34f,.07f,21);
            }
            if(s>3&&s<12)ribbon(profile(a,i,3.6f),profile(b,i,3.6f),r(a)*.28f,r(b)*.28f,20);
        }
        ribbon(V{i*4.f,-7,1},V{i*1.f,-2,0},1.2f,1.5f,21);
        ribbon(V{i*1.f,2,0},V{i*5.f,7,-4},1.5f,1.1f,21);
        ribbon(V{i*3.f,-8.f,6},V{i*1.f,-22.f,13},.8f,.01f,20);
    }
    for(int i=0;i<18;i++){
        float a=6.283185f*i/18,b=6.283185f*(i+1)/18;
        ribbon(V{3.8f*sinf(a),6.4f*cosf(a),2.6f},V{3.8f*sinf(b),6.4f*cosf(b),2.6f},.17f,.17f,i%3==0?22:21,.32f);
    }
    ribbon(V{0,-8,0},V{0,-2,1},.05f,2.4f,20);
    ribbon(V{0,-2,1},V{0,8,-3},2.4f,.1f,20);
    ribbon(V{0,-3,3},V{0,2,2},.3f,.68f,22,4);
}
std::vector<Q> fleetPositions(){
    std::vector<Q> fleet;
    for(int side:{-1,1}) for(int row=0;row<42;row++) for(int i=0;i<38;i++){
        float z=121-67*row+13*(i%2);
        float x=side*(91.f+row*1.65f+i*45.f);
        float y=9.4f*i+.48f*row-38.f;
        float sc=(i%6==0&&row%4==0?1.14f:.64f);
        fleet.push_back(Q{x,y,z,sc});
    }
    return fleet;
}
