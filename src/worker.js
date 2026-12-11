const J=(d,s=200,h={})=>new Response(JSON.stringify(d),{status:s,headers:{'content-type':'application/json','cache-control':'no-store',...h}});
const fail=(m,s=400)=>{throw Object.assign(Error(m),{s})};
const hex=b=>[...new Uint8Array(b)].map(x=>x.toString(16).padStart(2,'0')).join('');
const rand=n=>hex(crypto.getRandomValues(new Uint8Array(n)));
async function hash(p,salt){const k=await crypto.subtle.importKey('raw',new TextEncoder().encode(p),'PBKDF2',false,['deriveBits']);
 return hex(await crypto.subtle.deriveBits({name:'PBKDF2',hash:'SHA-256',salt:new TextEncoder().encode(salt),iterations:100000},k,256))}
const str=(v,n=300)=>{v=String(v??'').trim();if(!v||v.length>n)fail('أكمل الحقول المطلوبة');return v};
const phone=v=>{v=str(v,11);if(!/^01[0125]\d{8}$/.test(v))fail('رقم هاتف غير صحيح');return v};
async function addUser(db,b,role){const p=str(b.password,100);if(p.length<8)fail('كلمة المرور 8 أحرف على الأقل');
 const salt=rand(16),ph=phone(b.phone);
 if(await db.prepare('SELECT 1 FROM users WHERE phone=?').bind(ph).first())fail('الرقم مسجل بالفعل',409);
 const c=Math.min(100,Math.max(0,parseInt(b.commission??(await db.prepare("SELECT value FROM website_settings WHERE key='commission'").first())?.value??70)||0));
 await db.prepare('INSERT INTO users(name,phone,pass,salt,role,commission) VALUES(?,?,?,?,?,?)').bind(str(b.name,80),ph,await hash(p,salt),salt,role,c).run()}
const NEXT={accepted:'to_pickup',to_pickup:'picked',picked:'delivering',delivering:'delivered'};

async function api(req,env,path){
 const db=env.DB,m=req.method,q=(s,...a)=>db.prepare(s).bind(...a);
 const cookie=req.headers.get('cookie')?.match(/sid=([a-f0-9]+)/)?.[1];
 const me=cookie?await q('SELECT u.id,u.name,u.role FROM sessions s JOIN users u ON u.id=s.user_id WHERE token=? AND expires>? AND active=1',cookie,Date.now()).first():null;
 const need=(...r)=>{if(!me)fail('سجّل الدخول أولاً',401);if(r.length&&!r.includes(me.role))fail('غير مصرح',403)};
 const settings=async()=>Object.fromEntries((await q('SELECT * FROM website_settings').all()).results.map(r=>[r.key,r.value]));
 if(m!=='GET'&&req.headers.get('origin')&&req.headers.get('origin')!==new URL(req.url).origin)fail('مصدر مرفوض',403);
 if(path==='image'){need('admin');const u=new URL(req.url),kind=u.searchParams.get('kind');if(!['logo','desktop','mobile','section'].includes(kind))fail('نوع غير معروف');
  const k='img_'+kind,old=(await settings())[k]||'';let id='';
  const set=q('INSERT INTO website_settings VALUES(?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value',k,'');
  if(m==='PUT'){if(+req.headers.get('content-length')>15e5)fail('الصورة أكبر من 1.5 ميجابايت',413);const buf=await req.arrayBuffer();
   if(buf.byteLength>15e5)fail('الصورة أكبر من 1.5 ميجابايت',413);const x=hex(buf.slice(0,12));
   const mime=x.startsWith('ffd8ff')?'image/jpeg':x.startsWith('89504e470d0a1a0a')?'image/png':x.startsWith('52494646')&&x.slice(16)==='57454250'?'image/webp':fail('JPG أو PNG أو WebP فقط');
   id=rand(12);await db.batch([q('INSERT INTO images(id,name,mime,data,size,kind) VALUES(?,?,?,?,?,?)',id,String(u.searchParams.get('name')||'').slice(0,100),mime,buf,buf.byteLength,kind),
    q('INSERT INTO website_settings VALUES(?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value',k,id),q('DELETE FROM images WHERE id=?',old)])}
  else if(m==='DELETE')await db.batch([set,q('DELETE FROM images WHERE id=?',old)]);
  else fail('غير مدعوم',405);
  return J({id})}
 const b=m==='POST'?await req.json().catch(()=>null)||{}:{};
 const cookieFor=(v,age)=>`sid=${v}; HttpOnly; SameSite=Strict; Path=/; Max-Age=${age}${new URL(req.url).protocol==='https:'?'; Secure':''}`;
 if(m==='GET'&&path==='site'){const s=await settings();if(me?.role!=='admin')delete s.commission;return J({...s,me})}
 if(m==='POST'){
  if(path==='setup'){if(!env.SETUP_KEY||b.key!==env.SETUP_KEY)fail('مفتاح الإعداد خطأ',403);
   if(await q("SELECT 1 FROM users WHERE role='admin'").first())fail('المدير موجود',409);await addUser(db,b,'admin');return J({ok:1})}
  if(path==='register'){await addUser(db,b,'customer');return J({ok:1})}
  if(path==='login'){const key=String(b.phone).trim().slice(0,11)+'|'+(req.headers.get('cf-connecting-ip')||''),now=Date.now();
   await q('INSERT INTO login_attempts(k,n,until) VALUES(?,1,?) ON CONFLICT(k) DO UPDATE SET n=CASE WHEN until < ? THEN 1 ELSE n+1 END, until=CASE WHEN until < ? OR n < 5 THEN ? ELSE until END',key,now+9e5,now,now,now+9e5).run();
   if((await q('SELECT n FROM login_attempts WHERE k=?',key).first()).n>5)fail('محاولات كثيرة، انتظر 15 دقيقة',429);
   const u=await q('SELECT * FROM users WHERE phone=? AND active=1',String(b.phone).trim()).first();
   if(!u||await hash(String(b.password),u.salt)!==u.pass)fail('بيانات الدخول غير صحيحة',401);
   await q('DELETE FROM login_attempts WHERE k=?',key).run();const t=rand(32);await q('DELETE FROM sessions WHERE expires<?',now).run();await q('INSERT INTO sessions VALUES(?,?,?)',t,u.id,Date.now()+6048e5).run();
   return J({ok:1},200,{'set-cookie':cookieFor(t,604800)})}
  if(path==='logout'){await q('DELETE FROM sessions WHERE token=?',cookie||'').run();return J({ok:1},200,{'set-cookie':cookieFor('',0)})}
  if(path==='track'){const o=await q('SELECT code,status,created FROM orders WHERE code=? AND phone=?',String(b.code).trim().toUpperCase(),String(b.phone).trim()).first();
   if(!o)fail('لا يوجد طلب بهذه البيانات',404);return J(o)}
  if(path==='orders'){need('customer','admin');const code='MD-'+rand(4).toUpperCase(),fee=+(await settings()).fee;
   await q('INSERT INTO orders(code,customer_id,pickup,dropoff,phone,details,fee) VALUES(?,?,?,?,?,?,?)',code,me.id,str(b.pickup),str(b.dropoff),phone(b.phone),String(b.details??'').slice(0,500),fee).run();
   return J({code,fee})}
  if(path==='couriers'){need('admin');await addUser(db,b,'courier');return J({ok:1})}
  if(path==='settings'){need('admin');for(const k of['title','text','button','fee','commission']){const v=str(b[k]);if((k==='fee'&&!/^\d{1,7}$/.test(v))||(k==='commission'&&!(/^\d{1,3}$/.test(v)&&+v<=100)))fail('قيمة غير صحيحة');
    await q('UPDATE website_settings SET value=? WHERE key=?',v,k).run()}return J({ok:1})}
  if(path==='courier'){need('admin');const on=b.active?1:0;await q("UPDATE users SET active=? WHERE id=? AND role='courier'",on,+b.id).run();
   if(!on)await q("DELETE FROM sessions WHERE user_id=?",+b.id).run();
   if(!on)await q("UPDATE orders SET courier_id=NULL WHERE courier_id=? AND status='new'",+b.id).run();return J({ok:1})}
  if(path==='assign'){need('admin');const c=await q("SELECT id FROM users WHERE id=? AND role='courier' AND active=1",+b.courier).first();if(!c)fail('اختر مندوباً');
   const r=await q("UPDATE orders SET courier_id=? WHERE id=? AND status='new'",c.id,+b.id).run();if(!r.meta.changes)fail('لا يمكن التعيين',409);return J({ok:1})}
  if(path==='action'){need();const o=await q('SELECT * FROM orders WHERE id=?',+b.id).first();
   const own=o&&(me.role==='admin'||(me.role==='courier'?o.courier_id===me.id:o.customer_id===me.id));if(!own)fail('الطلب غير موجود',404);
   const a=b.action;let to;
   if(a==='cancel'&&me.role!=='courier'&&!['delivered','cancelled'].includes(o.status)&&(me.role==='admin'||o.status==='new'))to='cancelled';
   else if(me.role==='courier'&&o.status==='new'&&a==='accept')to='accepted';
   else if(me.role==='courier'&&o.status==='new'&&a==='reject'){await q("UPDATE orders SET courier_id=NULL WHERE id=? AND status='new' AND courier_id=?",o.id,me.id).run();return J({ok:1})}
   else if(me.role==='courier'&&a==='next')to=NEXT[o.status];
   if(!to)fail('إجراء غير مسموح',409);
   const [r]=await db.batch([
    q('UPDATE orders SET status=? WHERE id=? AND status=? AND courier_id IS ?',to,o.id,o.status,o.courier_id),
    q('INSERT INTO order_status_history(order_id,status,user_id) SELECT ?,?,? WHERE changes()>0',o.id,to,me.id),
    q("INSERT OR IGNORE INTO courier_earnings(order_id,courier_id,fee,amount,company) SELECT o.id,o.courier_id,o.fee,CAST(ROUND(o.fee*u.commission/100.0) AS INTEGER),o.fee-CAST(ROUND(o.fee*u.commission/100.0) AS INTEGER) FROM orders o JOIN users u ON u.id=o.courier_id WHERE o.id=? AND o.status='delivered'",o.id)]);
   if(!r.meta.changes)fail('تغيرت الحالة، حدّث الصفحة',409);
   return J({status:to})}
 }
 if(m==='GET'&&path==='dashboard'){need();
  const id=Number(me.id);
  if(!Number.isSafeInteger(id)||id<1)fail('جلسة غير صالحة',401);
  const col=me.role==='admin'?'1=1':me.role==='courier'?`o.courier_id=${id}`:`o.customer_id=${id}`;
  const orders=(await q(`SELECT o.*,c.name customer,d.name courier,d.phone courier_phone FROM orders o JOIN users c ON c.id=o.customer_id LEFT JOIN users d ON d.id=o.courier_id WHERE ${col} ORDER BY o.id DESC LIMIT 200`).all()).results;
  const out={me,orders};
  if(me.role==='courier')out.money=await q("SELECT COALESCE(SUM(CASE WHEN date(at,'+2 hours')=date('now','+2 hours') THEN amount END),0) today,COALESCE(SUM(CASE WHEN at>=datetime('now','-7 days') THEN amount END),0) week,COALESCE(SUM(CASE WHEN at>=datetime('now','-30 days') THEN amount END),0) month,COALESCE(SUM(amount),0) total FROM courier_earnings WHERE courier_id=?",me.id).first();
  if(me.role==='admin'){out.couriers=(await q("SELECT id,name,phone,commission,active FROM users WHERE role='courier'").all()).results;
   out.stats=await q("SELECT (SELECT COUNT(*) FROM orders) orders,(SELECT COUNT(*) FROM users WHERE role='customer') customers,(SELECT COALESCE(SUM(fee),0) FROM courier_earnings) revenue,(SELECT COALESCE(SUM(company),0) FROM courier_earnings) profit").first()}
  return J(out)}
 fail('غير موجود',404)}

export default{async fetch(req,env){const p=new URL(req.url).pathname;
 try{if(p.startsWith('/api/'))return await api(req,env,p.slice(5));
  if(p.startsWith('/media/')){const r=await env.DB.prepare('SELECT mime,data FROM images WHERE id=?').bind(p.slice(7)).first();
   return r?new Response(new Uint8Array(r.data),{headers:{'content-type':r.mime,'cache-control':'public, max-age=86400','x-content-type-options':'nosniff'}}):new Response('',{status:404})}
  if(p==='/manifest.webmanifest'){const l=await env.DB.prepare("SELECT value FROM website_settings WHERE key='img_logo'").first();
   return J({name:'المندوب',short_name:'المندوب',lang:'ar',dir:'rtl',start_url:'/#me',display:'standalone',background_color:'#ffffff',theme_color:'#071d49',
    icons:l?.value?[{src:'/media/'+l.value,sizes:'512x512',type:'image/png'}]:[192,512].map(n=>({src:`/icon-${n}.png`,sizes:`${n}x${n}`,type:'image/png'}))},200,{'content-type':'application/manifest+json'})}
  return env.ASSETS.fetch(req)}
 catch(e){if(!e.s)console.error(e);return J({error:e.s?e.message:'خطأ في الخادم'},e.s||500)}}};
