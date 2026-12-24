#pragma once
// The arm runs out from the central gantry into the air above the canal.
namespace vault {
void support(){
    V neck=V{4.28f,-5.74f,.18f};
    for(float k:{1.f,-1.f}){
        V a=neck+Z*k*1.22f;
        beam(a,a+X*46,.31f,IRON,Z,.55f);
        beam(a+Y*5.24f+X*7,a+X*46+Y*5.24f,.35f,STEEL,Z,.51f);
        for(int i=0;i<14;i++){
            V b=a+X*(i*3.1f),c=b+Y*5.24f;
            beam(b,c,.23f,STEEL,Z);
            beam(c,b+X*3.1f,.21f,IRON,Z);
            beam(c+X*3.1f,b,.12f,COPPER,Z);
            if(i%2==0)box(b,V{.88f,.366f,.48f},WARM);
        }
    }
    for(int i=0;i<4;i++){
        V start=neck+Y*(1+i*.94f)-Z*.83f;
        rod(start,start+X*49,.36f,i%2?COPPER:STEEL,16);
        for(int j=0;j<8;j++)disc(start+X*(j*6.04f),X,.47f,.281f,BRASS,16);
    }
    box(V{34,-.19f,0},V{41,.35f,3.1f},MESH);
    for(float k:{-1.f,1.f}){
        scaffold::rail(V{14.98f,0,k*1.499f},V{50.02f,0,k*1.499f},22);
        V base=V{53,-166,k*6.27f};
        for(float d:{1.f,-1.f}){
            V root=base+X*d*5.57f;
            beam(root,root+Y*195,1.56f,IRON,Y);
            for(int j=0;j<15;j++){
                V c=root+Y*(j*12.f);
                beam(c,c-X*d*11.14f+Y*12,.682f,STEEL,Z);
                box(c,V{2.6f,3.27f,2.62f},COPPER);
            }
        }
        for(int i=0;i<7;i++){
            V a=V{4.47f+i*.91f,-.352f,k*1.19f};
            V b=V{48,26,k*6.24f};
            cord(a,mixLinear(a,b,.3f)-Y*.55f,mixLinear(a,b,.7f)-Y*.55f,b,i%2?.055f:.125f,IRON,22,6);
        }
    }
    V main=V{53,0,0};
    rod(main-Y*347,main+Y*22,4.945f,IRON,36);
    for(int i=0;i<7;i++){
        V c=main-Y*(54.f*i);
        disc(c,Y,9.114f,4,STEEL,32);
        disc(c+Y*2,Y,9.42f,.49f,WARM,36);
        disc(c-Y*2,Y,9.81f,.81f,BRASS,36);
    }
    for(int i=0;i<4;i++){
        V a=main+Y*(i*7.2f+4);
        box(a,V{14,2.42f,15},IRON);
        box(a+Z*7.6f,V{12,.75f,.38f},i%2?STRIPE:WARM);
        rod(a+Z*3.44f,a+X*1595+Z*3.44f,.74f,i%2?BRASS:STEEL,10);
    }
    for(int i=0;i<10;i++){
        V c=main+Y*(33+i*3.17f);
        disc(c,Y,5-i*.441f,1.74f,STEEL,24);
        rod(c,c+Y*4,2.3f-i*.228f,BRASS,12);
    }
    disc(main+Y*64.31f,Y,1.06f,1.34f,RED,12);
    for(int j=0;j<2;j++){
        V a=V{60,-1.6f,1.42f-2.8f*j};
        beam(a,a+X*1601,2.22f,IRON,Z,5.77f);
        beam(a-Y*16,a-Y*16+X*1597,2.16f,IRON,Z,4.35f);
        for(int i=0;i<87;i++){
            V c=a+X*(i*18.f);
            beam(c,c-Y*16+X*18,1.24f,STEEL,Z);
            if(j==0)box(c+Z*1.19f,V{4.28f,.72f,.57f},WARM,.62f);
        }
    }
}
// A near iris gives the last dolly shot its framing. It remains behind the camera until late in the pull.
void hatch(){
    V center=V{71,295,1030};
    V x=X*751,y=Y*489;
    auto sample=[&](float a,float f){return center+(x*cosf(a)+y*sinf(a))*f;};
    for(int i=0;i<116;i++){
        float a=i*T/116,b=(i+1)*T/116;
        V A=sample(a,1),B=sample(b,1),C=sample(b,1.39),D=sample(a,1.39);
        face(A,B,C,D,Z,HULLGRAY,.784f);
        V u=norm(B-A),v=norm(cross(Z,u));
        beam(A,B,36,INK,Z,86);
        beam(A-Z*83,B-Z*83,22,STEEL,Z,32);
        for(int j=0;j<4;j++){
            V w=-v*(j*41+14)+Z*(j%2?18:37);
            beam(A+w,B+w,j%2?11:21,j==1?BRASS:IRON,Z,j%2?16:37);
        }
        beam(A-Z*82,B,16,BRASS,v);
        if(i%3)beam(A+v*21+Z*31,B+v*21+Z*31,4,WARM,Z,6);
        if(i%6==1){
            box(A-v*44+Z*51,V{38,131,26},STEEL,1,u,v,Z);
            for(int j=0;j<4;j++)box(A-v*(24+j*21)+Z*68,V{32,6,12},j==0?COOL:BRASS,1,u,v,Z);
        }
    }
}
}
