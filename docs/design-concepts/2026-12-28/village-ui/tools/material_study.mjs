// Rebuild the separate material reference with the installed pixelcore skill. The engine stays in /tmp.
import fs from 'node:fs';import os from 'node:os';import path from 'node:path';import{execFileSync}from'node:child_process';import{fileURLToPath}from'node:url';
const out=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),root=path.resolve(out,'../../../..'),skill=path.join(root,'.agents/skills/pixelcore');
const work=fs.mkdtempSync(path.join(os.tmpdir(),'tucktown-ui-material-'));
const run=(script,args=[],cwd=work)=>execFileSync(process.execPath,[path.join(skill,'scripts',script+'.mjs'),...args],{cwd,stdio:'inherit',env:{...process.env,PX_PORT:'8389'}});
try{
 run('new-project',[work,'--kind','ui','--size','440x300','--force']);
 let js=fs.readFileSync(path.join(work,'main.js'),'utf8'),a=js.indexOf('  drawUi(ui) {'),b=js.indexOf('\n  enter()',a);
 fs.writeFileSync(path.join(work,'main.js'),js.slice(0,a)+'  drawUi(ui) {},'+js.slice(b));
 fs.copyFileSync(path.join(out,'DECISIONS.md'),path.join(work,'DECISIONS.md'));
 for(const time of ['day','night']){
  run('refkit',['plan','--brief',path.join(out,'material-study',`brief-${time}.json`),'--out','plan.json']);
  run('refkit',['plan-check','plan.json']);
  fs.copyFileSync(path.join(work,'plan.json'),path.join(out,'material-study',`plan-${time}.json`));
  run('shot',['index.html','--out',path.join(out,'renders',`material-${time}.png`),'--view','final,prelut,albedo,normal,light,occluder','--scale','2','--strict']);
 }
 // A second render of the same still verifies deterministic pixels without trusting a clock.
 run('shot',['index.html','--out',path.join(work,'night-again.png'),'--scale','2','--strict']);
 const firstBytes=fs.readFileSync(path.join(out,'renders','material-night.png')),repeatBytes=fs.readFileSync(path.join(work,'night-again.png'));
 if(!firstBytes.equals(repeatBytes))throw Error('Material capture is not byte-identical');
 console.log('Material reference: day/night strict PASS; night repeat byte-identical. Work: '+work);
}finally{try{run('serve',['--stop','--port','8389'])}catch{}}
