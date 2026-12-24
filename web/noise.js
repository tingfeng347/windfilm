// Match the native 512² RGBA8 atlas exactly, including the little-endian
// channel order. Generate once during setup, before any draw samples it.
function noiseRGBA(seed) {
  const state = new Uint32Array(624);
  state[0] = seed;
  for (let i=1; i<624; i++) {
    const v = state[i-1];
    state[i] = Math.imul(1812433253,v ^ (v >>> 30)) + i;
  }
  const bytes = new Uint8Array(512*512*4);
  const pixels = new DataView(bytes.buffer);
  // MT19937 twist and temper, one 32-bit output per pixel.
  for (let offset=0, i=0; offset<bytes.length; offset+=4, i=(i+1)%624) {
    const x = (state[i] & 0x80000000) | (state[(i+1)%624] & 0x7fffffff);
    let y = state[i] = state[(i+397)%624] ^ (x >>> 1) ^ ((x & 1) ? 0x9908b0df : 0);
    y ^= y >>> 11;
    y ^= (y << 7) & 0x9d2c5680;
    y ^= (y << 15) & 0xefc60000;
    pixels.setUint32(offset,y ^ (y >>> 18),true);
  }
  return bytes;
}
