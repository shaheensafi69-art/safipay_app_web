// Provide a title bar when the installed desktop app uses window controls overlay.
if ('windowControlsOverlay' in navigator) {
 const overlay = navigator.windowControlsOverlay;
 const style = document.createElement('style');
 style.textContent = `
 #safipay-titlebar{display:none}
 html.safipay-overlay #safipay-titlebar{display:flex;position:fixed;top:0;left:var(--sp-title-x,0px);width:var(--sp-title-width,100%);height:var(--sp-title-height,32px);align-items:center;padding-left:14px;box-sizing:border-box;background:#173c37;color:white;font:600 13px system-ui;-webkit-app-region:drag;app-region:drag;z-index:10000}
 html.safipay-overlay flutter-view{top:var(--sp-title-height,32px)!important;height:calc(100% - var(--sp-title-height,32px))!important}
 `;
 document.head.appendChild(style);
 const bar = document.createElement('div'); bar.id = 'safipay-titlebar'; bar.textContent = 'SafiPay'; document.body.appendChild(bar);
 function updateOverlay() {
  document.documentElement.classList.toggle('safipay-overlay', overlay.visible);
  if (!overlay.visible) return;
  const rect = overlay.getTitlebarAreaRect();
  const root = document.documentElement.style;
  root.setProperty('--sp-title-x', rect.x + 'px');
  root.setProperty('--sp-title-width', rect.width + 'px');
  root.setProperty('--sp-title-height', rect.height + 'px');
  window.dispatchEvent(new Event('resize'));
 }
 overlay.addEventListener('geometrychange', updateOverlay);
 updateOverlay();
}
