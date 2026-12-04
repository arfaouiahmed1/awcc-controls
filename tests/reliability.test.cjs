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
 c.finish(s,1,'failed',2100);assert.equal(s.display.mode,'Balanced');assert.equal(s.healthy,false);assert.equal(s.queue.length,0);assert.equal(s.busy,false);
 assert.equal(c.stale(s,2100),true);
});
test('identity-only refresh preserves full telemetry and unchanged display identity object',()=>{
 const c=core(),s=c.create();fresh(c,s);const display=s.display;c.poll(s,false);
 c.finish(s,0,JSON.stringify({mode:'Balanced',turbo_mode:'efficient',mode_sampled_at_ms:2000}),2000);
 assert.equal(s.display,display);assert.equal(s.telemetry.cpu_power_w,0);assert.equal(s.telemetry.sensors.cpu_temp,55);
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
 assert.equal(c.finish(s,0,JSON.stringify(data('Custom',2001)),2001),null);assert.equal(s.queue.length,0);assert.match(s.error,/failed/i);
});
test('a new explicit request can recover during a background read after an action failure',()=>{
 const c=core(),s=c.create();fresh(c,s);c.request(s,'mode','quiet',2000);c.finish(s,0,JSON.stringify(data('Balanced',2000)),2000);
 c.finish(s,1,'failed',2000);c.finish(s,0,JSON.stringify(data('Balanced',2001)),2001);
 c.poll(s,false);c.request(s,'mode','quiet',2002);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('Balanced',2003)),2003)),['set','quiet']);
});
// Drive a verified FIFO: each 'set' is acknowledged and read back as the target it asked for.
function drain(c,s,first,start=2000){
 const writes=[];let next=first,now=start,mode=null;
 while(next){
  if(next[0]==='set'||next[0]==='turbo'||next[0]==='fan-boost'){writes.push(Array.from(next));if(next[0]==='set')mode={battery:'Battery Saver',quiet:'Quiet',balanced:'Balanced',performance:'Performance'}[next[1]];next=c.finish(s,0,'ok',++now);}
  else next=c.finish(s,0,JSON.stringify(data(mode??s.display.mode,++now)),now);
 }
 return writes;
}
test('rapid presses apply in order, one verified write per press',()=>{
 const c=core(),s=c.create();fresh(c,s,'Balanced');
 const first=c.request(s,'cycle',1,2000);c.request(s,'cycle',1,2000);c.request(s,'cycle',-1,2000);
 assert.deepEqual(drain(c,s,first),[['set','performance'],['set','battery'],['set','performance']]);
 assert.equal(s.pending,false);assert.equal(s.queue.length,0);
});
test('a fourth queued press is rejected and flagged, earlier presses still apply',()=>{
 const c=core(),s=c.create();fresh(c,s,'Quiet');
 const first=c.request(s,'cycle',1,2000);
 for(let i=0;i<2;i++){assert.equal(c.request(s,'cycle',1,2000),null);assert.equal(s.rejected,false);}
 assert.equal(c.request(s,'cycle',1,2000),null);assert.equal(s.rejected,true);assert.equal(s.queue.length,3);
 assert.deepEqual(drain(c,s,first),[['set','balanced'],['set','performance'],['set','battery']]);
});
test('a press while a write is in flight queues behind it',()=>{
 const c=core(),s=c.create();fresh(c,s,'Balanced');
 const first=c.request(s,'cycle',1,2000);
 const set=c.finish(s,0,JSON.stringify(data('Balanced',2001)),2001);assert.deepEqual(Array.from(set),['set','performance']);
 assert.equal(c.request(s,'cycle',1,2002),null);
 assert.deepEqual(Array.from(c.project(s)),['Performance','Battery Saver']);
 assert.deepEqual(Array.from(c.finish(s,0,'ok',2003)),['json']);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('Performance',2004)),2004)),['set','battery']);
});
test('special modes: first press restores the previous preset, later presses step from it',()=>{
 const c=core();
 for(const [mode,presses,expected] of [['G-Mode',[1,1],['quiet','balanced']],['G-Mode',[-1,-1],['quiet','battery']],['Custom',[1,1,1],['quiet','balanced','performance']]]){
  const s=c.create();fresh(c,s,mode);let first=null;
  for(const p of presses){const r=c.request(s,'cycle',p,2000);first=first||r;}
  assert.deepEqual(drain(c,s,first).map(w=>w[1]),expected,mode+' '+presses);
 }
});
test('opposite presses are not cancelled: both apply',()=>{
 const c=core(),s=c.create();fresh(c,s,'G-Mode');
 const first=c.request(s,'cycle',1,2000);c.request(s,'cycle',-1,2000);
 assert.deepEqual(drain(c,s,first).map(w=>w[1]),['quiet','battery']);
});
test('a read-back mismatch on step two drops step three',()=>{
 const c=core(),s=c.create();fresh(c,s,'Balanced');
 const first=c.request(s,'cycle',1,2000);c.request(s,'cycle',1,2000);c.request(s,'cycle',1,2000);
 c.finish(s,0,JSON.stringify(data('Balanced',2001)),2001);c.finish(s,0,'ok',2002);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(data('Performance',2003)),2003)),['set','battery']);
 c.finish(s,0,'ok',2004);
 assert.equal(c.finish(s,0,JSON.stringify(data('Quiet',2005)),2005),null);
 assert.match(s.error,/mismatch/);assert.equal(s.queue.length,0);assert.equal(s.pending,false);
});
test('turbo, cycle and fan boost keep their order; none replaces another',()=>{
 const c=core(),s=c.create();fresh(c,s,'Balanced');
 const first=c.request(s,'turbo','off',2000);c.request(s,'cycle',1,2000);c.request(s,'cpuFan',30,2000);
 assert.deepEqual(drain(c,s,first),[['turbo','off'],['set','performance'],['fan-boost','cpu','30']]);
});
test('an identical repeat of the last queued request is dropped, not rejected',()=>{
 const c=core(),s=c.create();fresh(c,s,'Balanced');
 c.request(s,'mode','quiet',2000);c.request(s,'mode','quiet',2000);
 assert.equal(s.queue.length,1);assert.equal(s.rejected,false);
});
test('invalid requests never enter the queue',()=>{
 const c=core(),s=c.create();fresh(c,s,'Balanced');
 for(const [k,v] of [['cycle',2],['cycle',0],['mode','turbo'],['turbo','max'],['cpuFan',20],['custom',{power_w:5,target_c:70}],['bogus',1]])
  assert.equal(c.request(s,k,v,2000),null,k);
 assert.equal(s.queue.length,0);assert.equal(s.pending,false);
});
test('queue projection handles an unknown previous preset without inventing one',()=>{
 const c=core(),s=c.create();const d=data('Custom',1000);d.prev_mode=null;c.poll(s,true);c.finish(s,0,JSON.stringify(d),1000);
 c.request(s,'cycle',1,2000);
 assert.deepEqual(Array.from(c.project(s)),[]);
 assert.equal(c.finish(s,0,JSON.stringify(d),2001),null);assert.match(s.error,/normal preset/i);
});
test('tuning actions build exact argv and reject anything outside the ranges',()=>{
 const c=core();
 assert.deepEqual(Array.from(c.args('tuning',true)),['tuning','on']);
 assert.deepEqual(Array.from(c.args('tuning',false)),['tuning','off']);
 const good={mode:'balanced',pl1:40,pl2:60,tcc:85,turbo:'full',epp:'balance_power'};
 assert.deepEqual(Array.from(c.args('modeTune',good)),['tuning','set','balanced','40','60','85','full','balance_power']);
 for(const bad of [{pl1:61},{pl1:4},{pl2:116},{tcc:96},{tcc:64},{pl1:40.5},{turbo:'max'},{epp:'fast'},{mode:'custom'},{mode:'quiet; rm'},{pl1:'40'}])
  assert.equal(c.args('modeTune',Object.assign({},good,bad)),null,JSON.stringify(bad));
 for(const bad of ['on',1,null,undefined])assert.equal(c.args('tuning',bad),null,String(bad));
});
test('tuning changes are verified by read-back and a mismatch stops the queue',()=>{
 const c=core(),s=c.create();fresh(c,s,'Balanced');
 const good={mode:'balanced',pl1:40,pl2:60,tcc:85,turbo:'full',epp:'balance_power'};
 const withTuning=(enabled,modes,stamp)=>Object.assign(data('Balanced',stamp),{tuning:{enabled,modes}});
 c.request(s,'tuning',true,2000);c.request(s,'modeTune',good,2000);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(withTuning(false,{},2001)),2001)),['tuning','on']);
 c.finish(s,0,'ok',2002);
 assert.deepEqual(Array.from(c.finish(s,0,JSON.stringify(withTuning(true,{},2003)),2003)).slice(0,3),['tuning','set','balanced']);
 c.finish(s,0,'ok',2004);
 const wrong={Balanced:Object.assign({},good,{pl1:45})};delete wrong.Balanced.mode;
 assert.equal(c.finish(s,0,JSON.stringify(withTuning(true,wrong,2005)),2005),null);
 assert.match(s.error,/Tuning read-back mismatch/);
 const s2=c.create();fresh(c,s2,'Balanced');c.request(s2,'tuning',true,2000);
 c.finish(s2,0,JSON.stringify(withTuning(false,{},2001)),2001);c.finish(s2,0,'ok',2002);
 assert.equal(c.finish(s2,0,JSON.stringify(withTuning(true,{},2003)),2003),null);
 assert.equal(s2.error,'');assert.equal(s2.pending,false);
});

test('Alt+Q steps over presets the laptop lacks, and offers all of them for an unknown model',()=>{
  const s=core();
  const noQuiet=['Battery Saver','Balanced','Performance','G-Mode'];
  assert.equal(s.cycleTarget('Battery Saver',null,1,noQuiet),'balanced');
  assert.equal(s.cycleTarget('Balanced',null,-1,noQuiet),'battery');
  assert.equal(s.cycleTarget('Battery Saver',null,1,null),'quiet');
  assert.equal(s.cycleTarget('Performance',null,1,noQuiet),'battery','wraps');
});

test('a plugin installed without its backend says so instead of a raw error',()=>{
 const c=core(),s=c.create();c.poll(s,true);
 c.finish(s,127,"/usr/bin/timeout: failed to run command '/home/x/.local/bin/awcc-controls': No such file or directory",1000);
 assert.match(s.error,/backend isn't installed/);
 assert.doesNotMatch(s.error,/timeout/);
 const d=core(),t=d.create();d.poll(t,true);d.finish(t,127,"Command launcher failed to start",1000);
 assert.match(t.error,/Status unavailable/,'a launcher failure keeps its own message');
});
