import fs from'node:fs';import path from'node:path';import{fileURLToPath,pathToFileURL}from'node:url';
const out=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),root=path.resolve(out,'../../../..');const{launch}=await import(pathToFileURL(path.join(root,'.agents/skills/pixelcore/scripts/harness.mjs')));const page=await launch({width:1280,height:900,rafCheck:false});const results={states:0,errors:[],longest:[]};
try{
 await page.goto(pathToFileURL(path.join(out,'preview.html')).href);
 await page.eval(`document.head.insertAdjacentHTML('beforeend','<style>body>*{visibility:hidden}#mock{visibility:visible;position:fixed;left:0;top:0;transform:none!important}#mock *{visibility:visible}.viewport{overflow:visible;max-height:none}</style>')`);
 for(const variant of ['dictionary','ledger'])for(const lang of ['ko','en'])for(const theme of ['light','dark'])for(const size of ['regular','minimum']){
  await page.eval(`setReview(${JSON.stringify({screen:'book',variant,lang,theme,size,state:'all'})})`);
  for(let i=0;i<30;i++){
   const check=await page.eval(`(()=>{choose(${i},false);const e=document.querySelector('#entry'),a=e.querySelector('.artifact img'),h=e.querySelector('.detail-name'),r=document.createRange();r.selectNodeContents(h);const image=a.getBoundingClientRect(),lines=[...r.getClientRects()],overlap=lines.some(t=>Math.min(t.right,image.right)>Math.max(t.left,image.left)+1&&Math.min(t.bottom,image.bottom)>Math.max(t.top,image.top)+1);return{index:${i},name:h.textContent,overlap,horizontal:e.scrollWidth>e.clientWidth+1,imageOutside:e.querySelector('.artifact').clientHeight<a.height}})()`);
   results.states++;if(check.overlap||check.horizontal||check.imageOutside)results.errors.push({variant,lang,theme,size,...check});
  }
  await page.eval(`choose(REVIEW_DATA.relics.findIndex(r=>r.id==='friday_13th_phantom'),false);document.querySelector('#entry').scrollTop=0`);
  const box=await page.eval(`({x:0,y:0,width:document.querySelector('#mock').offsetWidth,height:document.querySelector('#mock').offsetHeight})`);
  await page.shot(path.join(out,'renders',`book-largest-${variant}-${lang}-${theme}-${size}.png`),{clip:box});
 }
 // Preserve every privacy/permission sentence in the appropriate guide and wallpaper state.
 results.copy=[];
 for(const lang of ['ko','en']){
  await page.eval(`setReview({screen:'guide',state:'asking',lang:'${lang}'})`);
  results.copy.push(await page.eval(`(()=>{const text=document.querySelector('#mock').innerText;const keys=['guideTitle','guideIntro','guideSeesTitle','guideSeesFiles','guideSeesNames','guideNeverTitle','guideNeverContents','guideNeverNames','guideNeverNetwork','guideAskTitle','guideAskWhy','guideStep1','guideStep2','guideStep3','guideReopen','guideLaterNote','guideLaunchNote'];return{screen:'guide',lang:'${lang}',missing:keys.filter(k=>!text.includes(REVIEW_DATA.strings[k]['${lang}']))}})()`));
  await page.eval(`setReview({screen:'wallpaper',state:'restorable',lang:'${lang}'})`);
  results.copy.push(await page.eval(`(()=>{const text=document.querySelector('#mock').innerText;return{screen:'wallpaper',lang:'${lang}',missing:['wallpaperQuestion','wallpaperSyncNote','wallpaperEveryDisplay','wallpaperKeepsMatching','wallpaperRestorable','wallpaperKeep','wallpaperMatch'].filter(k=>!text.includes(REVIEW_DATA.strings[k]['${lang}']))}})()`));
 }
 results.browser={console:page.console,exceptions:page.errors,failed:page.failedRequests};
 fs.writeFileSync(path.join(out,'qa-catalog-layout.json'),JSON.stringify(results,null,2));console.log(JSON.stringify({states:results.states,errors:results.errors,copy:results.copy,browser:results.browser}));
 if(results.errors.length||results.copy.some(x=>x.missing.length))process.exitCode=1;
}finally{await page.close()}
