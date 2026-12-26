// The refractive drop samples the rendered 3D scene, not a cached background.
// Geometry is measured in CSS px even when rendering above/below native scale.
struct Optics {
    screen: vec4f,    // viewport, dpr, number of active controls
    touch: vec4f,     // pointer XY, pressure, velocity
    style: vec4f,     // transmittance, gaussian blur, refraction, radius
    lens: vec4f,
    deform: vec4f,    // stretch, reserved
    areas: array<vec4f, 16>,
    sheet: vec4f,
    rail: vec4f,
    tab: vec4f,
    slide: vec4f,    // pull, velocity
    notice: vec4f,
    toast: vec4f,
}
@group(0) @binding(10) var<uniform> o: Optics;
@group(0) @binding(11) var sceneColor: texture_2d<f32>;
@group(0) @binding(12) var glyphs: texture_2d<f32>;
@group(0) @binding(13) var softScene: texture_2d<f32>;
@group(0) @binding(14) var<uniform> blurStep: vec4f;
fn sampleView(uv:vec2f) -> vec3f {
    return textureSampleLevel(sceneColor,linearEdge,uv,0.).rgb;
}
@fragment fn gaussianFS(v:Quad) -> @location(0) vec4f {
    let d=blurStep.xy;
    let p=v.uv;
    let c=.227027*sampleView(p)+.316216*(sampleView(p+d*1.384615)+sampleView(p-d*1.384615))
         +.070270*(sampleView(p+d*3.230769)+sampleView(p-d*3.230769));
    return vec4f(c,1.);
}
fn lum(c:vec3f) -> f32 {return dot(c,vec3f(.2126,.7152,.0722));}
fn smoothColor(uv:vec2f) -> vec3f {
    let d=1./vec2f(textureDimensions(sceneColor));
    let c=sampleView(uv);
    let a=lum(sampleView(uv-d*.7));
    let b=lum(sampleView(uv+d*vec2f(.7,-.7)));
    let e=lum(sampleView(uv+d*vec2f(-.7,.7)));
    let f=lum(sampleView(uv+d*.7));
    let dark=min(min(a,b),min(e,f));
    let bright=max(max(a,b),max(e,f));
    if(bright-dark<max(.046,bright*.111)){return c;}
    let dir=vec2f((e+f)-(a+b),(a+e)-(b+f));
    let stepUV=d*clamp(dir/(min(abs(dir.x),abs(dir.y))+.097),vec2f(-4),vec2f(4));
    let fg=(sampleView(uv+stepUV/6.)+sampleView(uv-stepUV/6.))*.5;
    let bg=(sampleView(uv+stepUV/2.)+sampleView(uv-stepUV/2.))*.5;
    let amount=smoothstep(.03,.24,bright-dark);
    let graded=mix(fg,bg,select(.32,.0,lum(bg)<dark || lum(bg)>bright));
    return mix(c,graded,amount*.81);
}
fn shade(uv:vec2f) -> f32 {
    let sides=smoothstep(.12,.47,abs(uv.x-.5));
    return 1.-(.296+.123*sides)*(1.-smoothstep(-.016,.183,uv.y))-(.24+.099*sides)*smoothstep(.736,1.02,uv.y);
}
fn rounded(x:vec2f,halfSize:vec2f,r:f32) -> vec3f {
    let q=abs(x)-halfSize+r;
    let outer=max(q,vec2f(0));
    let d=length(outer)+min(max(q.x,q.y),0.)-r;
    var n=select(vec2f(0,1),vec2f(1,0),q.x>q.y);
    if(dot(outer,outer)>1e-5){n=normalize(outer);}
    return vec3f(n*sign(x),d);
}
struct Layer {
    color:vec3f,
    offset:vec2f,
    glow:f32,
}
fn glass(under:Layer,p:vec2f,rect:vec4f,kind:u32) -> Layer {
    let sheet=kind==4u;
    let tab=kind==6u;
    let drop=kind==2u||tab;
    let panel=kind==1u||kind==3u;
    let sp=select(o.touch.w,o.slide.y,tab);
    let pressure=select(o.touch.z,o.slide.x,tab);
    var q=p-rect.xy;
    if(rect.z<=0. || max(abs(q.x)-rect.z,abs(q.y)-rect.w)>24.){return under;}
    if(drop) {
        let t=clamp(q.x/rect.z,-1.,1.);
        q.y*=1.-.105*sp*t+select(o.deform.x,pressure,tab)*.035*cos(4.*t);
        q.y+=.94*sp*(1.-t*t);
    }
    let corner=min(rect.z,select(rect.w,min(select(27.,21.,kind==3u),rect.w),panel));
    let radius=select(mix(min(corner,9.),corner,o.style.w),mix(14.,29.,o.style.w),sheet);
    let nd=rounded(q,rect.zw,radius);
    let n=nd.xy;
    let z=-nd.z;
    let aa=max(1./o.screen.z,.5);
    let alpha=smoothstep(-aa*.69,aa*.69,z);
    var shadow=exp(-.5*square(max(0.,-z-3.*n.y)/7.5))*(.115+.055*n.y);
    if(drop){shadow*=.5+.6*pressure;}
    var result=under;
    result.color*=1.-shadow;
    if(alpha<=0.) {return result;}
    let t=sat(z/select(select(11.,18.,sheet),14.+9.*pressure,drop));
    let lip=1.-sqrt(max(0.,1.-square(t-1.)));
    let amount=select(20.,23.+pressure*24.,drop)*lip;
    var at=p-n*amount*o.style.z;
    if(sheet){at-=(q*.024+n*lip*11.)*o.style.z;}
    if(drop){at-=q*(.037+.08*pressure)*o.style.z;}
    let uv=at/o.screen.xy;
    let crisp=sampleView(uv)*shade(uv);
    var soft=textureSampleLevel(softScene,linearEdge,uv,0.).rgb*shade(uv);
    // A wider lobe behind the reading, a clear meniscus near the perimeter.
    if(sheet && o.style.y>0.) {
        let d=vec2f(o.style.y*1.14)/o.screen.xy;
        let e=vec2f(d.x,-d.y);
        let s=textureSampleLevel(softScene,linearEdge,uv+d,0.).rgb
             +textureSampleLevel(softScene,linearEdge,uv-d,0.).rgb
             +textureSampleLevel(softScene,linearEdge,uv+e,0.).rgb
             +textureSampleLevel(softScene,linearEdge,uv-e,0.).rgb;
        soft=mix(soft,s*.25*shade(uv),.68);
    }
    let fog=smoothstep(.0,2.1,o.style.y)*select(select(.877,.988,sheet),.74-.41*pressure,drop);
    var c=mix(crisp,soft,fog*(1.-lip*.73));
    let l=lum(c);
    c=mix(vec3f(l),c,1.06);
    let brightness=smoothstep(.29,.89,l);
    let conserve=1.-(.086+.34*brightness+select(0.,.14,panel));
    let clear=c;
    c=mix(vec3f(.095,.113,.12),c*conserve+vec3f(.035+.021*brightness),sat(o.style.x/.82));
    c=mix(c,clear,smoothstep(.82,1.,o.style.x));
    if(sheet){
        // Keep sky and sunlit water from washing out small white type.
        c*=min(1.,(.442+.062*smoothstep(.82,1.,o.style.x))/max(lum(c),.01));
    }
    if(kind==5u){c=mix(under.color,c,.24)*.84;}
    if(drop) {
        c=mix(under.color,c,select(.72,.34,tab)+.27*pressure);
        let lift=sat(pressure+.36*abs(sp));
        let warp=square(1.-smoothstep(0.,14.,z));
        let focus=-(p-rect.xy)*(.036+.119*lift)*smoothstep(-.15,9.,z)-n*warp*(1.+5.*lift)*alpha;
        result.offset=focus*o.style.z;
        result.glow=alpha;
        c=mix(c,vec3f(1.),.215-.154*pressure+.012*n.y*t);
    }
    let source=normalize(vec2f(-.57,-.84)+clamp((o.touch.xy-rect.xy)/max(o.screen.x,600.),vec2f(-.6),vec2f(.6))*.63);
    let h=dot(n,source);
    let gleam=pow(abs(h),5.);
    let top=sat(-n.y*.5+.5);
    let width=clamp(1.26/o.screen.z,.8,1.6);
    let rim=(.09+.57*gleam+.29*top)*exp(-square(max(0.,z-.17)/width));
    let edge=(.054+.12*gleam)*exp(-max(z,0.)*.38);
    let bounce=exp(-square(abs(z-1.88)/1.25))*(.025+.053*(1.-gleam));
    let caustic=exp(-square(abs(z-3.5)/2.44))*pow(max(0.,-h),8.)*.18;
    let hot=exp(-square(length(p-o.touch.xy)/select(62.,47.,drop)));
    let sparkle=hot*(.05+.12*pressure)*select(.5,1.,drop);
    let amountReflected=(.16+.84*o.style.z)*(rim+edge+caustic)*select(1.,.78+pressure*.55,drop);
    c=mix(c*(1.-bounce),vec3f(1.),min(.94,amountReflected+sparkle));
    result.color=mix(result.color,c,alpha);
    return result;
}
@fragment fn compositeFS(v:Quad) -> @location(0) vec4f {
    let p=v.uv*o.screen.xy;
    var layer=Layer(smoothColor(v.uv)*shade(v.uv),vec2f(0),0.);
    for(var i=0u; i<u32(o.screen.w); i++) {
        layer=glass(layer,p,o.areas[i],select(select(0u,1u,i==1u),3u,i>=7u));
    }
    let dock=o.areas[0];
    if(dock.z>0.){
        layer=glass(layer,p,o.lens,2u);
        let uv=(p+layer.offset-dock.xy)/dock.zw*.5+.5;
        if(all(uv>vec2f(0)) && all(uv<vec2f(1))) {
            let symbol=textureSampleLevel(glyphs,linearEdge,uv,0.);
            layer.color=mix(layer.color,symbol.rgb,min(1.,symbol.a*(1.+.19*layer.glow)));
        }
    }
    layer=glass(layer,p,o.notice,0u);
    if(o.sheet.z>0.) {
        layer=glass(layer,p,o.sheet,4u);
        if(o.rail.z>0.) {
            layer=glass(layer,p,o.rail,5u);
            layer=glass(layer,p,o.tab,6u);
        }
    }
    layer=glass(layer,p,o.toast,1u);
    return vec4f(layer.color,1.);
}
