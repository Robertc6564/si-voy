// Primero la red, para recibir cambios; sin conexión, la última copia
const C='sivoy-1';
// Guarda la app al instalar, para que abra aunque la Mac o internet no respondan
self.addEventListener('install',e=>e.waitUntil(caches.open(C).then(c=>c.addAll(['./','manifest.webmanifest','icons/180.png','icons/192.png']))));
self.addEventListener('fetch',e=>{
  if(e.request.method!=='GET'||new URL(e.request.url).origin!==location.origin)return;
  const saved=()=>caches.match(e.request,{ignoreSearch:true});
  const net=fetch(e.request).then(r=>{if(r.ok){const x=r.clone();caches.open(C).then(c=>c.put(e.request,x))}return r});
  // Si la red tarda más de 4 s y hay copia, se usa la copia
  e.respondWith(Promise.race([net,new Promise((ok,no)=>setTimeout(()=>saved().then(r=>r?ok(r):net.then(ok,no)),4000))]).catch(saved));
});
