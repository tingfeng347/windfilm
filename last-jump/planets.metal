// Ray units are equatorial radii. A common optical-depth profile determines
// both the light returned by the ice and the shadow projected on the clouds.
constexpr sampler plLinear(coord::normalized, address::repeat, filter::linear);

float3 plNoise(texture2d<float> noiseTex, float3 p) {
    float3 i = floor(p), f = fract(p);
    f *= f * (3.f - 2.f * f);
    float2 stepZ = float2(19,73);
    float2 uv = (i.xy + f.xy + i.z*stepZ + .5f)/512.f;
    return mix(noiseTex.sample(plLinear,uv,level(0)).xyz,
               noiseTex.sample(plLinear,uv+stepZ/512.f,level(0)).xyz,f.z) - .5f;
}

float3 plFractal(texture2d<float> noiseTex, float3 p, float footprint) {
    float3 a = 0;
    float weight = .57f;
    for (int j=0; j<8; ++j) {
        a += weight*(1.f-smoothstep(.48f,1.7f,footprint))*plNoise(noiseTex,p);
        p = float3(.8f*p.y+.6f*p.z,.8f*p.z-.6f*p.y,p.x)*2.13f + 17.f;
        weight *= .58f;
        footprint *= 2.13f;
    }
    return a;
}

// Smoothly filtered 1-D noise for striae in both cloud and particle bands.
float3 plStrata(texture2d<float> noiseTex, float r, float fp, float seed) {
    float3 a = 0;
    float freq = 14;
    float weight = .68f;
    for (int k=0; k<7; ++k) {
        float2 uv = float2(r*freq,(seed+k*53.f)+.5f)/512.f;
        a += weight*(1.f-smoothstep(.4f,1.45f,fp*freq)) *
            (noiseTex.sample(plLinear,uv,level(0)).xyz-.5f);
        freq *= 2.21f;
        weight *= .79f;
    }
    return a;
}

float plBand(float r, float lo, float hi, float fp) {
    return smoothstep(lo-fp,lo+fp,r)-smoothstep(hi-fp,hi+fp,r);
}

// Returns normal optical depth, radial albedo variations and ice fraction.
float3 plIce(texture2d<float> noiseTex, float r, float fp, bool jade) {
    fp = max(.00016f,fp);
    float3 n = plStrata(noiseTex,r,fp,jade?4.f:19.f);
    // Filter fine compositional seams at a different scale to the broad bands.
    float3 veins = plStrata(noiseTex,r*5.f,fp*5.f,jade?62.f:107.f);
    n += veins * float3(.74f,.57f,.67f);
    float c = plBand(r,1.187f,1.527f,fp);
    float b = plBand(r,1.527f,1.951f,fp);
    float a = plBand(r,2.027f,2.276f,fp);
    float f = plBand(r,2.326f,2.333f,fp)+.21f*plBand(r,2.312f,2.321f,fp);
    float lanes = .48f*plBand(r,1.366f,1.39f,fp) + .68f*plBand(r,1.443f,1.449f,fp)
                + .42f*plBand(r,1.482f,1.496f,fp) + .78f*plBand(r,1.907f,1.914f,fp)
                + .48f*plBand(r,1.987f,2.007f,fp) + .38f*plBand(r,2.251f,2.259f,fp);
    float gaps = .8f*plBand(r,1.29f,1.302f,fp) + .41f*plBand(r,1.548f,1.555f,fp)
               + .58f*plBand(r,1.636f,1.639f,fp) + .46f*plBand(r,1.799f,1.81f,fp)
               + .96f*plBand(r,2.208f,2.219f,fp) + .67f*plBand(r,2.264f,2.267f,fp);
    float base = (.015f*plBand(r,1.164f,2.288f,fp)+.057f*c+.67f*b+.29f*a+.077f*f+.14f*lanes);
    float tau = base*exp2(n.x*2.7f)*(1.f-gaps);
    float pale = .42f+.4f*b+.23f*a+.54f*f+.45f*lanes+.63f*n.y;
    float shade = (.68f+.15f*b+.15f*smoothstep(1.61f,1.95f,r)+.5f*f+.43f*lanes)
                  * exp2(.88f*n.x+.64f*n.z) * (1.f-.74f*gaps);
    if (jade) {
        // A second system with a luminous shepherded outer filament.
        float halo = plBand(r,2.381f,2.47f,fp);
        float filament = plBand(r,2.47f,2.479f,fp)+.43f*plBand(r,2.505f,2.509f,fp);
        float opening = plBand(r,1.692f,1.736f,fp);
        tau = tau*(1.f-.98f*opening)+.017f*halo+.16f*filament;
        shade += .85f*filament;
    }
    return float3(tau,shade,saturate(pale));
}

float3 plSurface(texture2d<float> noiseTex, float3 n, float3 axis, float3 sun,
                 float3 rd, float fp, float t, bool jade) {
    float mu = dot(n,sun), eye = saturate(-dot(n,rd));
    float lat = dot(n,axis);
    float3 p = n + t*.000033f*cross(axis,n);
    float3 albedo;
    float spec = 0;
    float3 haze = jade ? float3(.042f,.35f,.52f) : float3(.44f,.295f,.156f);
    if (!jade) {
        // Latitude-aligned striations and slow eddies at the jet boundaries.
        float3 eddy = plFractal(noiseTex,p*12.f+lat*axis*102.f,fp*16.f);
        float l = abs(lat+.009f*eddy.y);
        float3 bands = plStrata(noiseTex,l,fp,214.f);
        float ivory = saturate(.66f+.61f*bands.x+.085f*sin(l*36.f)+.10f*eddy.y);
        ivory *= 1.f-.47f*smoothstep(.58f,.93f,l);
        albedo = mix(float3(.51f,.325f,.178f),float3(1.f,.886f,.725f),ivory);
        albedo = mix(albedo,float3(.38f,.43f,.465f),.71f*smoothstep(.62f,.965f,l+.13f*bands.y));
        albedo *= (1.f+.18f*bands.z+.125f*eddy.x);
    } else {
        // Curl the cloud layer separately from the lower emerald ocean.
        float3 warp = plFractal(noiseTex,p*3.1f,fp*3.1f);
        float3 ground = plFractal(noiseTex,p*8.f+warp*1.41f,fp*8.f);
        float shore = smoothstep(-.12f,.2f,ground.x+warp.y*.57f);
        albedo = mix(float3(.008f,.078f,.102f), float3(.046f,.535f,.264f), shore);
        albedo *= exp2(ground.z*1.65f);
        float3 skyP = p*14.f+warp*3.2f+ground*1.24f+
                      cross(axis,n)*(.63f*sin(lat*17.f+warp.x)+.002f*t);
        float3 cloud = plFractal(noiseTex,skyP,fp*19.f);
        float wisps = (cloud.x+.18f*warp.x+.35f*ground.y+.095f*sin(22.f*lat+3.f*warp.z)
                       +.13f*abs(lat));
        float amount = smoothstep(.072f,.41f,wisps);
        float coverage = amount*.79f + .17f*smoothstep(-.078f,.4f,wisps);
        albedo = mix(albedo,float3(.83f,.97f,.905f)*(.9f+.31f*cloud.y),coverage);
        float glint = saturate(dot(reflect(rd,n),sun));
        spec = (1.f-coverage)*(.3f*pow(glint,34.f)+1.43f*pow(glint,310.f)*(.82f+.85f*ground.y));
    }

    // Project the rings onto the globe from the same light direction.
    float solarElevation = dot(axis,sun);
    float toPlane = -lat/(solarElevation+copysign(1e-6f,solarElevation));
    float shadow = 1.f;
    if (toPlane>0.f && toPlane<3.8f && mu>-.05f) {
        float r = length(n+sun*toPlane);
        float edge = (fp*.65f + .0025f*toPlane)/max(.07f,abs(solarElevation));
        float tau = plIce(noiseTex,r,edge,jade).x;
        shadow = .05f+.95f*exp(-tau/max(.044f,abs(solarElevation)));
    }
    float direct = pow(max(mu,0.f),.84f);
    float day = smoothstep(-.16f,.22f,mu);
    float3 incident = jade?float3(1.f,.993f,.923f):float3(1.f,.903f,.77f);
    float3 fill = jade?float3(.0013f,.007f,.010f):float3(.007f,.008f,.012f);
    float3 lit = shadow*incident*direct*(albedo+spec)*(jade?.90f:.68f)+fill*(.46f+.36f*albedo);
    float optical = pow(1.f-eye,3.3f);
    lit += haze*(.026f+.224f*optical)*day*(.22f+shadow*.78f);
    return lit;
}

float3 planet(float3 bg, float3 rd, float3 center, float3 axis, float3 sun,
              bool jade, float t, texture2d<float> noiseTex) {
    float dist = dot(center,rd);
    float3 limb = rd*dist-center;
    float impact = length(limb);
    float pixel = max(length(dfdx(rd)),length(dfdy(rd)));
    float fp = max(.00002f,pixel*dist);
    float eyeElevation = dot(center,axis);
    float incidence = dot(rd,axis);
    float plane = eyeElevation/(incidence+copysign(1e-7f,incidence));
    float3 pos = rd*plane-center;
    float r = length(pos);
    float width = .57f*fwidth(r);
    if (dist<=0.f || impact>2.56f) return bg;

    float3 col = bg;
    float z = sqrt(max(0.f,1.f-impact*impact));
    float tNear = dist-z;
    float cover = 1.f-smoothstep(1.f-fp*.53f,1.f+fp*.53f,impact);
    if (cover>0.f) {
        float3 n = normalize(limb-z*rd);
        float3 surface = plSurface(noiseTex,n,axis,sun,rd,fp,t,jade);
        col = mix(col,surface,cover);
    }
    // Analytic tangent-path scattering. Use a finite footprint for thin rims.
    if (impact>.74f && impact<1.18f) {
        float mu = dot(limb,sun)/impact;
        float day = smoothstep(-.19f,.19f,mu);
        float facing = pow(saturate(mu),3.f);
        float forward = pow(saturate(dot(sun,rd)),6.f);
        float d = impact-1.f;
        float h = (jade?.0046f:.0066f)+fp*.36f;
        float halo = exp(-abs(d)/h);
        float glow = exp(-abs(d)/(h*4.2f));
        float3 atmosphere = jade?float3(.126f,.83f,.821f):float3(1.f,.592f,.295f);
        float3 hot = jade?float3(.91f,1.f,.972f):float3(1.f,.888f,.652f);
        float3 scatter = mix(atmosphere,hot,.6f*facing);
        col += scatter * (halo*.57f+glow*.057f)*(.021f+day*(.27f+1.78f*facing+3.2f*forward));
    }

    if (plane<=0.f || r<1.11f || r>2.55f || (plane>tNear && cover>.9999f)) return col;
    float3 ice = plIce(noiseTex,r,min(width,.1f),jade);
    float oblique = max(.009f,abs(incidence));
    float optical = 1.f-exp(-ice.x/oblique);
    float sunCos = dot(sun,axis);
    float3 base = jade ? mix(float3(.32f,.199f,.097f),float3(1.f,.832f,.635f),ice.z)
                       : mix(float3(.303f,.212f,.145f),float3(.95f,.81f,.636f),ice.z);
    float along = dot(sun,pos);
    float edge = length(pos-sun*along);
    float penumbra = .01f+.005f*abs(along)+fp;
    float shadow = along<0.f?smoothstep(1.f-penumbra,1.f+penumbra,edge):1.f;
    float sameSide = step(0.f,eyeElevation*sunCos);
    float luminance = (.24f+.78f*sqrt(abs(sunCos))) * mix(.46f+.36f*exp(-ice.x*3.f),1.f,sameSide);
    float forward = pow(saturate(dot(rd,sun)),18.f);
    luminance += forward*(.36f+.89f*exp(-ice.x*4.f));
    float3 scattered = base*ice.y*(luminance*shadow*(jade?.61f:.49f)+.003f) +
                       float3(.002f,.0023f,.0033f);
    return mix(col,scattered,optical*(plane>tNear?1.f-cover:1.f));
}
