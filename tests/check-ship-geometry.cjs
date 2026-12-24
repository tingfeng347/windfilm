const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const source = fs.readFileSync('films/last-jump/interaction.js','utf8');
const geometry = vm.runInNewContext(source+'\ncreateInteraction({}).geometry');

const shot = new Float32Array(36);
shot.set([0,0,400,1, 1,0,0,1350/2560, 0,1,0,0, 0,0,-1,1]);
shot.set([2560,1350],28);
const panels = new Float32Array(16*3);
function panel(i,x,y,side) {
  panels.set([x,y,0,7, side,0,0,1, 0,side,0,0, 0,0,side,0],16*i);
}
// The optical axis lands between four pixels. A subpixel lamp at the next
// pixel centre must survive, even though it is smaller than a pixel.
panel(0,0,0,.01);
panel(1,.15625,-.15625,.01);
panel(2,0,0,2);
const offsets = new Float32Array(4);
const original = offsets.slice();
function draw() {
  const range = {count:36,instances:3,first:0};
  geometry.boxModel(shot,range,slot => slot===2 ? panels : original,(slot,values) => {
    assert.equal(slot,28);
    offsets.set(values);
  });
  return Array.from({length:range.instances},(_,i) => i+offsets[i]);
}
assert.deepEqual(draw(),[1,2]);
shot.set([.5,.5],30);
assert.deepEqual(draw(),[0,2]);
shot.set([0,0],30);
shot[2] = 100;
assert.deepEqual(draw(),[0,1,2]); // Switching back must replace the offset list.
shot[2] = .3;
assert.deepEqual(draw(),[0,1,2]); // Never simplify a box crossing the near plane.
const fleet = new Float32Array([0,0,-100,1, 120,0,-100,1, 200,0,-100,1]);
function ships() {
  const range = {count:1,instances:3,first:0};
  geometry.model(shot,range,() => fleet);
  return range.instances;
}
assert.equal(ships(),2); // Second ship intersects the right plane.
shot[0] = 200;
assert.equal(ships(),3);
shot[0] = -400;
assert.equal(ships(),0);
