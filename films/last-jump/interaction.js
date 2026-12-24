function createInteraction({keys, status}) {
  const held = key => Number(keys.has(key));
  let yaw, pitch, speed, position, age, stage, flight, engine;
  function reset() {
    yaw = pitch = speed = age = stage = 0;
    position = [0,0,0];
  }
  function jump() {
    if (stage === 2) reset();
    else if (!stage) {
      yaw = Math.atan2(Math.sin(yaw), Math.cos(yaw));
      stage = 1;
      age = speed = 0;
    }
  }
  function update({dt}) {
    const moving = stage === 1 || speed !== 0 || keys.size > 0;
    if (moving) age += dt;
    if (stage === 1) {
      const decay = Math.exp(-dt*3);
      yaw *= decay;
      pitch *= decay;
      position[0] *= decay;
      position[1] = -.18 + (position[1]+.18)*decay;
      position[2] = -2.6 + (position[2]+2.6)*Math.exp(-dt*.43);
      if (age >= 10) {
        stage = 2;
        age = 0;
        position = [0,0,0];
      }
    } else {
      yaw += (held('d')-held('a'))*dt;
      pitch = clamp(pitch+(held('arrowup')-held('arrowdown'))*dt,-1.2,1.2);
      speed = held('x') ? 0 : clamp(speed+(held('w')-held('s'))*dt*.28,-.25,.65);
      const direction = [Math.sin(yaw)*Math.cos(pitch),Math.sin(pitch),-Math.cos(yaw)*Math.cos(pitch)];
      position = position.map((value,index) => value+dt*speed*direction[index]);
      if (!stage && Math.hypot(position[0],position[1]+.18,position[2]+3) < .45) jump();
    }
    const time = stage === 1 ? 10+age*1.3 : stage === 2 ? 26+.5*Math.sin(age) : 9.6+.25*Math.sin(.5*age);
    engine = stage === 0 ? 11.9+Math.abs(speed) : time;
    flight = [...position,time,yaw,pitch,0,0];
    const heading = (Math.round(yaw*180/Math.PI)%360+360)%360;
    status({
      zone:['土星轨道','虫洞航道','三星系'][stage],
      label:['启动跃迁','跃迁中…','返回土星'][stage],
      disabled:stage === 1,
      hud:stage === 1 ? 'JUMP  '+Math.floor(age*10)+'%' : Math.round(speed*1000)+' km/s  ·  '+heading+'°'
    });
    return moving;
  }
  function uniform(slot, values) {
    if (slot === 0) values.set([engine,engine*24],32);
    if (slot === 27) values.set(flight);
  }
  // Three subpixel positions with zero net displacement. Keep the clock fixed.
  function stillSample(slot, values, sample) {
    if (slot !== 0) return;
    values.set([[-1/3,-1/6],[1/3,-1/6],[0,1/3]][sample],30);
    values.set([sample,3],34);
  }
  return {
    reset, update, uniform, stillSample, geometry:shipGeometry(), action:jump,
    touch:{a:'左',w:'进',x:'停',s:'退',d:'右'},
    help:'W / S 推进　A / D 转向　↑ ↓ 俯仰　X 停船'
  };
}

// Bounds include antennae and luminous details. Expand by one pixel to
// cover all shutter positions and floating-point rounding at the edges.
function shipFrustum(s) {
  const w = s[3]*(1+2/s[28]), h = s[3]*(s[7]+2/s[28]);
  const sx = Math.sqrt(1+w*w), sy = Math.sqrt(1+h*h);
  return (x,y,z,r) => {
    x -= s[0]; y -= s[1]; z -= s[2];
    const depth = x*s[12]+y*s[13]+z*s[14];
    return depth+r >= .3 && Math.abs(x*s[4]+y*s[5]+z*s[6]) <= w*depth+r*sx &&
      Math.abs(x*s[8]+y*s[9]+z*s[10]) <= h*depth+r*sy;
  };
}

function shipGeometry() {
  let panelList, bounds, filtered = false;
  return {
    model(s,range,storage) {
      const visible = shipFrustum(s);
      if (range.instances === 1) {
        if (!visible(0,0,0,54)) range.count = 0;
        return;
      }
      const fleet = storage(2);
      while (range.instances) {
        const i = (range.instances-1)*4;
        if (visible(fleet[i],fleet[i+1],fleet[i+2],26*fleet[i+3])) break;
        range.instances--;
      }
    },
    boxModel(s,range,storage,write) {
      if (!shipFrustum(s)(0,0,0,54)) {
        range.count = 0;
        return;
      }
      const width = s[28], height = s[29], focal = width/(2*s[3]);
      const depthToShip = -(s[0]*s[12]+s[1]*s[13]+s[2]*s[14]);
      // Mid-distance shots keep all details. Only inspect panels during
      // close passes (frustum clipping) or below nine pixels per world unit.
      if (depthToShip > 55 && focal/depthToShip >= 9) {
        if (filtered) {
          write(28,storage(28));
          filtered = false;
        }
        return;
      }
      const panels = storage(2);
      if (!panelList) {
        panelList = new Float32Array(storage(28).length);
        bounds = new Float32Array(range.instances*2);
        for (let j=0;j<range.instances;j++) {
          const i = j*16;
          const a = Math.hypot(panels[i+4],panels[i+5],panels[i+6]);
          const b = Math.hypot(panels[i+8],panels[i+9],panels[i+10]);
          const c = Math.hypot(panels[i+12],panels[i+13],panels[i+14]);
          bounds[j*2] = .5*(a+b+c);
          bounds[j*2+1] = .5*Math.min(a,b,c);
        }
      }
      const mx = width/2-s[30], my = height/2-s[31];
      const rx = s[4], ry = s[5], rz = s[6];
      const ux = s[8], uy = s[9], uz = s[10];
      const dx = s[12], dy = s[13], dz = s[14];
      let count = 0;
      for (let j=0;j<range.instances;j++) {
        const i = j*16;
        const x = panels[i]-s[0], y = panels[i+1]-s[1], z = panels[i+2]-s[2];
        const depth = x*dx+y*dy+z*dz;
        const radius = bounds[j*2];
        if (depth+radius < .3) continue;
        if (depth-radius > .3) {
          // The projection of a box is bounded by its support in each screen
          // direction divided by the nearest possible depth. Keep every box
          // containing a pixel centre, plus a guard for rasterizer rounding.
          const scale = focal/(depth-radius);
          const ax = (x*rx+y*ry+z*rz)/depth;
          const ay = (x*ux+y*uy+z*uz)/depth;
          const cx = mx+ax*focal, cy = my-ay*focal;
          const dxPixel = Math.max(.5-cx,cx-width+.5,Math.abs(cx-Math.floor(cx)-.5));
          const dyPixel = Math.max(.5-cy,cy-height+.5,Math.abs(cy-Math.floor(cy)-.5));
          if (scale*bounds[j*2+1] < .51 || dxPixel > .5 || dyPixel > .5) {
            if (dxPixel > .025+scale*panelExtent(panels,i,rx-ax*dx,ry-ax*dy,rz-ax*dz)) continue;
            if (dyPixel > .025+scale*panelExtent(panels,i,ux-ay*dx,uy-ay*dy,uz-ay*dz)) continue;
          }
        }
        panelList[count] = j-count;
        count++;
      }
      range.instances = count;
      write(28,panelList);
      filtered = true;
    }
  };
}

function panelExtent(p,i,x,y,z) {
  return .5*(Math.abs(x*p[i+4]+y*p[i+5]+z*p[i+6])+
    Math.abs(x*p[i+8]+y*p[i+9]+z*p[i+10])+
    Math.abs(x*p[i+12]+y*p[i+13]+z*p[i+14]));
}
