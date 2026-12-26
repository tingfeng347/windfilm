struct Surface {
    @builtin(position) clip: vec4f,
    @location(0) local: vec3f,
    @location(1) normal: vec3f,
    @location(2) rgb: vec3f,
    @location(3) @interpolate(flat) material: u32,
}
fn vertexPos(v:Point) -> vec3f {
    var p=v.pos.xyz;
    if(u.object.x==2.) {
        let xz=localXZ(p.xz-u.origin.xy);
        let y=p.y*u.state.y+u.sun.w*smoothstep(180.,390.,length(xz));
        p=vec3f(xz.x,y,xz.y);
    } else if(u.object.x==1.) {
        p.y+=u.sun.w;
    }
    return p;
}
@vertex fn shadowVS(@builtin(vertex_index) i:u32) -> @builtin(position) vec4f {
    return vec4f(lightSpace(vertexPos(points[i])),1.);
}
@vertex fn geometryVS(@builtin(vertex_index) i:u32) -> Surface {
    let v=points[i];
    let packed=u32(v.pos.w);
    let albedo=vec3f(f32(packed>>16u),f32((packed>>8u)&255u),f32(packed&255u))/255.;
    let p=vertexPos(v);
    var n=v.normal.xyz;
    if(u.object.x==2.) {
        let a=localXZ(n.xz);
        n=normalize(vec3f(a.x,n.y/u.state.y,a.y));
    }
    let y=select(p.y,2.*u.sun.w-p.y,u.state.w>.5);
    return Surface(project(vec3f(p.x,y,p.z)),p,n,albedo,u32(v.normal.w));
}

fn country(albedo:vec3f,p:vec3f,n:vec3f,view:vec3f,dist:f32) -> vec3f {
    let xy=globalXZ(p.xz);
    let t=xy*.012+p.y*.003;
    let woodland=octaves(t*.32);
    let leaves=noise(t*2.16).xyz;
    let canopy=octaves(t*1.57);
    let green=mix(vec3f(.645,.827,.891),vec3f(1.28,1.26,.935),woodland);
    let rough=noise(t*.79).zw+leaves.zx*.41-vec2f(.705);
    let bumpy=normalize(n+vec3f(rough.x,0.,rough.y)*.41);
    let crest=pow(sat(dot(bumpy,u.sun.xyz)*.92+.081),.84);
    let lit=vec3f(.313,.529,.688)+crest*vec3f(1.092,.866,.519);
    let near=1.-smoothstep(2200.,7200.,dist);
    let foliage=octaves(xy*.245+vec2f(p.y*.178));
    let cover=noise((xy+vec2f(.51,.82)*p.y)*1.42);
    let thinning=smoothstep(0.,1.,cover.y*(.28+foliage)+.12*cover.x);
    let speckle=.532+.89*canopy+near*((foliage-.5)*.79+.365*(thinning-.5));
    let fields=.81+.32*smoothstep(.27,.61,woodland);
    var c=albedo*green*speckle*lit*fields;
    let rock=smoothstep(.29,.56,1.-n.y+(leaves.x-.5)*.35+.086*near);
    c=mix(c,vec3f(.529,.463,.359)*lit*(.7+.53*leaves.z),rock*.7);
    let h=(p.y-u.sun.w)/u.state.y;
    let beach=1.-smoothstep(.2,5.4+leaves.y*2.,h);
    c=mix(c,vec3f(.699,.627,.49)*lit,beach);
    if(dist<380. && h<18.){
        // The rock shelf spans only the local patch. Project on a vertical
        // plane on steep faces, avoiding stretched sand below the piers.
        let side=select(p.x,p.z,abs(n.x)>.69);
        let seam=octaves(vec2f(side*.92,p.y*1.67)+p.xz*.18);
        let grit=noise(vec2f(side,p.y)*27.);
        let nd=normalize(n+vec3f(grit.x-.5,seam-.52,grit.y-.5)*.68);
        let mottled=vec3f(.454,.415,.344)*(.52+seam*.904+grit.z*.24);
        let moss=mix(vec3f(.48,.562,.452),vec3f(1.),smoothstep(-.12,.92,p.y-u.sun.w+seam*.34));
        let cliff=mottled*moss*(vec3f(.43,.492,.549)+vec3f(.769,.617,.385)*sat(dot(nd,u.sun.xyz)));
        let exposure=(1.-smoothstep(106.,380.,dist))*(1.-smoothstep(6.,18.,h));
        c=mix(c,cliff,exposure*sat(.734+1.-n.y));
    }
    let rim=pow(1.-sat(abs(dot(n,view))),3.);
    c+=vec3f(.101,.155,.139)*rim*(.19+crest);
    let coast=1.-smoothstep(.9,9.,h);
    c=mix(c,vec3f(.83,.801,.678)*(.602+.428*leaves.z),coast*u.state.z);
    return c;
}
fn towers(albedo:vec3f,p:vec3f,n:vec3f,view:vec3f,dist:f32) -> vec3f {
    let light=sat(dot(n,u.sun.xyz));
    let uv=vec2f(dot(p.xz,vec2f(n.z,-n.x)),p.y/u.state.y);
    let floors=uv/vec2f(2.55,3.20);
    let pane=fract(floors);
    let pattern=noise(floor(floors)*1.37);
    let glass=vec3f(.317,.454,.516)*(.68+.86*pattern.y);
    let bottom=smoothstep(.16,.24,pane.y);
    let sash=smoothstep(.22,.26,abs(pane.x-.5));
    let mask=bottom*(1.-smoothstep(.76,.86,pane.y))*(1.-sash);
    let frame=select(1.,.71,abs(pane.x-.5)<.027);
    let recess=smoothstep(.06,.14,pane.y)*(1.-smoothstep(.84,.94,pane.y));
    let band=mix(vec3f(1.),vec3f(.89,.849,.77),step(.5,fract(floors.x*.5)));
    let detail=1.-smoothstep(940.,2560.,dist);
    let paint=albedo*mix(vec3f(1.),band*(1.-.116*recess),detail);
    let wall=mix(paint,glass*frame,mix(.18,mask*.96,detail)*(1.-abs(n.y)));
    let base=.684+.316*smoothstep(0.,71.,p.y/u.state.y);
    let gloss=pow(sat(dot(reflect(-view,n),u.sun.xyz)),24.);
    let lit=vec3f(.542,.612,.68)+vec3f(.832,.715,.537)*light;
    return wall*base*lit*(1.+u.state.z*.191)+gloss*.61;
}
fn pier(albedo:vec3f,p:vec3f,n:vec3f,view:vec3f,dist:f32,m:u32) -> vec3f {
    let squint=1.-sat(abs(dot(view,n)));
    let wet=1.-smoothstep(.02,.48,p.y-u.sun.w);
    let plane=select(select(p.xy,p.zy,abs(n.x)>.68),p.xz,abs(n.y)>.68);
    let detail=1.-smoothstep(3.,51.,dist);
    let fleck=noise(plane*162.+p.zx*27.);
    let patina=noise(plane*17.+p.yz*4.);
    var base=albedo;
    var shine=.092;
    var polish=28.;
    var normal=n;
    var reflective=.02;
    if(m==11u) {
        base=textureSampleLevel(wallSign,linearEdge,albedo.rb,0.).rgb;
    } else if(m==14u) {
        // Preserve the contrast of the true cm tick marks.
        base=mix(base,base*vec3f(.94,.89,.78),.31*wet);
    } else if(m==1u) {
        let brushed=noise(plane*vec2f(800,31)).y;
        base*=.903+.16*brushed+.084*patina.y;
        shine=.69;
        polish=57.;
        reflective=.28;
    } else if(m==2u) {
        let grainUV=select(plane.yx,plane.xy,abs(n.z)>.68);
        let fiber=octaves(vec2f(5.,247.)*grainUV+patina.yx*.74);
        base*=.56+fiber*.78+.13*patina.x;
        normal=normalize(n+(fleck.xyz-.5)*detail*.113);
        shine=.17;
    } else if(m==3u || m==4u || m==5u) {
        let flecks=(patina.x-.5)*.19+(fleck.y-.5)*.24*detail;
        base*=1.+flecks+.18*(noise(plane*3.).w-.5);
        let fractured=m==4u;
        normal=normalize(n+(fleck.xyz-.5)*detail*select(.207,.42,fractured));
        if(fractured) {
            let edge=octaves(plane*vec2f(1.27,3.66)+patina.xz*.18);
            let band=smoothstep(.38,.49,edge)*smoothstep(.66,.76,1.1-edge*.64);
            normal=normalize(normal+vec3f(patina.z-.5,edge-.5,patina.y-.5)*.42);
            base*=.74+edge*.345+band*.181;
            base=mix(base,base*vec3f(.62,.75,.661),wet);
        }
        shine=.036;
        if(m==5u) {
            let stain=octaves(plane*vec2f(16,2));
            let salt=octaves(plane*4.84+patina.zw*.15);
            base*=.796+.269*salt+.13*stain;
            base=mix(base,base*vec3f(.615,.696,.511),sat(wet+.237*stain));
            let trace=1.-smoothstep(.014,.104,abs(p.y-u.sun.w-.173+salt*.15));
            base+=vec3f(.126,.129,.109)*trace*stain;
        }
    } else if(m==6u) {
        shine=.72;
        polish=151.;
        reflective=.61;
    } else if(m==7u) {
        let foliage=p.xy+p.z*vec2f(-.51,.77);
        let blade=noise(foliage*vec2f(26.,19.));
        let cluster=noise(foliage*2.5).z*.46+noise(foliage*8.).y*.32+blade.x*.22;
        let cut=smoothstep(.26,.86,cluster);
        normal=normalize(n+(blade.xyz-.5)*1.09);
        base=mix(base*vec3f(.356,.505,.482),base*vec3f(1.19,1.31,.772),cut);
        base+=vec3f(.126,.174,.032)*pow(sat(dot(-view,u.sun.xyz)),2.)*cut;
        shine=.018;
    } else if(m==9u) {
        let ribs=cos(plane.x*78.5)*detail;
        base*=1.+.079*ribs;
        shine=.153;
    } else if(m==10u) {
        return vec3f(1.23,.93,.57);
    }
    let light=u.sun.xyz;
    let shadow=occlusion(p,n);
    let factor=select(mix(1.,shadow,smoothstep(.0,.14,dot(normal,light))),.96,m==14u);
    let diff=sat(dot(normal,light));
    let bounce=vec3f(.298,.355,.42)+vec3f(.204,.235,.284)*(.5+.5*n.y)+vec3f(.077,.09,.082)*wet;
    let warmth=vec3f(1.,.865,.638);
    let direct=diff*factor;
    var rgb=base*(bounce+warmth*direct*.856);
    let refl=reflect(-view,normal);
    let environment=mix(vec3f(.18,.32,.349),vec3f(.815,.887,.944),smoothstep(-.17,.25,refl.y));
    rgb=mix(rgb,environment,reflective*(.72+.43*squint));
    let shininess=pow(sat(dot(refl,light)),polish);
    rgb+=warmth*shine*(shininess*2.63+.09*pow(squint,4.))*factor;
    let dark=select(.28,.061,m==14u);
    rgb*=1.-wet*dark;
    rgb+=vec3f(.03,.04,.03)*pow(squint,3.);
    if(m==14u && u.state.x>.5) {
        // A thin enamel pointer is bound to the exact row, never wave motion.
        let head=p.y-u.sun.w;
        let mark=(1.-smoothstep(.0017,.0034,abs(head)))*step(-.12,p.x);
        rgb=mix(rgb,vec3f(.96,.278,.126),mark);
    }
    return rgb;
}

@fragment fn geometryFS(v:Surface) -> @location(0) vec4f {
    if(u.state.w>.5 && v.local.y<u.sun.w){discard;}
    let n=normalize(v.normal);
    let d=vec3f(u.eye.x,select(u.eye.y,2.*u.sun.w-u.eye.y,u.state.w>.5),u.eye.z)-v.local;
    let dist=max(length(d),.0001);
    let view=d/dist;
    var color:vec3f;
    if(v.material==12u) {color=country(v.rgb,v.local,n,view,dist);}
    else if(v.material==13u) {color=towers(v.rgb,v.local,n,view,dist);}
    else {color=pier(v.rgb,v.local,n,view,dist,v.material);}
    return vec4f(haze(color,-view,dist),1.);
}
