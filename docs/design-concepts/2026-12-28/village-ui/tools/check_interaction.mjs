import fs from 'node:fs';import path from 'node:path';import{fileURLToPath,pathToFileURL}from'node:url';
const out=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),root=path.resolve(out,'../../../..');
const{launch}=await import(pathToFileURL(path.join(root,'.agents/skills/pixelcore/scripts/harness.mjs')));
const page=await launch({width:1280,height:1000,rafCheck:false}),report={checks:[],errors:[]};
function check(name,pass,detail){report.checks.push({name,pass,detail});if(!pass)report.errors.push(name)}
async function snap(name){let r=await page.eval(`(()=>{const r=document.querySelector('#mock').getBoundingClientRect();return {x:0,y:0,width:r.width,height:r.height}})()`);await page.shot(path.join(out,'renders',name+'.png'),{clip:r})}
try{
 await page.goto(pathToFileURL(path.join(out,'preview.html')).href);
 for(const width of [1920,1280,1000]){
  await page.setViewport(width,1100);await page.eval(`new Promise(resolve=>requestAnimationFrame(()=>{scale();resolve()}))`);
  const positions=await page.eval(`Array.from(document.querySelectorAll('#mock img,.sign-samples img'),i=>{const r=i.getBoundingClientRect();return {x:r.x,y:r.y,w:r.width,h:r.height}})`);
  check(`normal-page-integer-art-${width}`,positions.every(r=>Object.values(r).every(Number.isInteger)),positions.filter(r=>!Object.values(r).every(Number.isInteger)));
 }
 await page.setViewport(1280,1000);
 await page.eval(`document.head.insertAdjacentHTML('beforeend','<style>body>*{visibility:hidden}#mock{visibility:visible;position:fixed;left:0;top:0;transform:none!important}#mock *{visibility:visible}.viewport{overflow:visible;max-height:none}</style>')`);
 for(const variant of ['dictionary','ledger'])for(const size of ['regular','minimum']){
  await page.eval(`setReview(${JSON.stringify({screen:'book',variant,size,state:'partial',theme:'light',lang:'ko'})})`);
  await page.eval(`Promise.all([...document.querySelectorAll('#mock img')].map(i=>i.decode()))`);
  const coords=await page.eval(`Array.from(document.querySelectorAll('#mock img'),i=>{const r=i.getBoundingClientRect();return {src:i.getAttribute('src'),x:r.x,y:r.y,w:r.width,h:r.height,sx:r.width/i.naturalWidth,sy:r.height/i.naturalHeight}})`);
  check(`integer-art-${variant}-${size}`,coords.every(r=>[r.x,r.y,r.w,r.h,r.sx,r.sy].every(Number.isInteger)),coords.filter(r=>![r.x,r.y,r.w,r.h,r.sx,r.sy].every(Number.isInteger)));
 }
 await page.eval(`setReview({screen:'book',variant:'dictionary',size:'regular',state:'all'});`);
 check('all-opens-first-found',await page.eval(`document.querySelector('.slot[aria-checked=true]').dataset.index==='0'`));
 await page.eval(`setReview({state:'partial'});`);
 check('new-opens-first-new',await page.eval(`document.querySelector('.slot[aria-checked=true]').dataset.index==='8'`));
 await snap('book-interaction-idle');
 const target=await page.eval(`(()=>{const r=document.querySelector('.slot[data-index="10"]').getBoundingClientRect();return{x:r.x+r.width/2,y:r.y+r.height/2}})()`);
 await page.mouse('move',target.x,target.y);await snap('book-interaction-hover');
 await page.mouse('down',target.x,target.y);await snap('book-interaction-press');await page.mouse('up',target.x,target.y);
 check('mouse-selects',await page.eval(`document.querySelector('.slot[aria-checked=true]').dataset.index==='10'`));
 await page.eval(`document.querySelector('.slot[aria-checked=true]').focus()`);await page.key('ArrowDown');
 check('down-follows-column',await page.eval(`document.activeElement.dataset.index==='17'`));await page.key('ArrowUp');
 check('up-returns-column',await page.eval(`document.activeElement.dataset.index==='10'`));
 await page.key('ArrowLeft');await snap('book-interaction-keyboard');
 check('new-persists-after-selection',await page.eval(`document.querySelectorAll('.new-mark').length===2`));
 await page.eval(`setReview({state:'empty'})`);
 const ax=await page.send('Accessibility.getFullAXTree');
 const leaking=ax.nodes.filter(n=>!n.ignored&&n.name?.value&&/고대의 두루마리|Ancient Scroll|월요일의 머그컵|Monday Mug|발견 조건|condition/i.test(n.name.value));
 check('empty-accessibility-no-relic-identities',leaking.length===0,leaking.map(n=>n.name.value));
 await page.eval(`setReview({state:'unknown'})`);let entry=await page.eval(`document.querySelector('#entry').innerText`);
 check('unknown-only-question-and-grade',entry.replace(/\s/g,'')==='??????일반',entry);
 await page.eval(`setReview({screen:'guide',state:'delay',lang:'en',theme:'dark'})`);await snap('guide-disabled-en-dark');
 check('delay-button-disabled',await page.eval(`document.querySelector('#mock .actions button').disabled`));
 await page.eval(`setReview({screen:'settings',state:'stopped',lang:'en',theme:'dark'});document.querySelector('.settings').scrollTop=10000`);await snap('settings-stopped-bottom-en-dark');
 await page.eval(`setReview({screen:'book',state:'story',variant:'dictionary',lang:'en',theme:'dark',size:'minimum'});document.querySelector('#entry').scrollTop=10000`);await snap('book-minimum-story-bottom-en-dark');
 check('story-end-reachable',await page.eval(`(()=>{const e=document.querySelector('#entry');return Math.abs(e.scrollHeight-e.scrollTop-e.clientHeight)<=1})()`));
 await page.eval(`setReview({screen:'book',state:'partial',lang:'ko',theme:'light',size:'regular'});`);
 // DeviceScaleFactor 2 is simulated separately in capture_review; this sheet shows exact 2x art crops.
 await page.send('Emulation.setDeviceMetricsOverride',{width:1800,height:1400,deviceScaleFactor:1,mobile:false});
 await page.eval(`document.querySelector('#mock').style.setProperty('zoom','2')`);await snap('book-2x-ko-light');
 report.console=page.console;report.exceptions=page.errors;report.failedRequests=page.failedRequests;
 check('browser-clean',page.errors.length===0&&page.failedRequests.length===0&&page.console.every(x=>x.type!=='error'));
 fs.writeFileSync(path.join(out,'qa-interaction.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));
 if(report.errors.length)process.exitCode=1;
}finally{await page.close()}
