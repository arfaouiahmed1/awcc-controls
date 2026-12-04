const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
function core(){
  const file=__dirname+'/../plugin/runtime/State.js';
  assert.ok(fs.existsSync(file),'reliable refresh coordinator missing');
  const c=vm.createContext({}); vm.runInContext(fs.readFileSync(file,'utf8'),c);return c;
}
function data(mode='Balanced',stamp=1000){return {mode,turbo_mode:'efficient',mode_sampled_at_ms:stamp,sampled_at_ms:stamp,prev_mode:'Quiet',sensors:{sampled_at_ms:stamp,valid:{cpu_temp:true},cpu_temp:55},cpu_power_w:0};}
function fresh(c,s,mode='Balanced',now=1000){c.poll(s,true);c.finish(s,0,JSON.stringify(data(mode,now)),now);}
test('Full dispatch authorizes across verified modes after fresh pre-action read-back',()=>{
 const c=core();
 for(const mode of ['Battery Saver','Quiet','Balanced','Performance','Custom','G-Mode']){
  const s=c.create();fresh(c,s,mode);c.request(s,'turbo','full',2000);
  assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data(mode,2000)),2000)),['turbo','full'],mode+' authorizes Full');
 }
});
test('routine reads keep display and action availability stable over 90 seconds',()=>{
 const c=core(),s=c.create(); fresh(c,s);
 for(let now=2000;now<=91000;now+=1000){
  if((now-1000)%30000===0){c.poll(s,false);assert.equal(s.display.mode,'Balanced');c.finish(s,0,JSON.stringify(data('Balanced',now)),now);}
  assert.equal(c.stale(s,now),false);assert.equal(s.display.mode,'Balanced');assert.equal(s.pending,false);
 }
});
test('failed reads retain last confirmed display, are stale, and never write queued intent',()=>{
 const c=core(),s=c.create();fresh(c,s);c.request(s,'mode','quiet',2000);
 c.finish(s,1,'failed',2100);assert.equal(s.display.mode,'Balanced');assert.equal(s.healthy,false);assert.equal(s.queued,null);assert.equal(s.busy,false);
 assert.equal(c.stale(s,2100),true);
});
test('identity-only refresh preserves full telemetry and unchanged display identity object',()=>{
 const c=core(),s=c.create();fresh(c,s);const display=s.display;c.poll(s,false);
 c.finish(s,0,JSON.stringify({mode:'Balanced',turbo_mode:'efficient',mode_sampled_at_ms:2000}),2000);
 assert.equal(s.display,display);assert.equal(s.telemetry.cpu_power_w,0);assert.equal(s.telemetry.sensors.cpu_temp,55);
});
test('rapid forward/reverse requests coalesce, writes serialize and always read back',()=>{
 const c=core(),s=c.create();fresh(c,s);
 assert.deepEqual(Array.from(c.request(s,'cycle',1,2000)),['mode-json']);
 c.request(s,'cycle',1,2000);c.request(s,'cycle',-1,2000);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('Balanced',2000)),2000)),['set','performance']);
 assert.equal(c.poll(s,true),null);c.request(s,'mode','quiet',2001);c.request(s,'mode','battery',2002);
 assert.deepEqual(Array.from(c.finish(s,0,'ok',2003)),['json']);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('Performance',2004)),2004)),['set','battery']);
});
test('cycles wrap both ways, exclude G-Mode, and special modes restore verified previous preset',()=>{
 const c=core();
 for(const [mode,direction,target] of [['Performance',1,'battery'],['Battery Saver',-1,'performance'],['G-Mode',1,'quiet'],['Custom',-1,'quiet']]){
 const s=c.create();fresh(c,s,mode);c.request(s,'cycle',direction,2000);assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data(mode,2000)),2000)),['set',target]);
 }
 const s=c.create();fresh(c,s,'Custom');c.request(s,'cycle',1,2000);const unknown=data('Custom',2000);unknown.prev_mode=null;
 assert.equal(c.finish(s,0,JSON.stringify(unknown),2000),null);assert.match(s.error,/normal preset/i);
});
test('failed mutation or mismatched read-back drops pending writes, without retry',()=>{
 const c=core(),s=c.create();fresh(c,s);c.request(s,'mode','quiet',2000);c.finish(s,0,JSON.stringify(data('Balanced',2000)),2000);
 c.request(s,'mode','battery',2000);assert.deepEqual(Array.from(c.finish(s,1,'partial',2000)),['json']);
 assert.equal(c.finish(s,0,JSON.stringify(data('Custom',2001)),2001),null);assert.equal(s.queued,null);assert.match(s.error,/failed/i);
});
test('a new explicit request can recover during a background read after an action failure',()=>{
 const c=core(),s=c.create();fresh(c,s);c.request(s,'mode','quiet',2000);c.finish(s,0,JSON.stringify(data('Balanced',2000)),2000);
 c.finish(s,1,'failed',2000);c.finish(s,0,JSON.stringify(data('Balanced',2001)),2001);
 c.poll(s,false);c.request(s,'mode','quiet',2002);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('Balanced',2003)),2003)),['set','quiet']);
});
test('canceling queued cycle directions issues no write and does not reset manual policy',()=>{
 const c=core(),s=c.create();fresh(c,s);c.request(s,'cycle',1,2000);c.request(s,'cycle',-1,2000);
 assert.equal(c.finish(s,0,JSON.stringify(data('Balanced',2000)),2000),null);assert.equal(s.pending,false);
});
test('special-mode restore consumes one press and keeps later presses in order',()=>{
 const c=core();
 const cases=[['G-Mode',[1],'quiet'],['G-Mode',[1,1],'balanced'],['G-Mode',[1,1,1],'performance'],['G-Mode',[-1],'quiet'],['G-Mode',[-1,-1],'battery'],['Custom',[1,1],'balanced'],['Custom',[-1,-1],'battery']];
 for(const [mode,presses,target] of cases){
  const s=c.create();fresh(c,s,mode);
  for(const step of presses)c.request(s,'cycle',step,2000);
  assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data(mode,2000)),2000)),['set',target],mode+' '+presses.join(','));
 }
});
test('special-mode cycle result does not depend on when a second press arrives',()=>{
 const c=core();
 let s=c.create();fresh(c,s,'G-Mode');c.request(s,'cycle',1,2000);c.request(s,'cycle',1,2000);
 const queued=Array.from(c.finish(s,0,JSON.stringify(data('G-Mode',2000)),2000));
 s=c.create();fresh(c,s,'G-Mode');c.request(s,'cycle',1,2000);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('G-Mode',2000)),2000)),['set','quiet']);
 assert.deepEqual(Array.from(c.finish(s,0,'ok',2000)),['json']);
 c.request(s,'cycle',1,2001);
 const later=Array.from(c.finish(s,0,JSON.stringify(data('Quiet',2001)),2001));
 assert.deepEqual(later,['set','balanced']);assert.deepEqual(queued,later);
});
test('normal-mode burst still coalesces into one write with the net target',()=>{
 const c=core(),s=c.create();fresh(c,s,'Balanced');
 c.request(s,'cycle',1,2000);c.request(s,'cycle',-1,2000);c.request(s,'cycle',1,2000);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('Balanced',2000)),2000)),['set','performance']);
});
test('rapid cycle bursts keep one bounded intent rather than a growing queue',()=>{
 const c=core(),s=c.create();fresh(c,s);for(let i=0;i<50;i++)c.request(s,'cycle',1,2000);
 assert.ok(Math.abs(s.queued.steps)<=3,'queued steps must stay bounded');
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('Balanced',2000)),2000)),['set','battery']);
});
test('rapid cycle bursts from a special mode restore the previous preset then apply remaining steps',()=>{
 const c=core();
 for(const [mode,direction,presses,target] of [['G-Mode',1,1,'quiet'],['G-Mode',1,2,'balanced'],['G-Mode',-1,2,'battery'],['Custom',-1,1,'quiet'],['Custom',1,3,'performance']]){
  const s=c.create();fresh(c,s,mode);
  for(let press=0;press<presses;press++)c.request(s,'cycle',direction,2000);
  assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data(mode,2000)),2000)),['set',target],mode+' '+direction+'x'+presses);
 }
});
test('canceling a cycle burst in a special mode keeps the special mode',()=>{
 const c=core(),s=c.create();fresh(c,s,'G-Mode');
 c.request(s,'cycle',1,2000);c.request(s,'cycle',-1,2001);
 assert.equal(c.finish(s,0,JSON.stringify(data('G-Mode',2002)),2002),null);
 assert.equal(s.pending,false);assert.equal(s.queued,null);assert.equal(s.display.mode,'G-Mode');
});
