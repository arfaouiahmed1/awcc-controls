const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const path = require('node:path');
function controller() {
  const file=path.join(__dirname, '../plugin/Controller.js');
  assert.ok(fs.existsSync(file), 'Serialized request controller is not implemented');
  const context=vm.createContext({});
  vm.runInContext(fs.readFileSync(path.join(__dirname,'../plugin/Model.js'),'utf8')+'\nvar Model = {actionArgs, identity};\n'+fs.readFileSync(file,'utf8').replace(/^\.import[^\n]*\n/,''),context);
  return {context, state:context.createState()};
}
test('opening and polling never produce mutations, and hidden polling is identity-only',()=>{
  const {context:m,state:s}=controller();
  assert.deepEqual(Array.from(m.poll(s,false)), ['mode-json']);
  assert.equal(m.poll(s,true),null);
  m.complete(s,0,JSON.stringify({mode:'Quiet',mode_sampled_at_ms:1000,turbo_mode:'efficient'}),2000);
  assert.deepEqual(Array.from(m.poll(s,true)), ['json']);
});
test('actions require healthy state, serialize, and reconcile failure without a write retry',()=>{
  const {context:m,state:s}=controller();
  assert.equal(m.begin(s,'mode','gmode',2000),null);
  m.poll(s,false);m.complete(s,0,JSON.stringify({mode:'Quiet',mode_sampled_at_ms:1000}),2000);
  assert.deepEqual(Array.from(m.begin(s,'mode','gmode',2000)),['set','gmode']);
  assert.equal(m.begin(s,'turbo','full',2000),null);
  assert.equal(m.poll(s,true),null);
  assert.deepEqual(Array.from(m.complete(s,1,'partial failure',2000)),['json']);
  assert.equal(s.pending,true);
  m.complete(s,0,JSON.stringify({mode:'Custom',mode_sampled_at_ms:2100,turbo_mode:null}),2200);
  assert.equal(s.pending,false);
  assert.equal(s.snapshot.mode,'Custom');
  assert.match(s.error,/failed/i);
});
test('malformed reads disable actions and do not invent state',()=>{
  const {context:m,state:s}=controller();
  m.poll(s,false);m.complete(s,0,'not json',2000);
  assert.equal(s.healthy,false);
  assert.equal(s.snapshot,null);
  assert.equal(m.begin(s,'turbo','full',2000),null);
});
test('a successful refresh clears a read error without hiding retained action failures',()=>{
  const {context:m,state:s}=controller();
  m.poll(s,false);m.complete(s,127,'missing backend',2000);
  assert.match(s.error,/unavailable/);
  m.poll(s,false);m.complete(s,0,JSON.stringify({mode:'Quiet',mode_sampled_at_ms:2100}),2200);
  assert.equal(s.error,'');
});
