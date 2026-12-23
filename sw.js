// SafiPay caches public installation assets only. Account data stays on the network.
const CACHE = 'safipay-public-pwa-v3';
const PUBLIC = ['offline.html', 'icons/Icon-192.png', 'icons/Icon-512.png',
  'icons/Icon-maskable-192.png', 'icons/Icon-maskable-512.png'];
const publicUrls = new Set(PUBLIC.map(path => new URL(path, self.registration.scope).href));
self.addEventListener('install', event => {
  event.waitUntil(caches.open(CACHE).then(cache => cache.addAll([...publicUrls]))
    .then(() => self.skipWaiting()));
});
self.addEventListener('activate', event => {
  event.waitUntil(caches.keys().then(keys => Promise.all(keys
    .filter(key => key.startsWith('safipay-public-pwa-') && key !== CACHE)
    .map(key => caches.delete(key)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET' || new URL(request.url).origin !== self.location.origin) return;
  if (request.mode === 'navigate') {
    event.respondWith(fetch(request).catch(async () => {
      const cache = await caches.open(CACHE);
      return (await cache.match(new URL('offline.html', self.registration.scope).href)) ||
        new Response('Connection required', {status: 503, headers: {'Content-Type': 'text/plain'}});
    }));
    return;
  }
  if (publicUrls.has(request.url)) {
    event.respondWith(caches.open(CACHE).then(async cache =>
      (await cache.match(request)) || fetch(request)));
  }
});

// Display generic notices so financial details stay behind sign in.
self.addEventListener('push', event => {
  event.waitUntil(self.registration.showNotification('SafiPay', {
    body: 'You have a new update. Open SafiPay to view it securely.',
    icon: '/icons/Icon-192.png',
    badge: '/icons/Icon-192.png',
    tag: 'safipay-update',
    data: {url: '/#/notifications'}
  }));
});
self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil(self.clients.matchAll({type: 'window', includeUncontrolled: true}).then(async windows => {
    const target = new URL('/#/notifications', self.location.origin).href;
    for (const client of windows) {
      if (new URL(client.url).origin === self.location.origin) {
        const destination = await client.navigate(target);
        return (destination || client).focus();
      }
    }
    return self.clients.openWindow(target);
  }));
});
// Background tasks refresh public assets only. Financial operations require an active session.
async function refreshPublicIcons() {
  const cache = await caches.open(CACHE);
  await Promise.all(PUBLIC.filter(path => path.startsWith('icons/')).map(async path => {
    const url = new URL(path, self.registration.scope).href;
    try {
      const response = await fetch(url, {cache: 'reload'});
      if (response.ok && response.headers.get('Content-Type')?.startsWith('image/png')) {
        await cache.put(url, response);
      }
    } catch (_) {}
  }));
}
self.addEventListener('sync', event => {
  if (event.tag === 'safipay-public-refresh') event.waitUntil(refreshPublicIcons());
});
self.addEventListener('periodicsync', event => {
  if (event.tag === 'safipay-public-refresh') event.waitUntil(refreshPublicIcons());
});

// Receive shared text locally and require the user to review it.
self.addEventListener('fetch', event => {
  const url = new URL(event.request.url);
  if (event.request.method !== 'POST' || url.origin !== self.location.origin || url.pathname !== '/share.html') return;
  event.respondWith((async () => {
    const form = await event.request.formData();
    const escape = value => String(value || '').slice(0, 4000).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
    const text = ['title','text','url'].map(key => escape(form.get(key))).filter(Boolean).join('\n');
    return new Response('<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>SafiPay | Shared text</title><body style="font:16px system-ui;background:#f7f9f8;color:#173c37;padding:24px"><h1>Shared text</h1><p>Review or copy the shared information.</p><pre style="white-space:pre-wrap;overflow-wrap:anywhere">' + text + '</pre><a href="/">Open SafiPay</a></body></html>', {headers:{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store','Content-Security-Policy':"default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'"}});
  })());
});

// Windows widgets contain public navigation only.
async function updateWalletWidget(widget) {
 if (!self.widgets || !widget || widget.definition.tag !== 'safipay-wallet') return;
 const response = await fetch('/widgets/wallet-template.json');
 if (!response.ok) return;
 await self.widgets.updateByTag('safipay-wallet', {template: await response.text(), data: '{}'});
}
self.addEventListener('widgetinstall', event => event.waitUntil(updateWalletWidget(event.widget)));
self.addEventListener('widgetresume', event => event.waitUntil(updateWalletWidget(event.widget)));
self.addEventListener('activate', event => {
 if (self.widgets) event.waitUntil(self.widgets.getByTag('safipay-wallet').then(updateWalletWidget));
});
