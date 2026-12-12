#pragma once
namespace embers {
void build(){
    for(int i=0;i<78;i++){
        Scope spark({},SPARKS+i);
        rod(O,Z*.016f,.00118f,SPARK,4,.76f+.71f*sinf(52.9f*i),.00022f);
    }
}
void pose(Shot &s,Poses &p,bool far=false){
    float t=s.time.x;
    seed=641;
    for(int i=0;i<78;i++){
        float scale=far?3.88f:1.f;
        float start=(far?19.64f+(i%3)*.367f:19.323f)+rnd(0,.086f);
        V base=far?V{.382f,1.642f,-.23f}:V{.287f,1.096f,-.029f};
        V v={rnd(-2.18,2.37),rnd(-.65f,2.03f),rnd(.09f,.89f)};
        float a=t-start,life=rnd(.058f,.37f);
        if(a<0||a>life){
            p[SPARKS+i]=Frame{O,O,O,O};continue;
        }
        auto position=[&](float age){return base+scale*(age*v-Y*4.905f*age*age);};
        auto F=between(position(a),position(a-.0071f*(1-a/life)),.016f);
        F.x*=scale;F.y*=scale;p[SPARKS+i]=F;
    }
}
}
