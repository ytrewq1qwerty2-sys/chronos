
const name='chronos-9e5252b4a065f2'
const paths=["./180.png","./192.png","./512.png","./cover.jpg","./credits.txt","./index.html","./manifest.webmanifest","./mark.svg","./archive/decree.jpg","./archive/evening.jpg","./archive/memorial.jpg","./archive/park.jpg","./assets/Stage-Y6f03yI4.js","./assets/Stage-z3vqlclb.css","./assets/index-CZC107AP.js","./assets/index-x94FRQkt.css","./audio/0.mp3","./audio/1.mp3","./audio/10.mp3","./audio/11.mp3","./audio/2.mp3","./audio/3.mp3","./audio/4.mp3","./audio/5.mp3","./audio/6.mp3","./audio/7.mp3","./audio/8.mp3","./audio/9.mp3","./world/chapel.glb"]
self.addEventListener('install',e=>e.waitUntil(caches.open(name).then(c=>c.addAll(paths))))
self.addEventListener('activate',e=>e.waitUntil((async()=>{
 for(const key of await caches.keys())if(key.startsWith('chronos-')&&key!==name)await caches.delete(key)
 await clients.claim()
})()))
self.addEventListener('fetch',e=>{
 if(e.request.method!=='GET'||!e.request.url.startsWith(self.registration.scope))return
 e.respondWith(caches.open(name).then(async c=>await c.match(e.request.mode==='navigate'&&e.request.url.split('?')[0]===self.registration.scope?'./index.html':e.request,{ignoreVary:true})||fetch(e.request)))
})
