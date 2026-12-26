// Optional first-person eye protection. Static convex obstacles, in scene units.
// Build once per page. Long moves test the entire segment, not just the endpoint.
function cameraSlide(register, margin = .145) {
  if (!Number.isFinite(margin) || margin < 0) throw new RangeError('Invalid camera clearance');
  const skin = Math.max(1e-7, Math.min(.0003, margin * .01)), cell = 24, reach = 4;
  const all = [], bins = new Map(), world = [];
  const key = (x, z) => x + ':' + z;
  function solid(l, r, n, s, low, high, planes = [], swap = false) {
    // Halfspaces a*x + b*y + c*z <= d. Unit normals give the same
    // clearance on inclined, horizontal and vertical faces.
    if (![l, r, n, s, low, high].every(Number.isFinite) || l > r || n > s || low > high)
      throw new RangeError('Invalid camera obstacle bounds');
    const faces = [];
    for (const [a, b, c, d] of [
             [1, 0, 0, r], [-1, 0, 0, -l], [0, 0, 1, s], [0, 0, -1, -n], [0, 1, 0, high], [0, -1, 0, -low],
             ...planes]) {
      const h = Math.hypot(a, b, c);
      if (!(h > 0) || !Number.isFinite(h) || !Number.isFinite(d) || !Number.isFinite(d / h))
        throw new RangeError('Invalid camera obstacle plane');
      faces.push((swap ? c : a) / h, b / h, (swap ? a : c) / h, d / h + margin);
    }
    if (swap) [l, r, n, s] = [n, s, l, r];
    const body = {
      l: l - margin,
      r: r + margin,
      n: n - margin,
      s: s + margin,
      low: low - margin,
      high: high + margin,
      faces
    };
    all.push(body);
    const extent = Math.max(body.r - body.l, body.s - body.n);
    if (extent > 500 || Math.max(Math.abs(l), Math.abs(r), Math.abs(n), Math.abs(s)) > 1e12) {
      world.push(body);
      return;
    }
    // The start cell alone suffices for local motion up to four units.
    // A longer seek uses the same exact segment test over the larger list.
    for (let i = Math.floor((body.l - reach) / cell); i <= Math.floor((body.r + reach) / cell); i++) {
      for (let j = Math.floor((body.n - reach) / cell); j <= Math.floor((body.s + reach) / cell); j++) {
        const k = key(i, j);
        if (!bins.has(k)) bins.set(k, []);
        bins.get(k).push(body);
      }
    }
  }
  function block(x, z, a, b, lo, hi, swap = false) {
    solid(x - a, x + a, z - b, z + b, lo, hi, [], swap);
  }
  function post(x, z, r, lo, hi) {
    const planes = [];
    for (let k = 1; k < 12; k++)
      if (k % 3) {
        const a = Math.cos(k * Math.PI / 6), c = Math.sin(k * Math.PI / 6);
        planes.push([a, 0, c, a * x + c * z + r]);
      }
    solid(x - r, x + r, z - r, z + r, lo, hi, planes);
  }
  register({solid, block, post});

  // Clip a segment against a convex body. Ignore a body containing the
  // starting point, so loading an old bookmark can never eject the user.
  // After exit the same solid blocks a return through it normally.
  function sweep(list, x, y, z, u, v, w, hit) {
    const l = Math.min(x, x + u), r = Math.max(x, x + u), n = Math.min(z, z + w), s = Math.max(z, z + w);
    const lo = Math.min(y, y + v), hi = Math.max(y, y + v);
    bodies: for (const body of list) {
      if (l > body.r || r < body.l || n > body.s || s < body.n || lo > body.high || hi < body.low) continue;
      const planes = body.faces;
      let enter = -Infinity, exit = 1, face = -1, inside = true;
      for (let i = 0; i < planes.length; i += 4) {
        const a = planes[i], b = planes[i + 1], c = planes[i + 2];
        const gap = a * x + b * y + c * z - planes[i + 3], speed = a * u + b * v + c * w;
        if (gap >= -skin * .25) {
          if (speed >= -1e-12) continue bodies;
          inside = false;
        }
        if (speed < -1e-12) {
          const t = -gap / speed;
          if (t > enter) {
            enter = t;
            face = i;
          }
        } else if (speed > 1e-12)
          exit = Math.min(exit, -gap / speed);
        if (enter >= exit || enter >= hit.t) continue bodies;
      }
      if (inside || face < 0 || exit <= 0) continue;
      hit.t = Math.max(0, enter);
      hit.a = planes[face];
      hit.b = planes[face + 1];
      hit.c = planes[face + 2];
    }
  }
  return function slide(startXYZ, endXYZ) {
    let [x, y, z] = startXYZ;
    let u = endXYZ[0] - x, v = endXYZ[1] - y, w = endXYZ[2] - z;
    if (!Number.isFinite(u + v + w) || !(u || v || w)) return [x, y, z];
    const hit = {t: 1, a: 0, b: 0, c: 0};
    for (let i = 0; i < 6; i++) {
      hit.t = 1;
      if (Math.abs(u) > reach || Math.abs(w) > reach)
        sweep(all, x, y, z, u, v, w, hit);
      else {
        sweep(world, x, y, z, u, v, w, hit);
        const nearby = bins.get(key(Math.floor(x / cell), Math.floor(z / cell)));
        if (nearby) sweep(nearby, x, y, z, u, v, w, hit);
      }
      if (hit.t === 1) return i ? [x + u, y + v, z + w] : [endXYZ[0], endXYZ[1], endXYZ[2]];
      const {t, a, b, c} = hit;
      // Back off along the incoming segment, never along the normal.
      // Even at a corner a zero-length input cannot move the camera.
      const move = Math.max(0, t - skin / Math.hypot(u, v, w));
      x += move * u;
      y += move * v;
      z += move * w;
      // Slide horizontally on a nearly vertical wall, without climbing it.
      const level = v === 0 && Math.abs(b) < .2;
      const inward = (a * u + b * v + c * w) / (level ? a * a + c * c : 1);
      u = (1 - move) * (u - a * inward);
      v = (1 - move) * (level ? 0 : v - b * inward);
      w = (1 - move) * (w - c * inward);
      if (u * u + v * v + w * w < 1e-14) break;
    }
    return [x, y, z];
  };
}
