class OrbitCamera {
  constructor(floor) {
    this.floor = floor;
    this.reset();
  }
  reset() {
    this.yaw = this.pitch = 0;
    this.distance = 1;
    this.minPitch = -1.36;
    this.offset = [0,0,0];
    this.lastPose = this.anchor = this.eye = null;
  }
  setFirstPerson(enabled) {
    const current = this.lastPose;
    this.reset();
    this.first = enabled;
    if (enabled) this.anchor = current;
  }
  orbit(dx, dy) {
    const sensitivity = 3 / Math.max(460, Math.min(innerWidth, innerHeight));
    this.yaw -= dx*sensitivity;
    this.pitch = clamp(this.pitch+dy*sensitivity,this.first ? -1.54 : this.minPitch,this.first ? 1.54 : 1.36);
  }
  zoom(factor) {
    if (this.first) return this.travel(0,0,-.45*Math.log(factor));
    this.distance = clamp(this.distance*factor,.32,3.5);
  }
  basis(pitch = this.pitch) {
    const sinYaw = Math.sin(this.yaw), cosYaw = Math.cos(this.yaw);
    const sinPitch = Math.sin(pitch), cosPitch = Math.cos(pitch);
    return {
      right:[cosYaw,0,sinYaw],
      up:[-sinYaw*sinPitch,cosPitch,cosYaw*sinPitch],
      ahead:[-sinYaw*cosPitch,-sinPitch,cosYaw*cosPitch]
    };
  }
  pan(dx, dy) {
    const scale = this.distance / Math.max(360,innerHeight);
    this.travel(-dx*scale,dy*scale,0);
  }
  travel(horizontal, vertical, forward) {
    const {right,up,ahead} = this.basis();
    if (this.first && this.slide) {
      // Only manual travel moves the eye. Reflections, repeated draws and
      // camera samples must all reuse the accepted position without resweeping.
      const base = this.anchor;
      if (!base) return;
      const start = this.eye || [base[0],base[1],base[2]];
      if (this.floor != null) start[1] = Math.max(this.floor,start[1]);
      const delta = right.map((x,i) => horizontal*x + vertical*up[i] + forward*ahead[i]);
      const end = start.map((value,i) => value + base[15] *
        (base[4+i]*delta[0] + base[8+i]*delta[1] + base[12+i]*delta[2]));
      if (this.floor != null) end[1] = Math.max(this.floor,end[1]);
      this.eye = this.slide(start,end);
      if (this.floor != null) this.eye[1] = Math.max(this.floor,this.eye[1]);
      return;
    }
    this.offset = this.offset.map((value,axis) => value + horizontal*right[axis] +
      vertical*up[axis] + forward*ahead[axis]);
  }
  floorLimit(values, focus) {
    if (this.floor == null) return -1.36;
    const mirror = Math.sign(values[9]);
    const side = mirror*values[5], up = mirror*values[9], forward = mirror*values[13];
    const flat = forward*Math.cos(this.yaw) - side*Math.sin(this.yaw);
    const vertical = this.offset[0]*side + this.offset[1]*up + this.offset[2]*forward;
    const center = mirror*values[1] + focus*(forward+vertical);
    const limit = (center-this.floor)/(focus*this.distance*Math.hypot(flat,up));
    return clamp(Math.atan2(flat,up)-Math.asin(clamp(limit,-1,1)),-1.36,1.36);
  }
  apply(values, lens) {
    const aspect = innerWidth / innerHeight;
    const frameAspect = 1 / values[7];
    const framing = Math.max(1, .76*frameAspect/aspect, .85*aspect/frameAspect);
    const focus = values[15];
    if (!(focus > 0)) return;
    const mirror = values[9] < 0 ? -1 : 1;
    let lensX = 0, lensY = 0;
    if (lens) {
      const [info, jitterX, jitterY] = lens;
      const pixel = 2*values[3]*focus/values[info];
      const shiftX = values[info+2]-jitterX, shiftY = values[info+3]-jitterY;
      lensX = -shiftX*pixel;
      lensY = shiftY*pixel;
      values[info+2] = jitterX + (this.first ? 0 : shiftX/(framing*this.distance));
      values[info+3] = jitterY + (this.first ? 0 : shiftY/(framing*this.distance));
    }
    if (this.first) {
      this.applyFirstPerson(values,mirror,lensX,lensY);
      values[3] *= framing;
      return;
    }
    const field = values[3];
    values[3] *= framing;
    this.minPitch = this.floorLimit(values, focus);
    const {right,up,ahead} = this.basis(Math.max(this.pitch,this.minPitch));
    for (let axis = 0; axis < 3; axis++) {
      const side = values[4+axis], vertical = values[8+axis], forward = values[12+axis];
      const project = vector => side*vector[0] + vertical*vector[1] + forward*vector[2];
      values[axis] += focus*(project(this.offset) + forward - this.distance*project(ahead));
      values[axis] += lensX*(project(right)-side) + lensY*(project(up)-vertical);
      values[4+axis] = project(right);
      values[8+axis] = project(up);
      values[12+axis] = project(ahead);
    }
    if (this.floor != null) values[1] = mirror*Math.max(this.floor,mirror*values[1]);
    values[15] = focus*this.distance;
    if (mirror > 0) {
      this.lastPose = values.slice(0,16);
      this.lastPose[3] = field;
      for (let axis = 0; axis < 3; axis++)
        this.lastPose[axis] -= lensX*values[4+axis]+lensY*values[8+axis];
    }
  }
  applyFirstPerson(values,mirror,lensX,lensY) {
    if (!this.anchor && mirror > 0) {
      this.anchor = values.slice(0,16);
      for (let axis = 0; axis < 3; axis++)
        this.anchor[axis] -= lensX*values[4+axis]+lensY*values[8+axis];
    }
    if (!this.anchor) return;
    const base = this.anchor;
    const {right,up,ahead} = this.basis();
    for (let axis = 0; axis < 3; axis++) {
      const flip = axis === 1 ? mirror : 1;
      const project = vector => base[4+axis]*vector[0] + base[8+axis]*vector[1] + base[12+axis]*vector[2];
      values[axis] = flip*(this.eye ? this.eye[axis] : base[axis] + base[15]*project(this.offset));
      values[4+axis] = flip*project(right);
      values[8+axis] = flip*project(up);
      values[12+axis] = flip*project(ahead);
    }
    values[3] = base[3];
    values[15] = base[15];
    if (this.floor != null) values[1] = mirror*Math.max(this.floor,mirror*values[1]);
  }
}

function attachGestures(camera, getControls, interact) {
  const pointers = new Map();
  canvas.oncontextmenu = event => event.preventDefault();
  canvas.onpointerdown = event => {
    canvas.setPointerCapture(event.pointerId);
    pointers.set(event.pointerId,event);
  };
  canvas.onlostpointercapture = canvas.onpointercancel = canvas.onpointerup = event => pointers.delete(event.pointerId);
  canvas.onpointermove = event => {
    const previous = pointers.get(event.pointerId);
    if (!previous) return;
    pointers.set(event.pointerId,event);
    const dx = event.clientX-previous.clientX, dy = event.clientY-previous.clientY;
    if (!dx && !dy) return;
    const controls = getControls();
    if (pointers.size === 2) {
      const other = [...pointers.values()].find(point => point.pointerId !== event.pointerId);
      const span = point => Math.hypot(point.clientX-other.clientX, point.clientY-other.clientY);
      camera.pan(dx/2,dy/2);
      camera.zoom(Math.max(1,span(previous))/Math.max(1,span(event)));
    } else if (event.shiftKey || previous.buttons & 6) camera.pan(dx,dy);
    else if (controls.drag) controls.drag(dx,dy);
    else camera.orbit(dx,dy);
    interact();
  };
  canvas.onwheel = event => {
    event.preventDefault();
    const controls = getControls();
    const delta = event.deltaY * [1,16,innerHeight][event.deltaMode];
    if (controls.zoom) controls.zoom(delta);
    else camera.zoom(Math.exp(clamp(delta*(event.ctrlKey ? .01 : .001),-.5,.5)));
    interact();
  };
  return () => pointers.clear();
}
