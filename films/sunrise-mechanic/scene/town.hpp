#pragma once
// Canal district. A few ceremonial towers among low blocks, roof gardens and rows of plane trees.
namespace town {
float ridge(float x,float z,int k){
    float a=.56f,zs=0;
    for(int i=0;i<8;i++){
        float n=1-fabsf(noise2(x,z+k*3.148f)*2-1);
        zs+=a*n*n;
        float u=x;
        x=1.87f*u+z*.872f+1.227f;z=-u*.872f+z*1.87f+7.619f;
        a*=.503f;
    }
    return zs;
}
float elevation(float az,float d,int k){
    float h=.039f+.0465f*(k-1);
    float crests=1+.45f*bell((az+.28f)*13)+.39f*bell((az-.42f)*13)-.31f*bell((az-.116f)*8);
    float peak=ridge(az*6.95f+7.4f,1.92f*d+5.891f,k);
    return h+(.036f+peak*(.097f+.012f*k))*crests*powf(sat(sinf(d*Pi)),1.8f);
}
void mountains(bool small=false){
    for(int k=0;k<3;k++){
        float r[]={975,1580,2830};
        patch(small?390:840,small?38:72,[&](float u,float v){
            float a=(u-.5f)*1.72f;
            float dist=r[k]*(.78f+.47f*v);
            float y=dist*(elevation(a,v,k)-.074f);
            return V{dist*sinf(a),y,-dist*cosf(a)};
        },k==0?MOUNTAIN:k==1?SNOW:FAR);
    }
}
void crown(V p,float r,int kind){
    if(kind==0){
        for(int j=0;j<4;j++){
            box(p+Y*(r*j*.52f),V{r*(2-.36f*j),r*.6f,r*(1.66f-.27f*j)},j%2?WINDOWS:STONE);
        }
        rod(p+Y*1.82f*r,p+Y*3.1f*r,r*.35f,BRASS,12,1,.04f*r);
    }else{
        disc(p,Y,r*1.08f,r*.27f,BRASS,26);
        disc(p+Y*.19f*r,Y,r*.76f,r*.27f,GLASS,24);
        orb(p+Y*.31f*r,V{r*.81f,r*(kind==1?.81f:.28f),r*.81f},kind==1?MINT:COPPER,22);
        for(int i=0;i<12;i++){
            V e=az(i*T/12);
            rod(p+e*(.8f*r)+Y*(r*.34f),p+e*(.5f*r)+Y*(r*.84f),.021f*r,BRASS,6);
        }
        rod(p+Y*.52f*r,p+Y*2.45f*r,r*.129f,BRASS,10,1,.021f*r);
    }
    float h=r*(kind==0?2.94f:2.34f);
    rod(p+Y*h,p+Y*(h+r*.8f),.052f*r,INK,6,1,.015f*r);
    ball(p+Y*(h+r*.8f),r*.037f,RED,6);
}
// Tapered needle with a habitable observation carousel.
void spire(V p,float h,float r,bool large=true){
    Scope place(move(p));
    float base=h*.72f;
    rod(O,Y*base,r*.67f,WINDOWS,20,1,r*.361f);
    for(int i=0;i<8;i++){
        V v=az(T*i/8),a=v*r*.72f,b=v*r*.40f+Y*base;
        rod(a,b,r*.119f,IVORY,6,1,r*.082f);
        if(large)rod(a+v*r*.1f,b+v*r*.067f,r*.022f,BRASS,6);
    }
    for(int i=0;i<3;i++){
        float size=(1.04f-.207f*i)*r;
        V c=Y*(base+r*.5f*i);
        rod(c-Y*.48f*r,c,size*.43f,MINT,32,1,size*1.14f);
        disc(c,Y,size*1.18f,.08*r,IVORY,32);
        disc(c+Y*.048f*r,Y,size*1.152f,.027*r,WARM,32,.3f);
        disc(c+Y*.175f*r,Y,size,.26*r,GLASS,32);
        if(large)for(int k=0;k<23;k++){
            V v=az(T*k/23);
            rod(c+v*size,c+v*size+Y*.31f*r,r*.014f,BRASS,5);
        }
        disc(c+Y*.31f*r,Y,size*1.1f,.072*r,IVORY,32);
    }
    V a=Y*(base+1.3f*r),b=Y*h;
    rod(a,b,.415f*r,IVORY,20,.93f,.129f*r);
    disc(b,Y,r*.39f,r*.26f,GLASS,20);
    disc(b+Y*.15f*r,Y,r*.454f,r*.058f,BRASS,24);
    rod(b,b+Y*h*.18f,r*.175f,BRASS,12,1,r*.018f);
    for(int k=0;k<4;k++)disc(b+Y*(k*.021f+.04f)*h,Y,(.25f-k*.036f)*r,.024f*r,IVORY,20);
    ball(b+Y*h*.18f,.044f*r,RED,7);
}
void roofs(V p,float w,float d,bool near){
    int count=near?8:3;
    for(int i=0;i<count;i++){
        V pos=p+V{rnd(-.34,.34)*w,0,rnd(-.33,.33)*d};
        float u=rnd(.073f,.25f),h=rnd(.5f,3.42f);
        if(i==0&&rnd()<.51f){
            float r=u*w*.53f;
            disc(pos+Y*h*.6f,Y,r,h*1.2f,MINT,10);
            disc(pos+Y*h*1.16f,Y,r*1.12f,.23f,BRASS,12);
            rod(pos+Y*h*1.2f,pos+Y*(h*1.2f+.57f),r,IVORY,12,1,.1f);
        }else{
            box(pos+Y*h*.5f,V{w*u,h,d*u},rnd()>.32f?WALL:ROOF,.81);
            if(near)box(pos+Y*h,V{w*u+.2f,.18f,d*u+.2f},STONE);
        }
        if(i==2||i==6){
            float tall=h+rnd(1,6);
            rod(pos,pos+Y*tall,.127f,IRON,5,.7,.035f);
            if(near)for(int j=0;j<3;j++){
                V x=pos+Y*(tall-.331f*j);
                rod(x-X*.66f,x+X*.66f,.032f,STEEL,4);
            }
        }
    }
}
void block(V p,float w,float h,float d,bool near,bool detail=false){
    Scope world(move(p));
    float f=rnd(.68,1.25);int stone=rnd()>.19?STONE:MINT;
    V top=Y*h;
    int kind=int(rnd()*6);
    if(kind==1){
        float r=std::min(w,d)*.49f;
        rod(O,top,r,WINDOWS,18,f);
        for(int k=0;k<10;k++){
            V v=az(T*k/10)*r;
            rod(v,v+top,r*.067f,stone,6);
        }
        int n=std::max(2,int(h/9));for(int k=1;k<=n;k++)disc(top*(float(k)/n),Y,r*1.115f,.64f,stone,20,f);
        if(detail||h>52)crown(top,r*.79f,2);
        else disc(top+Y*1.21f,Y,r*.73f,2.42f,MINT,18);
        return;
    }
    box(top*.5f,V{w,h,d},WINDOWS,f);
    float r=std::min(w,d);
    for(float k:{-1.f,1.f}){
        if(near||h>35){
            box(top*.5f+X*(w*k*.47f),V{w*.074f,h+1,d+.51f},stone,f);
            for(float si:{-1.f,1.f})box(top*.5f+Z*(d*k*.47f)+X*(w*si*.455f),V{w*.106f,h+1,d*.076f},stone,f);
            if(h>38||near){
                int n=kind==2?7:3;
                for(int i=1;i<=n;i++){
                    V pos=top*.51f+Z*(d*k*.5f)+X*(w*(float(i)/(n+1)-.5f));
                    box(pos,V{.293f,h*.988f,.35f},stone,.8f*f);
                    if(near)box(pos+Y*h*.34f,V{.16f,h*.32f,.43f},BRASS,f);
                }
            }
        }
        if(kind==4||kind==0)box(top*.5f+X*(w*.195f*k),V{w*.063f,h,d+.63f},stone,f*.91f);
    }
    if(near){
        for(float y=2.5f;y<h-1;y+=3.2f){
            box(Y*y,V{w+.25f,.116f,d+.37f},INK);
            box(Y*(y+.144f),V{w+.57f,.138f,d+.633f},STONE);
            if(kind==2||kind==5){
                box(Y*(y+.62f),V{w+.93f,.074f,d+.89f},BRASS);
                for(int k=0;k<7;k++)box(Y*(y+.39f)+X*w*(k/7.f-.43f),V{.071f,.46f,d+.75f},BRASS);
            }
        }
    }
    if(near||h>58){
        for(float k=6;k<h;k+=kind==4?3.41f:8.2f){
            box(Y*k,V{w+.72f,.42f,d+.72f},stone,f);
            if(near) box(Y*(k+.47f),V{w+.65f,.084f,d+.68f},BRASS,f);
        }
    }
    box(top,V{w+.99f,.758f,d+.99f},WALL,f);
    box(top+Y*.398f,V{w-.4f,.134f,d-.4f},ROOF,f);
    if(kind==3&&near){
        for(int i=0;i<4;i++)box(top+Y*float(i)*.54f,V{w*(1-i*.133f),.62f,d*(1-i*.133f)},i%2?MINT:STONE);
        orb(top+Y*1.72f,V{.36f*r,.268f*r,.36f*r},COPPER,20);
    }else if(detail||(kind==2&&h>50)){
        crown(top,r*.412f,rnd()<.49?1:0);
    }else if(near||h>45)roofs(top+Y*.44f,w,d,near);
    if(near&&kind!=3){
        for(int j=0;j<2;j++){
            V e=top+V{w*(-.33f+.3f*j),.72f,-.19f*d};
            float l=1.46f+.69f*j;
            rod(e,e+Y*l,.57f,STEEL,12);
            disc(e+Y*l,Y,.685f,.174f,BRASS);
            disc(e+Y*(l-.61f),Y,.657f,.083f,INK);
        }
        for(float k:{-1.f,1.f}){
            box(top+Y*.71f+X*w*.481f*k,V{.31f,.74f,d},stone);
            box(top+Y*.71f+Z*d*.48f*k,V{w,.74f,.3f},stone);
        }
    }
}
void tree(V x,float h,bool near){
    V p=x+Y*h*.765f;
    if(near){
        rod(x,p,h*.041f,BARK,7,1,h*.016f);
        for(int j=0;j<6;j++){
            float radius=rnd(.18f,.31f);
            V v=az(j*2.39f)*h*radius+Y*h*rnd(-.13,.13);
            rod(x+Y*h*.365f,p+v,h*.019f,BARK,5,1,.04f);
        }
    }
    float tone=rnd(.44,1.64);
    int n=near?16:5;
    for(int j=0;j<n;j++){
        V a=norm(randV());
        float r=rnd(.102,.205)*h*(near?1:1.35f);
        V c=p+a*h*(near?.22f:.16f);float f=rnd(.67f,1.14f)*tone;
        uint32_t oldSeed=seed;
        if(near)for(int k=0;k<26;k++){
            V v=norm(randV()),q=c+v*(r*1.01f);
            V b=norm(cross(v,Y)),y=norm(cross(b,v));
            V l=norm(v+randV()*.65f);float w=r*rnd(.124f,.251f);
            auto it=point(q-b*w,l,TREE,f);point(q+y*w+v*w*.35f,l,TREE,f);
            point(q+b*w*1.17f,l,TREE,f);point(q-y*w+v*w*.48f,l,TREE,f);
            quad(it,it+1,it+2,it+3);
        }
        seed=oldSeed;
        // Slightly irregular clumps, cut into leaflets in the pixel shader.
        int sz=near?7:5;
        patch(sz,near?5:3,[&](float u,float v){
            float k=(v-.5f)*(Pi-.001f);
            V b=az(u*T)*cosf(k)+Y*sinf(k);return c+b*r*(.95f+.14f*sinf(dot(b,V{6.8f,3.344f,-8.6f})+c.z));},TREE,f,1,true);
    }
}
void train(){
    Scope car({},TRAM);
    for(int i=0;i<4;i++){
        V a=-X*(15.66f*i);
        rounded(a,V{15.51f,3.76f,3.78f},1.28f,IVORY,3);
        rounded(a+Y*.313f,V{15.56f,1.6f,3.889f},.71f,GLASS,2);
        rounded(a-Y*.81f,V{15.52f,.62f,3.86f},.29f,OLDRED);
        rounded(a-Y*1.67f,V{13,.95f,3.27f},.41f,INK);
        rounded(a+Y*1.904f,V{9.21f,.32f,2.58f},.097f,ROOF);
        for(int j=-8;j<=8;j++)box(a+X*(j*.44f)+Y*2.078f,V{.167f,.127f,2.32f},STEEL);
        for(float si:{-1.f,1.f}){
            box(a+X*si*4.81f+Z*1.96f,V{1.1f,2.78f,.058f},MINT);
            box(a+X*si*4.81f+Z*1.998f+Y*.45f,V{.76f,1.02f,.04f},INK);
            box(a+X*si*4.81f+Z*2.019f,V{.07f,2.78f,.049f},BRASS);
            for(int y=0;y<3;y++)box(a+Y*(1.07f+.104f*y)+Z*1.92f,V{13.72f,.047f,.036f},BRASS);
        }
        for(int j=-6;j<=6;j++){
            box(a+X*float(j)+Y*.28f,V{.087f,1.44f,3.93f},BRASS);
            if(j%4!=1&&j!=-5&&j!=4)box(a+X*(j+.44f)+Y*.28f+Z*1.953f,V{.8f,.78f,.09f},WARM,.27f);
        }
        if(!i){
            for(float k:{-1.f,1.f})ball(a+X*7.5f-Y*.64f+Z*k*1.34f,.29f,HEADLAMP,10);
        }
    }
}
void bridge(float z,float height,bool tram){
    V p=V{0,height,z};
    box(p,V{131,1.37f,tram?4.85f:7.7f},INK);
    box(p+Y*.34f,V{131,.56f,tram?5.27f:7.94f},STONE);
    for(float sign:{-1.f,1.f}){
        float w=18.1f;
        for(int i=0;i<28;i++){
            float a=1.38f*i/28,b=1.38f*(i+1)/28;
            V u=p+X*(sign*w*sinf(a))+Y*(height*(cosf(a)*.83f-.945f));
            V v=p+X*(sign*w*sinf(b))+Y*(height*(cosf(b)*.83f-.945f));
            beam(u,v,3.12f,STONE,Z,1.11f);beam(u+Z*1.605f,v+Z*1.605f,.2f,BRASS,Z,.238f);
            if(i%2==0&&i>1)box((u+V{u.x,height,z})*.5f,V{.32f,height-u.y,3.f},IRON);
        }
    }
    for(int j=-2;j<=2;j++){
        if(!j)continue;
        V a=p+X*(j*20.f);
        box(a-Y*height*.6f,V{1.84f,1.16f*height,3.62f},STONE);
        for(float k:{-1.f,1.f}){
            beam(a-X*k*6.1f,a-Y*height*.48f,1.03f,STONE,Z,2.96f);
            if(tram)box(p+Z*1.05f*k+Y*.94f,V{134,.37f,.42f},STEEL);
        }
    }
    if(tram){
        for(int j=-40;j<=40;j++)box(p+Z*2.57f+X*float(j)*1.48f,V{.055f,1.7f,.055f},IRON);
        box(p+Z*2.57f+Y*.82f,V{124,.115f,.08f},BRASS);
    }
}
void gulls(){
    seed=92;
    for(int i=0;i<23;i++){
        Scope k({},WINGS+i);
        float r=rnd(.91f,1.39f);
        egg(-X*.61f*r,X*.46f*r,.12f*r,.147f*r,BIRD,9);
        ball(X*.38f*r,.13f*r,BIRD,8);
        rod(X*.39f*r,X*.64f*r,.065f*r,BIRD,6,1,.008f);
        face(-X*.66f+Z*.194f,-X*.66f-Z*.194f,O-Z*.05f,O+Z*.05f,Y,BIRD);
        for(float side:{-1.f,1.f}){
            channel=side;
            patch(15,4,[&](float u,float v){
                float a=1-u;
                return r*V{.196f*sinf(u*Pi)-.39f*u*u+(v-.47f)*(.033f+.4f*powf(a,.61f)),.23f*sinf(Pi*u)+.071f*sinf(Pi*v),side*(.07f+u*1.32f)};
            },BIRD,.97f,int(-side));
        }
    }
}
void flock(float t,Poses &p){
    seed=230;
    for(int i=0;i<23;i++){
        float z=rnd(-119,-99),trail=(i%2?-1:1)*(i/2);
        V x={-83.f+21.7f*t-std::abs(trail)*3.73f+rnd(-4,5),55.2f+.13f*t+sin(t*.7f+i*1.87f)*1.41f+rnd(-4.75,4.75),z+.95f*trail};
        x.y-=.031f*(z+121);
        float lean=-.48f+.2f*sinf(.45f*t+i);
        p[WINGS+i]=move(x)*turn(X,lean)*turn(Y,.19f+.1f*sinf(t+i));
    }
}
// The original canal ends just behind the opening camera. Continue its banks
// and fill the side streets outside the original frustum, using a separate seed.
void rearDistrict(){
    seed=937;
    for(float side:{-1.f,1.f}){
        V bank={side*26.f,.1f,530};
        box(bank,V{21.5f,2.1f,760},WALL);
        box(bank+Y*1.055f,V{11.8f,.12f,760},ASPHALT);
        box(bank-X*side*10.36f+Y*1.26f,V{.6f,.61f,760},STONE);
        for(int j=1;j<54;j++){
            V p={side*18.44f,1.12f,51.f+10.4f*j};
            if(fabsf(p.z-175)>8 && fabsf(p.z-367)>8)tree(p,rnd(6.4f,10.91f),false);
        }
        for(int i=0;i<18;i++)for(int j=-15;j<=24;j++){
            float x=49+i*31.f,z=31+32.f*j;
            if(j<=0 && x<(105-z)*.98f+8)continue;
            float range=hypotf(x,z-45);
            V p={side*(x+rnd(-2,2)),0,z+rnd(-2,2)};
            float h=rnd(11,26)+ease(70,470,range)*rnd(2,67);
            float w=rnd(17,24),d=rnd(18,26);
            if(range<142)block(p,w,h,d,range<100);
            else{
                box(p+Y*(h*.5f),V{w,h,d},WINDOWS,rnd(.6f,1.2f));
                box(p+Y*h,V{w+1,1,d+1},STONE);
                box(p+Y*(h+2),V{w*.53f,4,d*.64f},ROOF);
            }
        }
    }
    bridge(175,7.8f,false);
    bridge(367,6.2f,false);
}

void build(bool panoramic){
    mountains();
    seed=720;
    float extra=panoramic?450.f:0.f;
    box(V{0,-1,-535+extra},V{2200,1,1390+2*extra},GRASS);
    box(V{0,-.41f,-551+extra},V{31.8f,.59f,1410+2*extra},RIVER);
    for(float i:{-1.f,1.f}){
        V a={i*26.f,.1f,-400};
        box(a,V{21.5f,2.1f,1100},WALL);
        box(a+Y*1.055f,V{11.8f,.12f,1100},ASPHALT);
        box(a-X*i*10.36f+Y*1.26f,V{.6f,.61f,1100},STONE);
        for(int j=0;j<59;j++){
            V u={i*18.44f,1.12f,51.f-10.4f*j};
            if(j%5!=2&&fabsf(u.z+67)>6&&fabsf(u.z+196)>7)tree(u,rnd(6.4f,10.91f),j<24);
            if(j<28){
                V b=u+X*i*14.92f;tree(b,rnd(5.5f,9.5f),true);
                V e=u+X*(i*2.42f)+Z*4.1f;
                rod(e,e+Y*6.23f,.104f,IRON,6);
                rod(e+Y*6.22f,e+Y*6.8f+X*i*1.18f,.092f,BRASS,6);
                orb(e+Y*6.7f+X*i*1.18f,V{.41f,.19f,.27f},WARM,8);
            }
        }
        for(int j=0;j<62;j++){
            V b=a+V{0,1.15f,455-11.f*j};
            box(b,V{.21f,.12f,4.5f},IVORY);
        }
    }
    bridge(-67,12.8,true);bridge(-196,5.5,false);bridge(-335,7.8,false);
    seed=349;
    for(int side:{-1,1})for(int i=0;i<18;i++)for(int j=0;j<34;j++){
        float x=(49+i*31.f+rnd(-3.f,3.f))*side;
        float z=31-32.f*j+rnd(-3.4f,3.4f);
        if(fabsf(x)>(105-z)*.98f||fabsf(z+67)<10||fabsf(z+196)<10)continue;
        float h=rnd(11,35);
        h+=rnd()*(z<-205?64.f:8.f);
        if(z<-225&&rnd()<.14f)h*=1.57f;
        if(side==1&&-x/z<.22f)h*=.48f;
        if(side==1&&z>-205)h*=.83f;
        if(z>-130)h*=.79f;
        if(z<-930)h*=.78f;
        float w=rnd(16,25),d=rnd(18.5f,28);
        if(i==0)h=std::min(h,31.f+std::abs(z)*.039f)*(.76f+.15f*sinf(z));
        if(i==1)h=std::min(h,47.f+std::abs(z)*.055f);
        if(fabsf(x/z)<.23f&&z<-220)h*=.64f;
        if(z<-180&&fabsf(x/z)>.17f&&fabsf(x/z)<.39f)h=std::min(h,34+fabsf(z)*.071f);
        if(z<0&&fabsf(x+86)<15&&fabsf(z+228)<24)continue;
        if(z<0&&fabsf(x-91)<17&&fabsf(z+281)<24)continue;
        block(V{x,0,z},w,h,d,z>-278&&i<7,h>98&&rnd()>.54f);
    }
    spire(V{-86,0,-228},82,13);
    spire(V{91,0,-281},71,11);
    spire(V{-139,0,-680},102,17);
    spire(V{226,0,-479},137,16);
    spire(V{-221,0,-452},118,11);
    // Small electric taxis below the elevated line, with lights independent of daylight.
    seed=237;
    for(int j=0;j<22;j++){
        int side=j%2?1:-1;
        Scope scope(move(V{(25.7f+rnd(-1.98,2.f))*side,2.02f,-j*21.f+rnd(-4,4)}),COG+j);
        rounded(O,V{1.91f,1.13f,4.41f},.4f,j%3?IVORY:OLDRED);
        rounded(Y*.56f,V{1.73f,.8f,2.49f},.285f,INK);
        for(int k:{-1,1})box(V{k*.62f,0,2.2f},V{.39f,.24f,.14f},side==1?HEADLAMP:RED);
    }
    // A foreground rooftop provides parallax and catches the first glint.
    V u={-32,0,30};block(u,21,18,22,true);
    u+=V{5,19,5};disc(u,Y,4.87f,1.71f,WINDOWS,38);
    disc(u+Y,Y,5.17f,.28f,IVORY,38);disc(u+Y*1.2f,Y,4.94f,.15f,BRASS,38);
    orb(u+Y*1.14f,V{4.7f,3.58f,4.7f},MINT,40);
    for(int i=0;i<22;i++){
        V a=az(T*i/22);
        cord(u+a*4.71f+Y*1.22f,u+a*4.7f+Y*3.12f,u+a*2.79f+Y*4.81f,u+Y*4.78f,.065f,BRASS,17,6);
    }
    disc(u+Y*4.78f,Y,.94f,.4f,BRASS);
    rod(u+Y*4.91f,u+Y*8.62f,.241f,IRON,10,1,.032f);
    ball(u+Y*7.68f,.337f,BRASS,16);
    train();gulls();
    if(panoramic)rearDistrict();
}
void pose(Shot &s,Poses &p){
    float t=s.time.x;
    for(int j=0;j<22;j++)p[COG+j]=move(Z*((j%2?1:-1)*t*(7.7f+sinf(j)*2.63f)));
    p[TRAM]=move(V{-57+21.4f*t,16.03f,-67});flock(t,p);
}
}
