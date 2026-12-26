// Verify Tint output and actual uploads, including partial rows and non-float bit patterns.
const assert = require('node:assert/strict');
const {execFileSync} = require('node:child_process');
const {chromium} = require('playwright-core');
const stages = JSON.parse(execFileSync('python3', ['-c', `
import json
from web import glsl
shader = """
struct Point { pos:vec4f, uv:vec2f, normal:u32, tone:u32 }
@group(0) @binding(9) var<storage,read> mesh:array<Point>;
@group(0) @binding(1) var<storage,read> joints:array<vec4f>;
@vertex fn vs(@builtin(vertex_index) id:u32) -> @builtin(position) vec4f {
    return vec4f(select(-1.,3.,id==1u),select(-1.,3.,id==2u),0.,1.);
}
@fragment fn fs() -> @location(0) vec4f {
    let v=mesh[2048u];
    let valid=v.pos.z==-3.25 && v.uv.y==0.125 && v.normal==0x7fa12345u &&
              v.tone==0xffd81234u && joints[0u].x==0.75 && mesh[0u].tone==17u;
    return select(vec4f(1.,0.,0.,1.),vec4f(0.,1.,0.,1.),valid);
}
"""
print(json.dumps(glsl.shaders(glsl.compiler(),shader,['vs','fs'],{1,9})))
`]));
(async()=>{
  const browser=await chromium.launch({channel:'chrome',headless:true});
  try {
    const page=await browser.newPage();
    await page.setContent('<canvas width="16" height="16"></canvas>');
    await page.addScriptTag({path:'web/runtime.js'});
    await page.addScriptTag({path:'web/webgl.js'});
    const pixel=await page.evaluate(stages=>{
      const backend=webGL(stages);
      const gl=canvas.getContext('webgl2');
      const raw=new ArrayBuffer(2049*32+16), bytes=new Uint8Array(raw,16);
      const packed=new Uint32Array(raw,16), coords=new Float32Array(raw,16);
      packed[7]=17;
      coords[2048*8+2]=-3.25;
      coords[2048*8+5]=.125;
      packed[2048*8+6]=0x7fa12345;
      packed[2048*8+7]=0xffd81234;
      const mesh=backend.buffer('STORAGE',bytes.byteLength,9);
      const joints=backend.buffer('STORAGE',16,1);
      mesh.write(bytes);
      joints.write(new Uint8Array(new Float32Array([.75,0,0,0]).buffer));
      backend.begin();
      backend.pass(null,null,false,0,true);
      backend.draw(['draw','vs','fs',0,false,false,3,1,0],null,[[9,mesh],[1,joints]]);
      backend.end();
      backend.submit();
      const result=new Uint8Array(4);
      gl.readPixels(0,0,1,1,gl.RGBA,gl.UNSIGNED_BYTE,result);
      mesh.destroy();
      joints.destroy();
      return [...result,gl.getError()];
    },stages);
    assert.deepEqual(pixel,[0,255,0,255,0]);
    console.log('WebGL 2 packed + float storage passed',pixel);
  } finally {await browser.close();}
})().catch(error=>{console.error(error);process.exitCode=1;});
