// Compare rendered opaque art pixels with the native PNG at normal and Retina scale.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
const out=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),root=path.resolve(out,'../../../..');
const skill=path.join(root,'.agents/skills/pixelcore/scripts');
const {launch}=await import(pathToFileURL(path.join(skill,'harness.mjs')));
const {decodePNG}=await import(pathToFileURL(path.join(skill,'lib/png.mjs')));
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'village-pixel-check-'));
const page=await launch({width:1280,height:1000,rafCheck:false}),report={checks:[],errors:[]};
try {
 await page.goto(pathToFileURL(path.join(out,'preview.html')).href);
 await page.eval(`document.head.insertAdjacentHTML('beforeend','<style>body>*{visibility:hidden}#mock{visibility:visible;position:fixed;left:0;top:0;transform:none!important}#mock *{visibility:visible}.viewport{overflow:visible;max-height:none}</style>')`);
 for(const dpr of [1,2])for(const variant of ['dictionary','ledger'])for(const theme of ['light','dark']){
  await page.send('Emulation.setDeviceMetricsOverride',{width:1280,height:1000,deviceScaleFactor:dpr,mobile:false});
  await page.eval(`setReview(${JSON.stringify({screen:'book',state:'partial',variant,theme,lang:'ko',size:'regular',zoom:'1'})})`);
  await page.eval(`Promise.all([...document.querySelectorAll('#mock img')].map(i=>i.decode()))`);
  const images=await page.eval(`Array.from(document.querySelectorAll('#mock img'),i=>{const r=i.getBoundingClientRect(),clip={left:r.left,top:r.top,right:r.right,bottom:r.bottom};for(let p=i.parentElement;p;p=p.parentElement){if(/auto|scroll|hidden/.test(getComputedStyle(p).overflow)){const a=p.getBoundingClientRect();clip.left=Math.max(clip.left,a.left);clip.top=Math.max(clip.top,a.top);clip.right=Math.min(clip.right,a.right);clip.bottom=Math.min(clip.bottom,a.bottom)}}return {src:i.src,x:r.x,y:r.y,w:r.width,h:r.height,clip}})`);
  const file=path.join(tmp,'frame.png');
  await page.shot(file,{clip:{x:0,y:0,width:880,height:660}});
  const frame=decodePNG(fs.readFileSync(file));let compared=0,mismatches=0;const differences=[];
  for(const image of images){
   const source=decodePNG(fs.readFileSync(fileURLToPath(image.src)));
   const scale=image.w/source.width*dpr;
   if(!Number.isInteger(scale)||scale!==image.h/source.height*dpr)throw Error('noninteger art scale');
   let imageMismatches=0;
   for(let y=0;y<source.height;y++)for(let x=0;x<source.width;x++){
    const si=(y*source.width+x)*4;if(source.data[si+3]!==255)continue;
    for(let dy=0;dy<scale;dy++)for(let dx=0;dx<scale;dx++){
     const fx=image.x*dpr+x*scale+dx,fy=image.y*dpr+y*scale+dy;
     // Pixels beyond a scroll viewport are intentionally not on screen.
     if(fx<image.clip.left*dpr||fx>=image.clip.right*dpr||fy<image.clip.top*dpr||fy>=image.clip.bottom*dpr)continue;
     const fi=(fy*frame.width+fx)*4;compared++;
     if([0,1,2].some(c=>frame.data[fi+c]!==source.data[si+c])){mismatches++;imageMismatches++;}
    }
   }
   if(imageMismatches)differences.push({src:path.basename(image.src),mismatches:imageMismatches});
  }
  const result={dpr,variant,theme,images:images.length,compared,mismatches,differences,pass:mismatches===0};
  report.checks.push(result);if(!result.pass)report.errors.push(result);
 }
 fs.writeFileSync(path.join(out,'qa-pixel-scaling.json'),JSON.stringify(report,null,2));
 console.log(JSON.stringify(report));if(report.errors.length)process.exitCode=1;
}finally{await page.close();fs.rmSync(tmp,{recursive:true,force:true})}
