// Optional developer test: node test-demo.js. Node is NOT required to use the UI.
const assert=require('node:assert/strict');
global.window=global;const store=new Map();global.localStorage={getItem:k=>store.get(k)??null,setItem:(k,v)=>store.set(k,v)};require('./mock-api.js');
(async()=>{
 const call=(p,m='GET',d={},t=token)=>mockRequest(p,m,d,t);let token='';
 await assert.rejects(call('/login','POST',{email:'admin@smartstock.test',password:'wrong'}));await assert.rejects(call('/products'));
 token=(await call('/login','POST',{email:'admin@smartstock.test',password:'AdminDemo2026!'})).token;
 assert.equal((await call('/dashboard')).products,5);
 const user=await call('/users','POST',{name:'Test shop',email:'test@example.test'});
 await assert.rejects(call('/users','POST',{name:'Duplicate',email:user.email}));
 await call('/users/'+user.id,'PATCH',{active:false});assert.equal((await call('/users')).find(x=>x.id===user.id).active,false);
 await call('/users/'+user.id,'PATCH',{active:true});
 const data={owner_id:user.id,name:'Test rice',category:'Test',quantity:6,minStock:2,expiryDate:'2099-01-01'};
 await assert.rejects(call('/products','POST',{...data,quantity:-1}));
 const p=await call('/products','POST',data);assert.equal((await call('/dashboard')).products,6);
 await call('/products/'+p.id,'PUT',{...data,quantity:1});assert.equal((await call('/products')).find(x=>x.id===p.id).status,'Low Stock');
 assert.ok(store.size);await call('/products/'+p.id,'DELETE');assert.equal((await call('/dashboard')).products,5);
 resetMockData();assert.equal((await call('/dashboard')).users,2);console.log('PASS: mock login, validation, users, product CRUD, dashboard, persistence write, reset');
})().catch(e=>{console.error(e);process.exitCode=1});
