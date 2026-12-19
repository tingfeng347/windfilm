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
    reset, update, uniform, stillSample, action:jump,
    touch:{a:'左',w:'进',x:'停',s:'退',d:'右'},
    help:'W / S 推进　A / D 转向　↑ ↓ 俯仰　X 停船'
  };
}
