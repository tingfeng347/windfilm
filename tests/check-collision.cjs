// Run the actual camera and collision helper without a browser.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const scripts = ['camera','collision'].map(name =>
  fs.readFileSync(path.join(__dirname,'../web',name+'.js'),'utf8'));
const {OrbitCamera,cameraSlide} = vm.runInNewContext(
  scripts.join('\n') + '\n({OrbitCamera,cameraSlide})',{innerWidth:800,innerHeight:600,clamp:(v,lo,hi)=>Math.min(hi,Math.max(lo,v))});
function close(actual,expected,eps=.001) {
  assert.ok(Math.abs(actual-expected) < eps,actual+' != '+expected);
}

const wall = cameraSlide(({block}) => block(0,0,.01,2,0,3),.1);
const start = [-20,1,0];
close(wall(start,[20,1,0])[0],-.11); // Never tunnel through a thin wall.
const slide = wall([-1,1,0],[1,1,1]);
close(slide[0],-.11);
close(slide[2],1);
assert.deepEqual(start,[-20,1,0]);
assert.deepEqual([...wall(start,start)],start);
assert.deepEqual([...wall([0,1,0],[2,1,0])],[2,1,0]); // Exit a stale bookmark.
close(wall([2,1,0],[0,1,0])[0],.11);
assert.deepEqual([...wall([-2,4,0],[2,4,0])],[2,4,0]);

const room = cameraSlide(({solid,block,post}) => {
  block(24,0,.1,2,0,4);              // Straddles a cell boundary.
  block(22,1.9,3,.1,0,4);
  post(0,0,.5,0,2);
  solid(8,10,-2,2,0,2,[[0,1,-.5,1]]); // y <= 1 + .5z
  solid(-1000,1000,-1000,1000,-2,-1);
},.1);
const corner = room([23,1,1],[25,1,3]);
close(corner[0],23.8);
close(corner[2],1.7);
close(room([0,1,-1],[0,1,1])[2],-.6);
assert.ok(room([9,.6,-1.8],[9,.6,1])[1]>1);
close(room([1,0,3],[1,-3,3])[1],-.9);
assert.throws(()=>cameraSlide(({solid})=>solid(1,0,0,1,0,1)),/bounds/);
assert.throws(()=>cameraSlide(({solid})=>solid(0,1,0,1,0,1,[[0,0,0,1]])),/plane/);
assert.throws(()=>cameraSlide(()=>{},-1),/clearance/);

// Rotated anchor, two world units per local step. The reflected pass must
// reuse the same position without invoking collision a second time.
const camera = new OrbitCamera(.25);
let moves=0;
camera.slide = (a,b) => { moves++; return wall(a,b); };
const base = new Float32Array([-1,1,0,.6, 0,0,1,.75, 0,1,0,0, 1,0,0,2]);
camera.apply(base.slice());
camera.setFirstPerson(true);
camera.travel(.25,0,1);
const pose=base.slice();
camera.apply(pose);
close(pose[0],-.11);
close(pose[2],.5);
const reflected=base.slice();
reflected[9]=-1;
camera.apply(reflected);
close(reflected[0],pose[0]);
close(reflected[1],-pose[1]);
assert.equal(moves,1);
camera.travel(0,-3,0);
close(camera.eye[1],.25);
camera.reset();
assert.equal(camera.eye,null);
camera.setFirstPerson(false);
camera.travel(1,0,0);
assert.equal(moves,2); // Orbit motion is unchanged.
const free = new OrbitCamera(null);
free.apply(base.slice());
free.setFirstPerson(true);
free.travel(0,0,1);
free.apply(pose);
close(pose[0],1);
console.log('Camera slide, clearance, columns, ramps, mirrors and free travel passed');
