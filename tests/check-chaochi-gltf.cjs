// Optional independent Khronos glTF 2.0 validation of the final files.
const {readFileSync,writeFileSync,mkdirSync}=require('node:fs')
const {join}=require('node:path')
const {createHash}=require('node:crypto')
const assert=require('node:assert/strict')
const validator=require('gltf-validator')
const root=join(__dirname,'../out/chaochi/exchange')
const evidence=join(__dirname,'../build/chaochi/gltf')
mkdirSync(evidence,{recursive:true})
async function run(){
  const {assets}=JSON.parse(readFileSync(join(root,'manifest.json')))
  assert.equal(assets.length,8)
  for(const item of assets){
    const content=readFileSync(join(root,item.file))
    assert.equal(content.length,item.bytes)
    const result=await validator.validateBytes(new Uint8Array(content.buffer,content.byteOffset,content.length),
      {uri:item.file,format:'glb'})
    result.sha256=createHash('sha256').update(content).digest('hex')
    assert.equal(result.sha256,item.sha256)
    writeFileSync(join(evidence,item.file+'.json'),JSON.stringify(result,null,2))
    const {numErrors,numWarnings}=result.issues
    console.log(item.file,numErrors,'errors',numWarnings,'warnings',result.info.totalTriangleCount,'triangles')
    if(numErrors||numWarnings)process.exitCode=1
  }
}
run().catch(e=>{console.error(e);process.exitCode=1})