// Servidor de "Sí, voy" en la Mac: sirve la app, guarda las citas en SQLite y hace copias.
import {createServer as http} from 'node:http';
import {createServer as https} from 'node:https';
import {timingSafeEqual,createHash} from 'node:crypto';
import {readFileSync,mkdirSync,readdirSync,unlinkSync,existsSync,writeFileSync,copyFileSync,renameSync,rmSync} from 'node:fs';
import {join,dirname} from 'node:path';
import {homedir} from 'node:os';
import {fileURLToPath} from 'node:url';
import {DatabaseSync} from 'node:sqlite';

const here=dirname(fileURLToPath(import.meta.url));
const APP=process.env.SIVOY_APP||join(here,'..');
const HOME=process.env.SIVOY_HOME||join(homedir(),'SiVoy');
const COPIES=join(HOME,'copias');
const config=()=>{try{return JSON.parse(readFileSync(join(HOME,'config.json'),'utf8'))}catch{return{}}};
const PORT=+(process.env.PORT||config().puerto||8787);
const pem=n=>{try{return readFileSync(join(HOME,'certs',n))}catch{return null}};
const TLS={cert:pem('server.crt'),key:pem('server.key')},CLAVE=String(config().clave||'');
// Solo se abre a la red del estudio si hay certificado y clave
const OPEN=!!(TLS.cert&&TLS.key&&CLAVE);
const hash=x=>createHash('sha256').update(x).digest(),fails=new Map();
function allowed(req){
  if(!CLAVE)return 200;
  const ip=req.socket.remoteAddress,f=fails.get(ip);
  if(f&&f.n>=10&&Date.now()<f.until)return 429;
  const given=String(req.headers['x-clave']||'');
  if(timingSafeEqual(hash(given),hash(CLAVE))){fails.delete(ip);return 200}
  if(given)fails.set(ip,{n:(f&&Date.now()<f.until?f.n:0)+1,until:Date.now()+10*60*1000});
  return 401;
}
mkdirSync(COPIES,{recursive:true,mode:0o700});

const db=new DatabaseSync(join(HOME,'sivoy.db'));
db.exec('CREATE TABLE IF NOT EXISTS r(k TEXT PRIMARY KEY,t INTEGER NOT NULL,rev INTEGER NOT NULL,v TEXT)'); // v NULL = borrado
const row=db.prepare('SELECT k,t,v FROM r WHERE k=?');
const put=db.prepare('INSERT INTO r(k,t,rev,v) VALUES(?,?,?,?) ON CONFLICT(k) DO UPDATE SET t=excluded.t,rev=excluded.rev,v=excluded.v');
const since=db.prepare('SELECT k,t,v FROM r WHERE rev>?');
const lastRev=db.prepare('SELECT COALESCE(MAX(rev),0) AS n FROM r');
const out=x=>({k:x.k,t:x.t,v:x.v===null?null:JSON.parse(x.v)});

// Gana el cambio más reciente, registro por registro
function sync({since:from=0,changes=[]}){
  db.exec('BEGIN IMMEDIATE');
  try{
    let rev=lastRev.get().n;
    // Si la base es más nueva que este servidor (p. ej. se restauró una copia), se envía todo
    if(from>rev)from=0;
    for(const c of changes){
      if(!/^(biz|[ac]:.+)$/.test(c.k)||!Number.isFinite(c.t))continue;
      const old=row.get(c.k),t=Math.min(c.t,Date.now());
      if(!old||t>=old.t)put.run(c.k,t,++rev,c.v===null?null:JSON.stringify(c.v));
    }
    const send=new Map(since.all(from).map(x=>[x.k,x]));
    for(const c of changes){const x=row.get(c.k);if(x)send.set(c.k,x)}
    db.exec('COMMIT');
    return{rev,changes:[...send.values()].map(out),copy:copyState};
  }catch(e){db.exec('ROLLBACK');throw e}
}

// Copia del día: base de datos y JSON (el mismo formato que "Restaurar copia")
let copyState={last:'',nas:'sin configurar'};
function prune(dir){
  for(const ext of['db','json']){
    const f=readdirSync(dir).filter(n=>new RegExp(`^sivoy-\\d{4}-\\d{2}-\\d{2}\\.${ext}$`).test(n)).sort();
    for(const n of f.slice(0,-30))unlinkSync(join(dir,n));
  }
}
function backup(){
  if(!lastRev.get().n)return;
  const d=new Date(),day=`${d.getFullYear()}-${String(d.getMonth()+1).padStart(2,'0')}-${String(d.getDate()).padStart(2,'0')}`;
  const data={biz:null,clients:[],appts:[]};
  for(const x of since.all(0)){if(x.v===null)continue;const v=JSON.parse(x.v);if(x.k==='biz')data.biz=v;else data[x.k[0]==='a'?'appts':'clients'].push(v)}
  const base=join(COPIES,'sivoy-'+day),tmp=base+'.tmp';
  writeFileSync(tmp,JSON.stringify(data),{mode:0o600});renameSync(tmp,base+'.json');
  rmSync(tmp,{force:true});db.prepare('VACUUM INTO ?').run(tmp);renameSync(tmp,base+'.db');
  prune(COPIES);copyState.last=day;
  const nas=config().nas;
  if(!nas){copyState.nas='sin configurar';return}
  try{
    // No se crea la carpeta: si no existe, el NAS no está conectado
    if(!existsSync(nas))throw new Error('no conectado');
    for(const ext of['db','json'])copyFileSync(`${base}.${ext}`,join(nas,`sivoy-${day}.${ext}`));
    prune(nas);copyState.nas='al día';
  }catch(e){copyState.nas='no se pudo copiar';console.error('Copia en el NAS:',e.message)}
}
const tryBackup=()=>{try{backup()}catch(e){console.error('Copia:',e.message)}};

const FILES={'/':'index.html','/index.html':'index.html','/r.html':'r.html','/sw.js':'sw.js','/manifest.webmanifest':'manifest.webmanifest',
  '/icons/180.png':'icons/180.png','/icons/192.png':'icons/192.png','/icons/512.png':'icons/512.png'};
const TYPES={html:'text/html; charset=utf-8',js:'text/javascript',webmanifest:'application/manifest+json',png:'image/png'};
// Solo nombres de esta Mac en tu red
const okHost=h=>/^(localhost|127\.0\.0\.1|[a-z0-9-]+\.local)(:\d+)?$/i.test(h||'');

const handle=(req,res)=>{
  const send=(code,body,type='text/plain; charset=utf-8')=>{res.writeHead(code,{'content-type':type,'cache-control':'no-cache','x-content-type-options':'nosniff'});res.end(body)};
  if(!okHost(req.headers.host))return send(403,'No permitido');
  const path=req.url.split(/[?#]/)[0];
  if(req.method==='POST'&&path==='/api/sync'){
    if(!String(req.headers['content-type']).startsWith('application/json'))return send(415,'No permitido');
    const code=allowed(req);
    if(code!==200)return send(code,'Clave');
    let body='';req.setEncoding('utf8');
    req.on('data',c=>{body+=c;if(body.length>5e6)req.destroy()});
    req.on('end',()=>{try{
      const r=sync(JSON.parse(body));
      if(!copyState.last)tryBackup();
      send(200,JSON.stringify(r),'application/json')
    }catch(e){console.error(e.message);send(400,'No se pudo sincronizar')}});
    return;
  }
  const f=FILES[path];
  if(req.method!=='GET'||!f)return send(404,'No existe');
  try{
    let data=readFileSync(join(APP,f));
    if(f==='index.html')data=data.toString().replace('<head>','<head>\n<script>window.SIVOY_SYNC=true</script>');
    send(200,data,TYPES[f.split('.').pop()]);
  }catch{send(404,'No existe')}
};
(OPEN?https(TLS,handle):http(handle)).listen(PORT,OPEN?undefined:'127.0.0.1',()=>console.log('Sí, voy en el puerto '+PORT+(OPEN?' (red del estudio)':' (solo esta Mac)')+' · datos en '+HOME));

tryBackup();
setInterval(tryBackup,60*60*1000);
