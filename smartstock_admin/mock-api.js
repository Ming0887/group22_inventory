'use strict';
// Frontend simulator, NOT authentication or a secure database.
// Only fictional records belong here. Passwords are never saved.
(() => {
  const KEY='smartstock-frontend-demo-v1';
  const DEMO_TOKEN='smartstock-fictional-admin-session';
  const day=(offset=0)=>{const d=new Date();d.setDate(d.getDate()+offset);return `${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`;};
  const seed=()=>({users:[
    {id:1,name:'Demo Administrator',email:'admin@smartstock.test',role:'admin',active:true},
    {id:2,name:'Shop A',email:'shop-a@example.test',role:'user',active:true},
    {id:3,name:'Shop B',email:'shop-b@example.test',role:'user',active:true}],
    products:[
      {id:1,owner_id:2,name:'Rice',category:'Groceries',quantity:50,minStock:10,expiryDate:day(90)},
      {id:2,owner_id:2,name:'Milk',category:'Dairy',quantity:4,minStock:5,expiryDate:day(3)},
      {id:3,owner_id:3,name:'Bread',category:'Bakery',quantity:12,minStock:4,expiryDate:day(-2)},
      {id:4,owner_id:3,name:'Cooking oil',category:'Groceries',quantity:3,minStock:5,expiryDate:day(120)},
      {id:5,owner_id:2,name:'Apples',category:'Produce',quantity:24,minStock:8,expiryDate:day(12)}],nextProduct:6,nextUser:4});
  let memory=seed();
  function save(db){memory=db;try{localStorage.setItem(KEY,JSON.stringify(db));}catch{/* Browser may block file storage. Keep in memory. */}}
  function read(){try{const raw=localStorage.getItem(KEY);if(raw)return JSON.parse(raw);}catch{}return structuredClone(memory);}
  window.resetMockData=()=>save(seed());
  const status=p=>p.expiryDate<day()?'Expired':p.expiryDate<=day(7)?'Expiring Soon':p.quantity<=p.minStock?'Low Stock':'In Stock';
  const require=(condition,msg)=>{if(!condition)throw Error(msg);};
  const text=(value,label)=>{const s=String(value??'').trim();require(s.length>0&&s.length<=120,`${label} is required (maximum 120 characters).`);return s;};
  const number=(value,label)=>{require(Number.isInteger(value)&&value>=0&&value<=1000000,`${label} must be a whole number from 0 to 1,000,000.`);return value;};
  window.mockRequest=async(path,method='GET',data={},token='')=>{
    const db=read();
    const admin=db.users[0];
    if(path==='/login'&&method==='POST'){
      require(data.email?.trim().toLowerCase()===admin.email&&data.password==='AdminDemo2026!','Incorrect demo email or password.');
      return {token:DEMO_TOKEN,user:admin};
    }
    require(token===DEMO_TOKEN,'Please sign in to the frontend demo.');
    if(path==='/me'&&method==='GET')return admin;
    if(path==='/logout'&&method==='POST')return {ok:true};
    const products=()=>db.products.map(p=>({...p,owner:db.users.find(u=>u.id===p.owner_id)?.name??'Unknown',status:status(p)}));
    if(path==='/products'&&method==='GET')return products();
    if(path==='/users'&&method==='GET')return db.users;
    if(path==='/dashboard'&&method==='GET'){
      const p=products(),statuses={'In Stock':0,'Low Stock':0,'Expiring Soon':0,'Expired':0},categories=Object.create(null);
      for(const row of p){statuses[row.status]++;categories[row.category]=(categories[row.category]??0)+row.quantity;}
      return {users:db.users.filter(u=>u.role==='user').length,products:p.length,units:p.reduce((n,r)=>n+r.quantity,0),lowStock:p.filter(r=>r.quantity<=r.minStock).length,expired:statuses.Expired,statuses,categories};
    }
    if(path==='/users'&&method==='POST'){
      const name=text(data.name,'Name'),email=String(data.email??'').trim().toLowerCase();
      require(email.length<=254&&/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email),'Enter a valid email address.');
      require(!db.users.some(u=>u.email===email),'This email already exists.');
      const user={id:db.nextUser++,name,email,role:'user',active:true};db.users.push(user);save(db);return user;
    }
    const userMatch=path.match(/^\/users\/(\d+)$/);
    if(userMatch&&method==='PATCH'){
      const user=db.users.find(u=>u.id===Number(userMatch[1]));require(user&&user.role==='user','Normal user not found.');require(typeof data.active==='boolean','Invalid status.');user.active=data.active;save(db);return user;
    }
    const productMatch=path.match(/^\/products\/(\d+)$/);
    if((path==='/products'&&method==='POST')||(productMatch&&method==='PUT')){
      const owner_id=data.owner_id;require(db.users.some(u=>u.id===owner_id&&u.role==='user'),'Select a normal user.');
      const expiryDate=String(data.expiryDate??'');const date=new Date(expiryDate+'T00:00:00Z');require(/^\d{4}-\d{2}-\d{2}$/.test(expiryDate)&&!Number.isNaN(date.getTime())&&date.toISOString().slice(0,10)===expiryDate,'Enter a valid expiry date.');
      const record={owner_id,name:text(data.name,'Product name'),category:text(data.category,'Category'),quantity:number(data.quantity,'Quantity'),minStock:number(data.minStock,'Minimum stock'),expiryDate};
      if(productMatch){const p=db.products.find(p=>p.id===Number(productMatch[1]));require(p,'Product not found.');Object.assign(p,record);save(db);return p;}
      const p={id:db.nextProduct++,...record};db.products.push(p);save(db);return p;
    }
    if(productMatch&&method==='DELETE'){
      const id=Number(productMatch[1]);require(db.products.some(p=>p.id===id),'Product not found.');db.products=db.products.filter(p=>p.id!==id);save(db);return {ok:true};
    }
    throw Error('Unsupported demo request: '+method+' '+path);
  };
})();
