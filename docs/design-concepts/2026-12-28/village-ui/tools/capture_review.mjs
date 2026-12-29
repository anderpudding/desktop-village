// Review-only capture and checks. Uses the locally installed pixelcore Chrome harness.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
const out=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const root=path.resolve(out,'../../../..');
const {launch}=await import(pathToFileURL(path.join(root,'.agents/skills/pixelcore/scripts/harness.mjs')));
const page=await launch({width:1280,height:1000,rafCheck:false});
const log={states:[],errors:[],keyboard:{},privacy:{},offline:true};
try{
 await page.goto(pathToFileURL(path.join(out,'preview.html')).href);
 await page.eval(`document.head.insertAdjacentHTML('beforeend','<style id="capture-style">body{background:#ddd}body>*{visibility:hidden}#mock{visibility:visible;position:fixed;left:0;top:0;transform:none!important}#mock *{visibility:visible}.viewport{overflow:visible;max-height:none}#scaleWrap{width:auto!important;height:auto!important}</style>')`);
 const modes={book:['partial','empty','all','unknown','story'],menu:['normal','studying','paused'],guide:['asking','updates','allowed','paused','delay'],wallpaper:['restorable','byhand','restore'],settings:['normal','stopped','paused']};
 const targets=process.argv.includes('--quick')?[{screen:'book',variant:'dictionary',lang:'ko',theme:'light',state:'partial'},{screen:'book',variant:'ledger',lang:'en',theme:'dark',state:'story'},{screen:'guide',lang:'en',theme:'light',state:'updates'},{screen:'menu',lang:'en',theme:'dark',state:'studying'},{screen:'wallpaper',lang:'en',theme:'light',state:'byhand'},{screen:'settings',lang:'en',theme:'dark',state:'stopped'}]:Object.entries(modes).flatMap(([screen,states])=>(screen==='book'?['dictionary','ledger']:['dictionary']).flatMap(variant=>['ko','en'].flatMap(lang=>['light','dark'].flatMap(theme=>states.map(state=>({screen,variant,lang,theme,state}))))));
 for(const opts of targets){
  await page.eval(`setReview(${JSON.stringify({...opts,zoom:'1',size:'regular'})})`);
  await page.eval(`Promise.all([...document.querySelectorAll('#mock img')].map(i=>i.decode().catch(()=>{})))`);
  const check=await page.eval(`(()=>{const m=document.querySelector('#mock'),r=m.getBoundingClientRect();return {width:r.width,height:r.height,images:[...m.querySelectorAll('img')].filter(i=>!i.complete||!i.naturalWidth).map(i=>i.src),horizontalOverflow:[...m.querySelectorAll('.page,.letter,.status,.settings')].filter(x=>x.scrollWidth>x.clientWidth+1).map(x=>x.className),indexScroll:m.querySelector('.index-groups')?{height:m.querySelector('.index-groups').clientHeight,scroll:m.querySelector('.index-groups').scrollHeight}:null,entryScroll:m.querySelector('#entry')?{height:m.querySelector('#entry').clientHeight,scroll:m.querySelector('#entry').scrollHeight}:null}})()`);
  if(check.images.length||check.horizontalOverflow.length)log.errors.push({opts,check});
  const name=[opts.screen,...opts.screen==='book'?[opts.variant]:[],opts.state,opts.lang,opts.theme].join('-');
  await page.shot(path.join(out,'renders',name+'.png'),{clip:{x:0,y:0,width:check.width,height:Math.min(check.height,1000)}});
  log.states.push({name,...check});
 }
 await page.eval(`setReview({screen:'book',state:'unknown',lang:'ko',theme:'light',variant:'dictionary'})`);
 log.privacy.unknown=await page.eval(`({text:document.querySelector('#entry').innerText,images:document.querySelector('#entry').querySelectorAll('img').length,label:document.querySelector('.slot[aria-checked=true]').getAttribute('aria-label')})`);
 await page.eval(`setReview({screen:'book',state:'empty'})`);
 log.privacy.empty=await page.eval(`({images:document.querySelector('.book').querySelectorAll('img').length,labels:[...document.querySelectorAll('.slot')].map(x=>x.getAttribute('aria-label'))})`);
 await page.eval(`setReview({screen:'book',state:'partial'});document.querySelector('.slot[aria-checked=true]').focus()`);
 log.keyboard.before=await page.eval(`document.activeElement.dataset.index`);
 await page.key('ArrowRight');
 log.keyboard.after=await page.eval(`({active:document.activeElement.dataset.index,selected:document.querySelector('.slot[aria-checked=true]').dataset.index})`);
 await page.eval(`setReview({screen:'book',state:'story',lang:'en',variant:'dictionary',size:'minimum'})`);
 log.minimum=await page.eval(`({w:document.querySelector('#mock').offsetWidth,h:document.querySelector('#mock').offsetHeight,entryScroll:document.querySelector('#entry').scrollHeight,entryHeight:document.querySelector('#entry').clientHeight})`);
 await page.shot(path.join(out,'renders','book-minimum-en-story.png'),{clip:{x:0,y:0,width:800,height:600}});
 await page.send('Emulation.setDeviceMetricsOverride',{width:1280,height:1000,deviceScaleFactor:2,mobile:false});
 await page.eval(`setReview({screen:'book',state:'partial',lang:'ko',theme:'dark',size:'regular'})`);
 await page.shot(path.join(out,'renders','book-retina-ko-dark.png'),{clip:{x:0,y:0,width:880,height:660}});
 log.retina={css:[880,660],deviceScaleFactor:2};
 log.browser={console:page.console,exceptions:page.errors,failed:page.failedRequests};
 fs.writeFileSync(path.join(out,process.argv.includes('--quick')?'qa-quick.json':'qa-browser.json'),JSON.stringify(log,null,2));
 console.log(JSON.stringify({captures:log.states.length,errors:log.errors.length,privacy:log.privacy.unknown,keyboard:log.keyboard,minimum:log.minimum}));
}finally{await page.close()}
