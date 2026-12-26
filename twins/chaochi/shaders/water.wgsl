// Only the shading moves. The geometric surface stays exactly on the
// measurement at the pier. No interpolation between gauges or in time.
@fragment fn skyFS(v:Quad) -> @location(0) vec4f {
    let dir=normalize(ray(v.uv));
    return vec4f(sky(vec3f(dir.x,-dir.y,dir.z)),1.);
}
@group(0) @binding(15) var opaque: texture_2d<f32>;
@group(0) @binding(16) var zBuffer: texture_depth_2d;

fn rangeAt(p:vec2i,dimensions:vec2i) -> f32 {
    let d=textureLoad(zBuffer,clamp(p,vec2i(0),dimensions-1),0);
    return u.up.w/max(.00000001,d);
}
// Depth-aware contact shading, using the same reversed-Z buffer as the scene.
// Fade distant taps and hard silhouettes instead of outlining the horizon.
fn contact(p:vec2i,d:f32,dims:vec2i) -> f32 {
    let radius=clamp(f32(dims.y)*.129/(d*u.eye.w),2.,18.);
    let stepSize=max(.126,d*.037);
    var dark=0.;
    for(var i=0;i<9;i++) {
        let angle=f32(i)*2.39996;
        let shift=vec2i(vec2f(cos(angle),sin(angle))*(radius*(.18+f32(i)*.116)));
        let gap=(d-rangeAt(p+shift,dims))/stepSize;
        dark+=smoothstep(.072,.53,gap)*(1.-smoothstep(.59,3.1,gap));
    }
    return 1.-min(.38,dark*.066);
}
fn ripples(p:vec2f,clock:f32) -> vec2f {
    let a=noise(p*vec2f(.63,1.72)+clock*vec2f(.117,-.447));
    let b=noise(swirl(p)*vec2f(1.61,4.74)+a.xy*.39+clock*vec2f(-.553,.221));
    let c=noise(p*vec2f(5.91,12.59)+clock*vec2f(.196,.833));
    return ((a.xz-.5)*.80+(b.yw-.5)*.74+(c.yz-.5)*.4)*vec2f(.71,1.04);
}
// Thin sunlit cloud banks above the distant slopes. They follow the same
// world axes during an orbit and never encode weather observations.
fn highMist(c:vec3f,r:vec3f,hit:f32) -> vec3f {
    if(u.eye.y<3800.||r.y>-.043){return c;}
    let t=(u.eye.y-2440.)/-r.y;
    if(t>hit){return c;}
    let p=globalXZ(u.eye.xz+t*r.xz);
    let uv=swirl(p*vec2f(.00031,.00057))+vec2f(.004,-.002)*u.aim.w;
    let vapor=octaves(uv*.63)+.285*(octaves(uv*3.9)-.45);
    let mist=smoothstep(.642,.881,vapor)*smoothstep(0.,1540.,hit-t);
    let color=vec3f(.79,.855,.913)+.24*octaves(uv*1.43+vec2f(.019,.068));
    let k=smoothstep(3800.,7700.,u.eye.y)*(1.-smoothstep(23900.,51700.,length(p)));
    return mix(c,color,mist*.765*k);
}
@fragment fn seaFS(v:Quad) -> @location(0) vec4f {
    let eye=u.eye.xyz;
    let r=ray(v.uv);
    let dir=normalize(r);
    let dims=vec2i(textureDimensions(zBuffer));
    let pixel=vec2i(v.position.xy);
    let distance=rangeAt(pixel,dims);
    let ocean=r.y<-.00002 && eye.y>u.sun.w;
    let t=(eye.y-u.sun.w)/max(.00002,-r.y);
    if(distance<260000. && (!ocean||distance<t)){
        let diffuse=textureLoad(opaque,pixel,0).rgb;
        let ao=contact(pixel,distance,dims);
        let lit=diffuse*mix(ao,1.,smoothstep(59000.,99500.,distance));
        return vec4f(highMist(lit,r,distance),1.);
    }
    if(!ocean){return vec4f(sky(dir),1.);}
    let p=eye+r*t;
    let dist=length(r)*t;
    let far=u.state.z;
    let time=u.aim.w;
    let water=globalXZ(p.xz);
    let mid=smoothstep(18.,116.,dist);
    let wide=smoothstep(433.,2530.,dist);
    let wave=mix(mix(ripples(p.xz,time),ripples(p.xz*.132,time*.53),mid),
        ripples(water*.0041,time*.15),wide);
    let wave2=mix(ripples(p.xz*.367,time*.32),ripples(water*.00201,time*.21),wide);
    let detail=mix(.142,.227,far);
    let normal=normalize(vec3f(wave.x*detail,1.,wave.y*detail)+vec3f(wave2.x,0,wave2.y)*.044);
    let fresnel=pow(1.-sat(dot(normal,-dir)),3.6);
    let sun=u.sun.xyz;
    let refl=reflect(dir,normal);
    let spec=pow(sat(dot(refl,sun)),210.);
    let broad=octaves(water*.000217+time*.002);
    let under=mix(vec3f(.047,.242,.296),vec3f(.204,.53,.56),broad);
    var caustic=vec3f(.928,.981,1.034)*(.934-.42*refl.y);
    var blur=0.;
    if(u.object.w>.5) {
        let shear=vec2f(dot(normal.xz,u.right.xz),dot(normal.xz,u.aim.xz));
        let envelope=smoothstep(.0,.24,-dir.y)*(1.-far);
        let bend=mix(.25,.036,far);
        let offset=shear*vec2f(.24,1.28)*bend*(.61+.89*envelope);
        let uv=v.uv+offset;
        let s=vec2f(.0008,.0025)*(1.-far);
        let reflected=textureSampleLevel(mirrorImage,linearEdge,uv,0.).rgb*.56+
              .22*(textureSampleLevel(mirrorImage,linearEdge,uv+s,0.).rgb+
                   textureSampleLevel(mirrorImage,linearEdge,uv-s,0.).rgb);
        caustic=reflected;
        blur=.11*(1.-far);
    }
    let illumination=occlusion(p,vec3f(0,1,0));
    let path=sat(dot(refl,sun)*.7+.3);
    let sparkle=spec*(2.2-far*1.01)+.175*pow(path,21.)+.059*pow(path,4.);
    let strands=wave.y*.106+wave2.x*.063;
    var color=under*(.639+.34*illumination)+vec3f(.79,.878,.95)*(strands+.06*far);
    let amount=mix(.198+.499*fresnel+blur,.143+.248*fresnel,far);
    color=mix(color,caustic,amount);
    color+=vec3f(1.07,.876,.627)*sparkle*illumination;
    let reef=max(0.,(distance-t)*-r.y);
    let shore=(1.-smoothstep(.04,13.4,reef))*far;
    let nearDry=vec3f(.269,.691,.672)+.21*wave.x;
    color=mix(color,nearDry,shore*.59);
    let wash=(1.-smoothstep(1.5,5.5,reef))*(.26+.64*wave.x+.39*wave2.y);
    color+=vec3f(.774,.892,.932)*sat(wash)*far;
    color=haze(color,dir,dist);
    let height=dir.y+skyLift();
    if(height>-.046){color=mix(sky(dir),color,smoothstep(0.,.046,-height));}
    return vec4f(highMist(color,r,t),1.);
}
