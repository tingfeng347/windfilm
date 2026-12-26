// Opt-in Windows acceptance. No intercepted responses, timer acceleration or reloading.
const {chromium}=require('playwright-core')
const {join}=require('node:path')
const {spawn}=require('node:child_process')
const {once}=require('node:events')
const {mkdirSync,writeFileSync}=require('node:fs')
const assert=require('node:assert/strict')
const dir=join(__dirname,'../out/chaochi')
const stations=require(join(dir,'data/stations.json'))
const evidence=join(__dirname,'../build/chaochi/live',String(Date.now()))
mkdirSync(evidence,{recursive:true})
console.log(evidence)
function validate(raw,state) {
  const lines=raw.trim().split(/\r?\n/).slice(1)
  assert.equal(lines.length,7)
  assert.equal(state.rows.length,7)
  for(const line of lines) {
    const [name,date,clock,value]=line.split(',').map(s=>s.trim())
    const {id}=stations.find(s=>s.sourceName===name)
    const row=state.rows.find(s=>s.id===id)
    const cm=Number.isFinite(+value)?String(Math.round(100*Number(value))):''
    assert.equal(row.cm,cm)
    assert.equal(+row.time,Date.parse(date+'T'+clock+':00+08:00'))
    assert.ok(row.stamp.includes(clock))
    assert.equal(row.text,cm===''?'缺测':(+value).toFixed(2))
    assert.equal(row.mark,row.text+(cm?'m':''))
    if(id===state.stage.station){
      assert.equal(state.stage.water,cm?row.text:'')
      assert.equal(state.badge,row.text)
      assert.ok(state.time.includes(clock))
    }
  }
}
async function inspect(page) {
  return page.evaluate(()=>({
    stage:{...document.querySelector('#stage').dataset},
    badge:document.querySelector('#label-value').textContent,
    time:document.querySelector('#label-time').textContent,
    mode:document.body.dataset.mode,
    backend:document.body.dataset.backend,
    status:document.querySelector('#notice').textContent,
    rows:[...document.querySelectorAll('#list tr')].map(tr=>({...tr.dataset,
      text:tr.cells[1].textContent,stamp:tr.cells[2].textContent,
      mark:document.querySelector('.marker[data-id="'+tr.dataset.id+'"] b').textContent
    }))
  }))
}
async function check(page,url) {
  let packet
  page.on('response',async r=>{
    if(r.url()===url+'api/tides'){
      packet=await r.json()
      console.log('Received',packet.lastSuccess,packet.error||'OK')
    }
  })
  await page.goto(url)
  await page.waitForSelector('body[data-mode=follow][data-backend]',{timeout:95000})
  await page.keyboard.press('5')
  await page.locator('#stage[data-geometry=pier]').waitFor()
  await page.locator('#stats').click()
  await page.locator('#sheet').waitFor()
  const clear=await page.evaluate(()=>{
    const msg=document.getElementById('notice'),sheet=document.getElementById('sheet')
    return getComputedStyle(msg).visibility==='visible'&&
      msg.getBoundingClientRect().bottom<sheet.getBoundingClientRect().top
  })
  assert.ok(clear,'The network state must remain readable with the station sheet open')
  const archive=await page.context().newPage()
  await archive.goto(url)
  await archive.waitForSelector('body[data-mode=follow][data-backend]')
  await archive.locator('#when').click()
  await archive.locator('#files button').nth(2).click()
  await archive.waitForSelector('body[data-mode=history]')
  const original=await inspect(archive)
  const edition=await archive.locator('body').getAttribute('data-edition')
  assert.equal(await archive.locator('#edition').textContent(),'10:40')
  await page.bringToFront()
  const deadline=Date.now()+1220000
  let last,first,state,previous,index=0
  do {
    if(last)await page.waitForFunction(t=>document.body.dataset.edition!==t,last,
      {timeout:Math.max(1000,deadline-Date.now()),polling:1000})
    await page.waitForFunction(()=>{
      const s=document.querySelector('#stage').dataset
      const r=document.querySelector('#list tr[data-id="tai_o"]').dataset
      return s.observation.startsWith([r.id,r.time,r.cm].join(':')+':')
        &&document.body.dataset.flight==='false'
    })
    previous=state
    state=await inspect(page)
    const snapshot=packet.snapshots.at(-1)
    last=snapshot.receivedAt
    assert.equal(await page.locator('body').getAttribute('data-edition'),last)
    assert.equal(state.mode,'follow')
    validate(snapshot.raw,state)
    index++
    console.log('All seven match',state.backend,state.stage.observation,state.stage.water)
    const base=join(evidence,'sample-'+index)
    writeFileSync(base+'.json',JSON.stringify({snapshot,state},null,2))
    await page.screenshot({path:base+'.png'})
    first??=state
  } while(first.time===state.time&&Date.now()<deadline)
  assert.notEqual(first.time,state.time)
  await archive.waitForFunction(()=>document.querySelector('#notice').textContent.includes('新观测已到'),null,{timeout:75000})
  assert.equal(await archive.locator('body').getAttribute('data-edition'),edition)
  assert.deepEqual((await inspect(archive)).rows,original.rows)
  assert.equal(await archive.locator('#compare').getAttribute('data-status'),'mismatch')
  await archive.screenshot({path:join(evidence,'archive.png')})
  await archive.close()
  await page.context().setOffline(true)
  await page.waitForSelector('#notice.alert')
  const offline=await inspect(page)
  assert.deepEqual(offline.rows,state.rows)
  assert.equal(offline.stage.water,state.stage.water)
  await page.screenshot({path:join(evidence,'offline.png')})
  await page.context().setOffline(false)
  await page.waitForSelector('#notice:not(.alert)')
  await page.locator('#prev').click()
  await page.waitForSelector('body[data-mode=review]')
  const pinned=await inspect(page)
  assert.deepEqual(pinned.rows,previous.rows)
  await page.locator('#when').click()
  await page.locator('#refresh').click()
  await page.waitForSelector('#refresh:enabled')
  assert.deepEqual((await inspect(page)).rows,pinned.rows)
  await page.locator('#latest').click()
  assert.deepEqual((await inspect(page)).rows,state.rows)
  console.log('Real updates, offline retention, recovery, pinned history and latest passed')
}
;(async()=>{
  const server=spawn(process.env.PYTHON||'python',['-u','server.py','--port','0','--no-open'],
    {cwd:dir,windowsHide:true,env:{...process.env,PYTHONUTF8:'1'},stdio:['ignore','pipe','inherit']})
  let browser
  try{
    const [line]=await once(server.stdout,'data',{signal:AbortSignal.timeout(30000)})
    const url=String(line).match(/http:\/\/127\.0\.0\.1:\d+\//)[0]
    browser=await chromium.launch({channel:'chrome'})
    const context=await browser.newContext({viewport:{width:1440,height:900},reducedMotion:'reduce'})
    const page=await context.newPage()
    const errors=[]
    context.on('page',tab=>tab.on('pageerror',e=>errors.push(e.message)))
    page.on('pageerror',e=>errors.push(e.message))
    await check(page,url)
    assert.deepEqual(errors,[])
  } finally {
    server.kill()
    await browser?.close()
  }
})().catch(e=>{console.error(e);process.exitCode=1})
