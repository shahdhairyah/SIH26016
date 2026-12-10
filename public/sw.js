const CACHE='bhu-nexa-shell-v3';
self.addEventListener('install',event=>{event.waitUntil((async()=>{const cache=await caches.open(CACHE);const response=await fetch('/index.html',{cache:'reload'});if(!response.ok)throw new Error('Shell unavailable');const html=await response.clone().text();const assets=[...html.matchAll(/(?:src|href)="(\/assets\/[^"]+)"/g)].map(m=>m[1]);await cache.addAll([...new Set([...assets,'/manifest.webmanifest','/icon.svg'])]);await cache.put('/index.html',response);await self.skipWaiting()})())});
self.addEventListener('activate',event=>{event.waitUntil((async()=>{for(const k of await caches.keys())if(k.startsWith('bhu-nexa-shell-')&&k!==CACHE)await caches.delete(k);await self.clients.claim()})())});
self.addEventListener('fetch',event=>{const req=event.request,url=new URL(req.url);if(req.method!=='GET'||url.origin!==self.location.origin)return;
 if(req.mode==='navigate'){event.respondWith(fetch(req).catch(async()=>{const cached=await caches.match('/index.html');return cached||new Response('Offline shell unavailable',{status:503})}));return}
 if(url.pathname.startsWith('/assets/')||['/manifest.webmanifest','/icon.svg'].includes(url.pathname)){event.respondWith((async()=>{const cached=await caches.match(req);return cached||fetch(req)})())}
});
// Deliberately does not cache API, authentication, documents, tiles, or user-specific responses.
