#pragma once
#include "town.hpp"
namespace habitat {
const V centre=V{0,-337,-385};
const V sunCentre=V{-246,205,-1557};
constexpr float span=1795.f,height=1205.f;
inline V polar(float angle){return X*sinf(angle)-Z*cosf(angle);}
V dome(float a,float v,float r=0){
    return centre+polar(a)*((span-r)*cosf(v))+Y*((height-r)*sinf(v));
}
// The city's landmark spires and branching waterways are repeated at miniature scale on the ark.
void landscape(bool miniature=false){
    seed=4783;
    disc(centre-Y*9,Y,1780,15,GRASS,160);
    // World-space terrain, with four interlocking cirques encircling the basin.
    for(int i=0;i<3;i++){
        patch(miniature?189:492,miniature?22:76,[&](float x,float d){
            float a=(x-.5f)*4.88f;
            V dir=polar(a);
            float R=997.f+215.f*i+d*308.f;
            float crest=town::ridge(7.1f*a-.16f,1.75f*d+.47f,i+3);
            float v=powf(sat(sinf(d*Pi)),1.29f);
            float cut=bell((a+.21f)*3.94f);
            float alt=.255f+.207f*i+.14f*sinf(a*8.f+.33f*i);
            float h=(213.f+271.f*crest+184.f*alt)*(1-.265f*cut)*(.649f+.174f*i);
            return centre+dir*R+Y*(v*h*(1-.92f*ease(1.93f,2.44f,fabsf(a)))-21.f);
        },i==0?MOUNTAIN:i==1?SNOW:FAR,1,-1);
    }
    {
        Scope plain(move(centre));
        if(!miniature){
            for(int i=0;i<1850;i++){
                float a=T*rnd(),r=rnd(775,1230);
                V p=polar(a)*r;
                float w=rnd(24,104);
                if(fabs(p.x)<71)continue;
                float height=rnd(9,48);
                orb(p,V{w,height,w*.69f},GRASS,7,rnd(.36,1.52));
            }
            for(int i=0;i<9;i++)for(int j=0;j<27;j++){
                float x=(i-4)*57.f;
                V p=V{x,-.16f,-864+61.f*j};
                if(x==0)continue;
                orb(p,V{30,14,32},GRASS,7,.648f);
            }
        }
        box(-Y*.012f,V{68,.56f,2160},RIVER);
        for(int k:{1,-1}){
            box(X*(k*51.f)+Y*.711f,V{31,1.432f,1800},STONE);
            box(X*(k*51.f)+Y*1.5f,V{18,.25f,1800},ASPHALT);
            for(int j=0;j<6;j++){
                float x=k*(69+j*141.f);
                box(X*(x+17*k)+Y*.461f,V{21,.946f,1572.f},ASPHALT);
                if(!miniature){
                    for(int v=0;v<86;v++){
                        float z=v*17.f-800;
                        if(hypotf(x,z)>910)continue;
                        box(V{x,1.48f,z},V{2.f,1.33f,4.41f},WARM,rnd(.179,.89));
                    }
                }
            }
        }
        for(int i=0;i<12;i++){
            float z=-737.f+i*135.f;
            box(Z*z+Y*5,V{1710,7,17},ASPHALT);
            box(Z*z+Y*9.3f,V{1708,1.5f,1.15f},IVORY);
            box(Z*z+Y*8,V{134,3.8f,24},STONE);
            for(int k:{-1,1})box(Z*(z+k*12.f)+Y*9.5f,V{149,1.71f,1.67f},WARM,.47f);
        }
        // A few tall, distinctive silhouettes emerge above the cloud deck.
        town::spire(V{-162,0,-245},206,22);
        town::spire(V{196,0,-325},163,21);
        town::spire(V{-312,0,154},123,18);
        town::spire(V{422,0,-91},164,22);
        town::spire(V{62,0,376},171,17);
        for(int k:{1,-1}){
            for(int i=0;i<11;i++){
                float x=(i+.875f)*86*k;
                for(int j=0;j<22;j++){
                    float z=(j-11.f)*84;
                    if(hypotf(x,z)>948||rnd()<.21f)continue;
                    V p={x+rnd(-19,19),0,z+rnd(-19,19)};
                    float h=rnd(19.f,98.f);
                    if(rnd()<.19)h+=rnd(53,111);
                    float width=rnd(25,61);
                    if(h>108&&rnd()<.428f&&!miniature)town::block(p,width,h,width*.861f,false,true);
                    else{
                        box(p+Y*h*.5f,V{width,h,.816f*width},WINDOWS,rnd(.624f,1.19f));
                        box(p+Y*h,V{width+1.1f,2.6f,width*.85f},STONE);
                        if(h>80){
                            box(p+Y*h,V{width*.651f,18.6f,width*.6f},GLASS);
                            disc(p+Y*(h+11),Y,width*.241f,6.f,MINT,12);
                            rod(p+Y*h,p+Y*(h+28.f),1.15f,BRASS,6,1,.51f);
                        }
                    }
                    if(!miniature){
                        for(int q=0;q<3;q++){
                            float h2=rnd(14,46);
                            V a=p+az(T*q/3.1f)*39;
                            box(a+Y*h2*.5f,V{24,h2,22},WINDOWS);
                            box(a+Y*h2,V{25,1.21f,23},STONE);
                        }
                    }
                }
            }
        }
    }
}
// Primary radial frames have an upper girder, tension chord, and an alternating Warren truss.
void rib(float a,float start,float end,int n,float w){
    V out=polar(a),x=cross(out,Y);
    for(int i=0;i<n;i++){
        float u=mixLinear(start,end,float(i)/n),v=mixLinear(start,end,float(i+1)/n);
        V A=dome(a,u,13),B=dome(a,v,13);
        V c=dome(a,u,13+w*2.9f),d=dome(a,v,13+w*2.9f);
        V inward=-norm((A+B)*.5f-centre);
        beam(A,B,w*1.72f,IRON,inward,w*.73f);
        beam(c,d,w*.96f,STEEL,inward,w*.44f);
        for(int k:{-1,1}){
            V l=x*(w*k*.34f);
            beam(A+l,c+l,w*.166f,BRASS,x);
            beam(c+l,B+l,w*.181f,IRON,x);
        }
        if(i%3==0)beam(c+inward*w*.24f,d+inward*w*.24f,w*.25f,RIMLIGHT,inward,w*.195f);
        if(i%4==0){
            box(c+inward*w*.189f,V{w*1.41f,w*.67f,w*.82f},IRON,.74f,x,inward,norm(B-A));
            box(c+inward*w*.573f,V{w*.75f,w*.16f,w*.18f},WARM,1.47f,x,inward,norm(B-A));
        }
    }
}
void superstructure(){
    seed=336;
    // The forward shell is left open towards the rear observation hatch.
    patch(160,54,[](float u,float v){return dome((u-.5f)*4.89f,v*(Pi*.5f-.001f));},CEILING);
    for(int i=-15;i<=15;i++){
        float a=i*.159f;
        bool centreline=fabsf(a)<.46f;
        rib(a,centreline?.553f:.045f,1.56f,23,i%2?9.2f:16.f);
    }
    for(int j=0;j<9;j++){
        float v=.091f+j*.162f;
        float w=j==3?37:15;
        for(int i=-60;i<60;i++){
            float u=2.396f*i/60,b=2.396f*(i+1)/60;
            if(j<3&&fabsf(u)<.368f)continue;
            V a=dome(u,v,24),c=dome(b,v,24),y=-polar((u+b)*.5f);
            beam(a,c,w,CHIP,y,w*.61f);
            beam(a-Y*(w*.33f),c-Y*(w*.33f),w*.19f,BRASS,y,w*1.05f);
            if(i%4!=0)beam(a+y*(w*.344f),c+y*(w*.344f),w*.104f,RIMLIGHT,y,w*.124f,.84f);
        }
    }
    disc(centre+Y*(height-8),Y,201,61,IRON,72);
    for(int i=0;i<4;i++){
        rim(centre+Y*(height-49-12*i),Y,181-i*31,25,21,i==3?BRASS:STEEL,72);
        rim(centre+Y*(height-62-12*i),Y,187-i*31,4,5,WARM,72);
    }
}
void lightEngine(){
    Scope lamp(move(sunCentre));
    // Nested incandescent diffuser, louvres and a split retaining rim.
    disc(-Z*18,Z,182,43,IRON,132);
    disc(Z*8,Z,134.9f,11.4f,SOLAR,192);
    rim(Z*13,Z,138,5,8,BRASS,184);
    rim(Z*7,Z,144,7,11,INK,156);
    rim(Z*19,Z,150,10,14,STEEL,152);
    rim(Z*24,Z,154,4,9,CORONA,154);
    rim(Z*11,Z,162,13,12,BRASS,154);
    rim(Z*2,Z,181,13,21,IRON,154);
    rim(-Z*16,Z,195,8,14,COPPER,154);
    torus(-Z*7,Z,193,2.07f,BRASS,144,8);
    fasteners(Z*19,Z,165,40,3.74f,STEEL);
    for(int j=0;j<48;j++){
        V a=radial(T*j/48),b=cross(Z,a);
        box(a*178+Z*12,V{27,11,19},j%2?STEEL:INK,1,a,b,Z);
        box(a*179+Z*22,V{17,3,2.78f},CORONA,.8f,a,b,Z);
        if(j%3==0){
            box(a*197,V{24,19,36},CHIP,1,a,b,Z);
            box(a*205+Z*15,V{11,11,13},BRASS,1,a,b,Z);
        }
    }
    {
        Scope roll({},ORRERY);
        for(int i=0;i<96;i++){
            V a=radial(T*i/96),b=cross(Z,a);
            box(a*141+Z*22,V{9,3.21f,6.4f},i%4==1?CORONA:COPPER,1,a,b,Z);
        }
    }
    V top=V{0,366,0};
    box(top,V{343,33,104},IRON);
    box(top+Z*52,V{336,8,7},BRASS);
    box(Y*282,V{61,148,77},INK);
    for(float k:{-1.f,1.f}){
        V mount={k*92,174,1};
        disc(mount,Z,26,76,STEEL,38);
        disc(mount+Z*41,Z,18,9,BRASS,28);
        disc(mount+Z*47,Z,11,14,IRON,8);
        for(int i=0;i<3;i++){
            V a=mount+Z*(i-1)*23.f;
            V b=top+X*(k*(129.f+i*9.f))+Z*(i-1)*23.f;
            rod(a,b,7,STEEL,12);
            rod(mixLinear(a,b,.362f),mixLinear(a,b,.91f),12.4f,COPPER,14);
            rod(mixLinear(a,b,.82f),b,15,IRON,14);
        }
        for(int j=0;j<3;j++){
            V a=V{k*(184.f+j*7.f),63,-25},b=V{k*(315.f+j*13.f),365,98};
            cord(a,a+V{k*40,71,0},b-Y*94-X*k*86,b,2.7f,INK,18,7);
        }
        box(top+X*121*k+Y*34,V{63,78,138},CHIP);
        for(int j=0;j<4;j++)box(top+X*121*k+Y*(5+j*16)+Z*71,V{52,6,9},j==1?WARM:STEEL);
        for(int i=0;i<2;i++)rod(V{k*19,177,48-i*12.f},top+V{k*19,0,48-i*12.f},6.82f,i==0?BRASS:STEEL,12);
    }
    for(int i=0;i<7;i++)box(Y*(217+i*21),V{76,9,88},i%2?STEEL:BRASS);
}
}
