/* eslint-disable no-undef */
importScripts('https://www.gstatic.com/firebasejs/11.6.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/11.6.0/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyB0-i57J6Y2O4YaTg6_McodaXEGc6ypWS4',
  authDomain: 'safipay-38d9b.firebaseapp.com',
  projectId: 'safipay-38d9b',
  storageBucket: 'safipay-38d9b.firebasestorage.app',
  messagingSenderId: '729712897588',
  appId: '1:729712897588:web:6375e6b52e1b2b0ef92461',
  measurementId: 'G-DNQE749V4C',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  const data = payload?.data || {};
  const title = payload?.notification?.title || data.title || 'SafiPay';
  const body =
    payload?.notification?.body ||
    data.body ||
    'New account or card activity.';
  const route = data.route || '/notifications';

  return self.registration.showNotification(title, {
    body,
    icon: '/icons/Icon-192.png',
    badge: '/icons/Icon-192.png',
    tag: data.tag || data.type || 'safipay-activity',
    renotify: true,
    data: {
      route,
      type: data.type || '',
    },
  });
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const route = event.notification?.data?.route || '/notifications';
  const cleanRoute = route.startsWith('/') ? route : `/${route}`;
  const targetUrl = `${self.location.origin}/#${cleanRoute}`;

  event.waitUntil(
    clients
      .matchAll({ type: 'window', includeUncontrolled: true })
      .then((windowClients) => {
        for (const client of windowClients) {
          if (client.url.startsWith(self.location.origin) && 'focus' in client) {
            client.navigate(targetUrl);
            return client.focus();
          }
        }
        if (clients.openWindow) {
          return clients.openWindow(targetUrl);
        }
        return undefined;
      }),
  );
});
