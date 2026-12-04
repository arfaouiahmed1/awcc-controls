const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');const vm=require('node:vm');
function source(file){const c=vm.createContext({});vm.runInContext(fs.readFileSync(file,'utf8'),c);return c;}
test('Custom uses bounded integer argv and verifies requested policy',()=>{
 const s=source('plugin/runtime/State.js');
 assert.equal(JSON.stringify(s.args('custom',{power_w:35,target_c:80})),JSON.stringify(['custom','35','80']));
 assert.equal(JSON.stringify(s.args('custom',{power_w:115,target_c:95})),JSON.stringify(['custom','115','95']));
 for(const value of [{power_w:NaN,target_c:80},{power_w:14,target_c:80},{power_w:116,target_c:80},{power_w:45,target_c:96}])assert.equal(s.args('custom',value),null);
 const state=s.create();s.request(state,'custom',{power_w:35,target_c:80},1000);
 const limits={power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95};
 let data={mode:'Balanced',turbo_mode:'full',mode_sampled_at_ms:1000,custom_policy:{available:true,limits}};
 assert.equal(JSON.stringify(s.finish(state,0,JSON.stringify(data),1000)),JSON.stringify(['custom','35','80']));
 s.finish(state,0,'verified',1100);
 data={...data,mode:'Custom',turbo_mode:'full',mode_sampled_at_ms:1200,power_limit_w:35,tcc_target_c:80,custom_policy:{available:true,limits,managed:true,active:{power_w:35,target_c:80}}};
 s.finish(state,0,JSON.stringify(data),1200);assert.equal(state.error,'');assert.equal(state.pending,false);
});
test('drafts are separate from saved values and capabilities bound input',()=>{
 const p=source('plugin/CustomPolicy.js');const limits={power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95};
 const saved={power_w:35,target_c:80};const draft=p.draft(saved,limits);draft.power_w=115;
 assert.equal(saved.power_w,35);assert.equal(p.dirty(draft,saved),true);assert.equal(p.valid(draft,limits),true);
 assert.equal(p.powerText(115),'Auto (115 W)');assert.equal(p.powerText(45),'45 W');
 assert.equal(p.valid({...draft,power_w:14},limits),false);assert.equal(p.valid({...draft,power_w:116},limits),false);assert.equal(p.valid(draft,null),false);
});
test('narrow hardware bounds produce a valid default draft; malformed limits reject',()=>{
 const p=source('plugin/CustomPolicy.js');const limits={power_min_w:15,power_max_w:115,target_min_c:90,target_max_c:95};
 assert.deepEqual(JSON.parse(JSON.stringify(p.draft(null,limits))),{power_w:45,target_c:90});
 assert.equal(p.valid({power_w:45,target_c:90},{power_min_w:'15',power_max_w:115,target_min_c:65,target_max_c:95}),false);
});
test('Custom rejects malformed capability and stale or impossible confirmation',()=>{
 const s=source('plugin/runtime/State.js');
 const limits={power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95};
 const input={mode:'Balanced',turbo_mode:'full',mode_sampled_at_ms:1000,custom_policy:{available:true,limits}};
 const bad=s.create();s.request(bad,'custom',{power_w:35,target_c:80},1000);
 assert.equal(s.finish(bad,0,JSON.stringify({...input,custom_policy:{available:true,limits:{}}}),1000),null);
 for(const override of [{power_limit_w:-1},{power_limit_w:null},{tcc_target_c:90},{mode_sampled_at_ms:900}]){
  const state=s.create();s.request(state,'custom',{power_w:35,target_c:80},1000);
  s.finish(state,0,JSON.stringify(input),1000);s.finish(state,0,'verified',1100);
  const data={mode:'Custom',turbo_mode:'full',mode_sampled_at_ms:1200,power_limit_w:35,tcc_target_c:80,custom_policy:{managed:true,active:{power_w:35,target_c:80}},...override};
  s.finish(state,0,JSON.stringify(data),1200);assert.match(state.error,/Custom read-back/);
 }
});
test('queued Custom intents apply in order, serialize with presets, and never retry failed actions',()=>{
 const s=source('plugin/runtime/State.js');const state=s.create();
 const limits={power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95};
 const normal={mode:'Balanced',turbo_mode:'full',mode_sampled_at_ms:1000,custom_policy:{available:true,limits}};
 s.request(state,'custom',{power_w:30,target_c:75},1000);
 s.request(state,'custom',{power_w:115,target_c:95},1000);
 assert.equal(JSON.stringify(s.finish(state,0,JSON.stringify(normal),1000)),JSON.stringify(['custom','30','75']));
 s.request(state,'mode','quiet',1010);
 assert.equal(JSON.stringify(s.finish(state,1,'injected failure',1100)),JSON.stringify(['json']));
 assert.equal(s.finish(state,0,JSON.stringify({...normal,mode_sampled_at_ms:1200}),1200),null);
 assert.match(state.error,/Action failed/);assert.equal(state.queue.length,0);assert.equal(state.pending,false);
});
test('stale or malformed policy keeps saved draft but cannot claim current verification',()=>{
 const p=source('plugin/CustomPolicy.js');const limits={power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95};
 const policy={available:true,managed:true,limits,saved:{power_w:35,target_c:80},active:{power_w:35,target_c:80}};
 const stale=p.presentation(policy,false);assert.equal(stale.managed,false);assert.equal(stale.active,null);
 assert.equal(stale.saved.power_w,35);assert.equal(stale.available,false);assert.equal(stale.stale,true);
 assert.equal(p.presentation({...policy,managed:'true'},true).managed,false);
 assert.equal(p.presentation({...policy,limits:{}},true).available,false);
});
