/// Almacenamiento efímero particionado para iframes de terceros (estilo Brave Ephemeral Storage).
///
/// QUÉ HACE:
/// - No interviene en el documento principal (`window.self === window.top`) ni en iframes del mismo origen.
/// - Preserva proveedores esenciales de SSO/CAPTCHA (`accounts.google.com`, `recaptcha.net`, etc.).
/// - Para iframes de terceros cross-origin, reemplaza `localStorage` y `sessionStorage` por un almacén
///   en memoria efímero ligado al ciclo de vida del documento (desaparece al navegar o cerrar la pestaña).
/// - En modo Estricto, aísla además `BroadcastChannel` y `caches.open` para iframes de terceros.
///
/// CÓMO SE CONECTA:
/// - Inyectado en `AT_DOCUMENT_START` con `forMainFrameOnly: false` desde `BrowserShieldUserScripts`.
abstract final class BrowserEphemeralStorageScript {
  static const String scriptGroup = 'nano_ephemeral_storage';

  static String build({required bool strictMode}) => '''
(function() {
  if (window.__nanoEphemeralStorageActive) return;
  window.__nanoEphemeralStorageActive = true;

  // 1. Nunca alterar el documento principal (primer plano).
  let isThirdPartyFrame = false;
  try {
    if (window.self === window.top) return;
    // Si podemos leer top.location.origin y coincide, es same-origin: no tocar.
    if (window.top && window.top.location && window.top.location.origin === location.origin) {
      return;
    }
    isThirdPartyFrame = true;
  } catch (_) {
    // SecurityError al leer window.top.location confirma iframe cross-origin (tercero).
    isThirdPartyFrame = true;
  }
  if (!isThirdPartyFrame) return;

  // 2. Preservar SSO y verificación anti-bot para no romper inicios de sesión legítimos.
  const host = (location.hostname || '').toLowerCase();
  const ssoAllow = [
    'accounts.google.com', 'appleid.apple.com', 'login.microsoftonline.com',
    'login.live.com', 'recaptcha.net', 'www.recaptcha.net',
    'hcaptcha.com', 'challenges.cloudflare.com', 'js.stripe.com'
  ];
  if (ssoAllow.some((d) => host === d || host.endsWith('.' + d))) return;

  // 3. Crear almacén efímero en memoria compatible con la interfaz Web Storage.
  function createEphemeralStorage() {
    const store = new Map();
    const api = {
      get length() { return store.size; },
      key(i) { return Array.from(store.keys())[i] ?? null; },
      getItem(k) { const key = String(k); return store.has(key) ? store.get(key) : null; },
      setItem(k, v) { store.set(String(k), String(v)); },
      removeItem(k) { store.delete(String(k)); },
      clear() { store.clear(); }
    };
    return new Proxy(api, {
      get(target, prop) {
        if (prop in target) return typeof target[prop] === 'function' ? target[prop].bind(target) : target[prop];
        return store.has(String(prop)) ? store.get(String(prop)) : undefined;
      },
      set(target, prop, value) {
        if (prop in target) return false;
        store.set(String(prop), String(value));
        return true;
      },
      deleteProperty(_, prop) { store.delete(String(prop)); return true; },
      ownKeys() { return Array.from(store.keys()); }
    });
  }

  try {
    const ephLocal = createEphemeralStorage();
    const ephSession = createEphemeralStorage();
    Object.defineProperty(window, 'localStorage', { get: () => ephLocal, configurable: true });
    Object.defineProperty(window, 'sessionStorage', { get: () => ephSession, configurable: true });
  } catch (_) {}

  // 4. En modo Estricto: aislar BroadcastChannel y CacheStorage para iframes cross-origin.
  ${strictMode ? '''
  try {
    if (window.BroadcastChannel) {
      window.BroadcastChannel = function NanoEphemeralBroadcastChannel(name) {
        this.name = String(name || '');
        this.onmessage = null;
        this.postMessage = function() {};
        this.close = function() {};
        this.addEventListener = function() {};
        this.removeEventListener = function() {};
      };
    }
    if (window.caches && window.caches.open) {
      window.caches.open = () => Promise.resolve({
        match: () => Promise.resolve(undefined),
        matchAll: () => Promise.resolve([]),
        put: () => Promise.resolve(),
        add: () => Promise.resolve(),
        addAll: () => Promise.resolve(),
        delete: () => Promise.resolve(false),
        keys: () => Promise.resolve([])
      });
    }
  } catch (_) {}
  ''' : ''}
})();
''';
}
