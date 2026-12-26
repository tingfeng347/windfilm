// End-to-end acceptance against the distributable file, with network disabled.
// --views also captures the 29 camera views on each GPU backend for visual inspection.
const {chromium}=require('playwright-core')
const assert=require('node:assert/strict')
const {join}=require('node:path')
const {readFileSync,mkdirSync}=require('node:fs')
const {pathToFileURL}=require('node:url')
const url=pathToFileURL(join(__dirname,'../out/chaochi/index.html')).href
const data=join(__dirname,'../twins/chaochi/data')
const files=require(join(data,'archive.json'))
const stations=require(join(data,'stations.json'))
const capture=process.argv.includes('--views')
const output=join(__dirname,'../build/chaochi/review')
const backends=process.argv.slice(2).filter(arg=>!arg.startsWith('--'))
if(!backends.length)backends.push('webgpu','webgl2','none')
mkdirSync(output,{recursive:true})

async function verify(browser,backend) {
  const flat=backend==='none', expected=flat?'table':backend
  const page=await browser.newPage({viewport:{width:1440,height:900},reducedMotion:'reduce',
    timezoneId:'America/New_York',offline:true,hasTouch:backend==='webgl2'})
  const errors=[]
  page.on('pageerror',e=>errors.push(e.message))
  page.on('console',m=>{if(m.type()==='error')errors.push(m.text().slice(0,250))})
  page.on('request',r=>{if(/^https?:/.test(r.url()))errors.push('network '+r.url())})
  const visit=url+'?backend='+backend
  page.setDefaultTimeout(12000)
  const $=selector=>page.locator(selector)
  const attr=(selector,name)=>$(selector).getAttribute('data-'+name)
  const text=selector=>$(selector).textContent()
  const key=k=>page.keyboard.press(k)
  const click=s=>$(s).click()
  const select=(id,v)=>$('#'+id).selectOption(v)
  const snap=async name=>{
    if(capture)await page.screenshot({path:join(output,backend+'-'+name+'.png')})
  }
  async function ready(){
    await page.waitForSelector('body[data-backend]',{timeout:45000})
    assert.equal(await attr('body','backend'),expected,errors.join('; '))
    assert.equal(await attr('body','mode'),'history')
    assert.equal(await text('#edition'),'10:40')
    assert.equal(await text('#counts'),'7站6有值5同刻1异时1缺测')
    assert.equal(await $('.marker:visible').count(),7)
    assert.equal(await $('#notice').isVisible(),false)
    await page.evaluate(()=>document.fonts.ready)
  }
  async function settled(id,index){
    await page.waitForFunction(([id,index])=>{
      const stage=document.querySelector('#stage').dataset,body=document.body.dataset
      return body.flight==='false'&&body.view===String(index)&&
        (!index||stage.station===id&&stage.geometry==='pier')
    },[id,index])
    await page.evaluate(()=>new Promise(done=>requestAnimationFrame(()=>requestAnimationFrame(done))))
  }
  async function markers(){
    const trouble=await page.evaluate(()=>{
      const boxes=[...document.querySelectorAll('.marker')].map(el=>el.getBoundingClientRect())
      const top=document.querySelector('header').getBoundingClientRect().bottom
      const bottom=document.querySelector('#compare').getBoundingClientRect().top
      return boxes.map((a,i)=>a.width<1||a.left<0||a.right>innerWidth||a.top<top||a.bottom>bottom||
        boxes.some((b,j)=>j!==i&&Math.min(a.right,b.right)>Math.max(a.left,b.left)+1&&
        Math.min(a.bottom,b.bottom)>Math.max(a.top,b.top)+1))
    })
    assert.ok(!trouble.some(Boolean),'marker visibility or overlap at '+JSON.stringify(page.viewportSize())+' '+trouble)
  }
  async function story(){
    if(flat)await key('Escape')
    const open=async selector=>{await $(selector).focus();await key('Enter')}
    if(!flat){
      await open('.marker[data-id=tai_o]')
      await settled('tai_o',1)
      await key('5')
      await settled('tai_o',4)
      assert.equal(await attr('#stage','water'),'3.40')
    }
    await open('#compare')
    const result=()=>$('#gauges [role=img]').getAttribute('aria-label')
    assert.equal(await attr('#compare','status'),'mismatch')
    assert.match(await result(),/10:35.*10:30.*暂不比较/)
    assert.match(await text('#caveat'),/大澳比鰂鱼涌早 5 分钟/)
    await snap('1040')
    await open('#align')
    assert.match(await result(),/10:30.*高 2 厘米/)
    assert.match(await $('#summary').inputValue(),/共同观测时刻 2025-09-24 10:30/)
    assert.equal(await text('#align'),'返回 10:40 档案')
    await snap('1030')
    await key('Enter')
    await key('ArrowRight')
    assert.equal(await text('#edition'),'10:41')
    assert.match(await result(),/10:35.*大澳高 5 厘米/)
    assert.match(await text('#caveat'),/迟到/)
    if(!flat)await page.waitForSelector('#stage[data-water="3.45"]')
    await open('#zoom')
    assert.match(await result(),/局部放大/)
    await snap('1041')
    await open('#to-handover')
    assert.equal(await page.evaluate(()=>document.activeElement.dataset.page),'handover')
    const summary=await $('#summary').inputValue()
    assert.match(summary,/不能据此推断/)
    assert.match(summary,/time=20250924-1041/)
    assert.match(summary,/time=20250924-1040/)
    const save=page.waitForEvent('download')
    await open('#download')
    const download=await save
    assert.equal(readFileSync(await download.path(),'utf8'),summary)
    await key('ArrowLeft')
    assert.doesNotMatch(await $('#summary').inputValue(),/10:41|3\.45|高 5 厘米/)
    assert.equal(await text('#caveat'),'')
    await open('#pages [data-page=detail]')
    assert.match(await text('#source-detail mark'),/大澳,2025-09-24,10:30,3\.40/)
    assert.doesNotMatch(await text('#source-detail'),/3\.45|10:41/)
    assert.ok(await $('.cc-point').count()>=2)
    await $('.cc-point').last().focus()
    await key('ArrowLeft')
    await key('Enter')
    assert.equal(await text('#edition'),'10:40')
    assert.match(await text('#current-reading'),/当前场景.*10:30/)
    assert.match(await text('#source-detail h3'),/所选记录.*10:25/)
    await snap('source')
    await open('#pages [data-page=pair]')
    await select('station-b','wag')
    assert.equal(await attr('#compare','status'),'missing')
    assert.match(await result(),/缺测/)
    assert.match(await text('#caveat'),/无法判断/)
    if(!flat){
      await settled('wag',4)
      assert.equal(await attr('#stage','water'),'')
    }
    await open('#pages [data-page=stations]')
    await open('#list tr[data-id=tai_o] th button')
    assert.equal(await attr('body','focus'),'tai_o')
    await open('#to-pair')
    assert.equal(await attr('#compare','status'),'mismatch')
    await key('Escape')
    await key('1')
    if(!flat)await settled('tai_o',0)
  }
  async function raw(){
    for(const [index,file] of files.entries()){
      await click('#when')
      await $('#files button').nth(index).click()
      assert.equal(await attr('body','edition'),file.version)
      const lines=readFileSync(join(data,file.file),'utf8').trim().split(/\r?\n/).slice(1)
      for(const line of lines){
        const [name,date,time,level]=line.split(',').map(c=>c.trim())
        const id=stations.find(s=>s.sourceName===name).id,tr='#list tr[data-id='+id+']'
        assert.equal(+(await attr(tr,'time')),Date.parse(date+'T'+time+':00+08:00'))
        assert.equal(await attr(tr,'cm'),isNaN(+level)?'':String(Math.round(100*level)))
      }
    }
    await click('#when')
    await $('#files button').nth(2).click()
    console.log(backend,'archive rows verified 49/49')
  }
  async function tour(){
    await markers()
    for(const {id} of stations) {
      await click('.marker[data-id='+id+']')
      for(let i=1;i<=4;i++){
        if(i>1)await key(String(i+1))
        await settled(id,i)
        assert.equal(await attr('#stage','water'),id==='wag'?'':(Number(await attr('#list tr[data-id='+id+']','cm'))/100).toFixed(2))
        assert.equal(await $('#dock [aria-pressed=true]').count(),1)
        if(i===4)assert.equal(await $('#badge').isVisible(),true)
        await snap(id+'-'+i)
      }
      await key('1')
      await settled(id,0)
    }
    console.log(backend,'camera tour 29/29')
    await key('3')
    await settled('wag',2)
    await click('#place-button')
    assert.equal(await $('#stations-menu button').count(),7)
    assert.equal(await $('#stations-menu :focus').getAttribute('data-id'),'wag')
    await key('Home')
    await key('Enter')
    await settled('qby',2)
    await key('PageDown')
    await settled('sp',2)
    await key('PageUp')
    await settled('qby',2)
    await key('1')
    await settled('qby',0)
    for(const [width,height] of [[1920,1080],[1280,720],[1024,768],[919,780],[834,390],[390,844],[360,740],[734,781],[320,568],[568,320]]){
      await page.setViewportSize({width,height})
      await settled('qby',0)
      await markers()
      const dock=await $('#dock').boundingBox()
      assert.equal(height-dock.y-dock.height,4)
      if(width===919)assert.ok(dock.width<360&&dock.height===58)
      if(width===390||width===834)await snap('layout-'+width)
      if(width<=734&&backend==='webgl2'){
        await $('.marker[data-id=tai_o]').tap()
        for(const index of [2,4]){
          await key(String(index+1))
          await settled('tai_o',index)
          const clash=await page.evaluate(()=>{
            const rects=[...document.querySelectorAll('#move,#badge,#compare,#transport,#place-button,#dock')]
              .map(el=>el.getBoundingClientRect()).filter(r=>r.width>0)
            return rects.some((r,i)=>rects.slice(i+1).some(b=>
              Math.min(r.right,b.right)>Math.max(r.left,b.left)+1&&Math.min(r.bottom,b.bottom)>Math.max(r.top,b.top)+1))
          })
          assert.equal(clash,false,'mobile controls overlap '+width+' '+index)
          const bottom=await $('#compare').boundingBox()
          assert.ok(Number(await $('#halo').getAttribute('cy'))<bottom.y-16,'visible waterline '+width)
        }
        await key('1')
        await settled('tai_o',0)
      }
    }
    await page.setViewportSize({width:1440,height:900})
  }
  async function glass(){
    // Inspect the uniforms actually submitted by each backend, not just
    // aria-pressed. A jump straight to the target must fail this check.
    await page.evaluate(gpu=>{
      const proto=gpu?GPUQueue.prototype:WebGL2RenderingContext.prototype
      const method=gpu?'writeBuffer':'bufferData',send=proto[method]
      window.slides=[]
      proto[method]=function(...args){
        const b=args[gpu?2:1]
        if(b instanceof Float32Array&&b.length===108)slides.push([b[92],b[96],b[86]])
        return send.apply(this,args)
      }
      window.restoreGlass=()=>{proto[method]=send}
    },backend==='webgpu')
    async function slide(start,end){
      // Both panels scale in. Measure their resting coordinates before tracking the drop.
      await $(start).evaluate(async el=>{
        const panel=el.closest('#preferences,.sheet')
        await Promise.all(panel.getAnimations().map(animation=>animation.finished))
      })
      const mid=async s=>{const r=await $(s).boundingBox();return r.x+r.width/2}
      const a=await mid(start),b=await mid(end)
      await page.evaluate(()=>slides.length=0)
      await click(end)
      await page.waitForFunction(b=>slides.some(([x,p,w])=>Math.abs(x-b)<1&&p<.01&&w>100),b)
      assert.ok(await page.evaluate(([a,b])=>slides.some(([x,p])=>x>a+2&&x<b-2&&p>.03),[a,b]))
    }
    await slide('[data-material="清透"]','[data-material="柔雾"]')
    await click('.pref-reset')
    await key('Escape')
    await click('#stats')
    await slide('[data-page=stations]','[data-page=about]')
    for(const p of ['handover','pair','detail','stations']){
      await click('[data-page='+p+']')
      assert.equal(await $('#sheet').evaluate(el=>getComputedStyle(el).backgroundImage),'none')
    }
    await key('Escape')
    await page.waitForFunction(()=>slides.at(-1)?.[2]===0)
    await page.evaluate(()=>restoreGlass())
  }
  async function appearance(){
    await click('#preferences-button')
    await click('[data-material="柔雾"]')
    assert.equal(await $('#pref-blur').inputValue(),'16')
    await $('#pref-transparency').press('Home')
    assert.equal(await $('#pref-transparency').inputValue(),'0')
    await $('#pref-transparency').press('End')
    await key('Escape')
    await page.reload({waitUntil:'load'})
    await ready()
    await click('#preferences-button')
    assert.equal(await $('#pref-transparency').inputValue(),'100')
    await click('.pref-reset')
    assert.equal(await $('#pref-transparency').inputValue(),'82')
    await page.emulateMedia({reducedMotion:'no-preference'})
    await page.waitForFunction(()=>!document.querySelector('.still-controls'))
    await snap('settings')
    await glass()
    const tab=async n=>$('#dock button').nth(n).boundingBox()
    const a=await tab(0),b=await tab(2),y=a.y+a.height/2
    await page.mouse.move(a.x+a.width/2,y)
    await page.mouse.down()
    await page.mouse.move(b.x+b.width/2,y,{steps:16})
    await page.mouse.up()
    await page.waitForFunction(()=>document.body.dataset.flight==='true')
    await settled('tai_o',2)
    const mark=()=>$('#halo').getAttribute('cy')
    const before=await mark()
    await page.keyboard.down('w')
    await page.waitForTimeout(380)
    await page.keyboard.up('w')
    assert.notEqual(await mark(),before,'W moves along the pier')
    await key('4')
    await page.waitForFunction(()=>document.body.dataset.flight==='true')
    await page.waitForTimeout(170)
    await key('1')
    await page.waitForTimeout(140)
    await key('5')
    await settled('tai_o',4)
    assert.equal(await attr('#stage','water'),'3.40')
    await click('#preferences-button')
    await click('input[name="ambience"]')
    await key('Escape')
    await page.emulateMedia({reducedMotion:'reduce'})
    if(backend==='webgl2'){
      await page.evaluate(()=>document.querySelector('#stage').getContext('webgl2').getExtension('WEBGL_lose_context').loseContext())
      await page.waitForSelector('body.table-only #sheet')
      assert.equal(await $('#list tr').count(),7)
      await click('#retry')
      await page.waitForSelector('body.render')
    }
  }
  try{
    await page.goto(visit,{waitUntil:'load'})
    await ready()
    await snap('overview')
    await story()
    await raw()
    if(!flat){
      await tour()
      await appearance()
      await page.goto(visit+'&site=tai_o&view=gauge&archive=1041')
      await settled('tai_o',4)
      assert.equal(await text('#edition'),'10:41')
      assert.equal(await attr('#stage','water'),'3.45')
      await page.goto(visit+'&site=unknown&view=walk&archive=2345&water=0')
      await ready()
      await settled('tai_o',0)
    }
    assert.deepEqual(errors,[])
    console.log(backend,'passed offline, keyboard, timing, sources, download, UI')
  }catch(e){
    console.log(backend,errors)
    await page.screenshot({path:join(output,backend+'-failed.png')}).catch(()=>{})
    throw e
  }finally{await page.close()}
}
;(async()=>{
  const browser=await chromium.launch({channel:'chrome'})
  try{for(const mode of backends)await verify(browser,mode)}
  finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
