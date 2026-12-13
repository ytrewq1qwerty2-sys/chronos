import { readdirSync, readFileSync, writeFileSync } from "node:fs";
import { createHash } from "node:crypto";
const files = readdirSync("dist", { recursive: true, withFileTypes: true })
  .filter((d) => d.isFile() && d.name !== "sw.js")
  .map((d) => d.parentPath + "/" + d.name);
const hash = createHash("sha256");
for (const f of files) hash.update(f).update(readFileSync(f));
writeFileSync(
  "dist/sw.js",
  `
const name='chronos-${hash.digest("hex").slice(0, 14)}'
const paths=${JSON.stringify(files.map((f) => f.replace("dist/", "./")))}
self.addEventListener('install',e=>e.waitUntil(caches.open(name).then(c=>c.addAll(paths))))
self.addEventListener('activate',e=>e.waitUntil((async()=>{
 for(const key of await caches.keys())if(key.startsWith('chronos-')&&key!==name)await caches.delete(key)
 await clients.claim()
})()))
self.addEventListener('fetch',e=>{
 if(e.request.method!=='GET'||!e.request.url.startsWith(self.registration.scope))return
 e.respondWith(caches.open(name).then(async c=>await c.match(e.request.mode==='navigate'&&e.request.url.split('?')[0]===self.registration.scope?'./index.html':e.request,{ignoreVary:true})||fetch(e.request)))
})
`,
);
