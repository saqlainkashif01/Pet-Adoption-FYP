const {test}=require('node:test');
const assert=require('node:assert/strict');
test('place search normalizes Photon results and caches identical queries',async()=>{
 const saved=global.fetch;let calls=0;
 try{
  global.fetch=async url=>{calls++;assert.equal(url.searchParams.get('bbox'),'60,23,78,38');return {ok:true,json:async()=>({features:[
   {properties:{name:'Mozang',city:'Lahore',country:'Pakistan'},geometry:{coordinates:[74.3141492,31.553745]}},
   {properties:{name:'Invalid'},geometry:{coordinates:[]}}
  ]})};};
  const {search}=require('../api/location.router');
  const result=await search('Mozang Lahore unit test');
  assert.deepEqual(result,[{address:'Mozang, Lahore, Pakistan',latitude:31.553745,longitude:74.3141492}]);
  assert.deepEqual(await search('mozang lahore unit test'),result);assert.equal(calls,1);
 }finally{global.fetch=saved;await require('../config/database').promise().end();}
});
