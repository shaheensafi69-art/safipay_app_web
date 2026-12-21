// WebAuthn runs in the browser's secure context. The authenticator retains keys.
(() => {
  const decode = (s) => {
    const b = s.replace(/-/g, '+').replace(/_/g, '/');
    return Uint8Array.from(atob(b), c => c.charCodeAt(0));
  };
  const encode = (buffer) => {
    if (buffer == null) return null;
    let s = '';
    for (const byte of new Uint8Array(buffer)) s += String.fromCharCode(byte);
    return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  };
  const descriptors = (items) => items?.map(x => ({ ...x, id: decode(x.id) }));
  const serialize = (c) => {
    if (!c) throw new Error('No credential returned');
    if (typeof c.toJSON === 'function') return JSON.stringify(c.toJSON());
    const r = c.response;
    const response = { clientDataJSON: encode(r.clientDataJSON) };
    if ('attestationObject' in r) {
      response.attestationObject = encode(r.attestationObject);
      if (r.getTransports) response.transports = r.getTransports();
    } else {
      response.authenticatorData = encode(r.authenticatorData);
      response.signature = encode(r.signature);
      response.userHandle = encode(r.userHandle);
    }
    return JSON.stringify({ id: c.id, rawId: encode(c.rawId), type: c.type,
      authenticatorAttachment: c.authenticatorAttachment, response,
      clientExtensionResults: c.getClientExtensionResults() });
  };
  window.safiPasskeySupported = () => !!(window.isSecureContext && window.PublicKeyCredential && navigator.credentials);
  window.safiPasskeyCreate = async (json) => {
    const o = JSON.parse(json);
    const publicKey = { ...o, challenge: decode(o.challenge),
      user: { ...o.user, id: decode(o.user.id) },
      excludeCredentials: descriptors(o.excludeCredentials),
      authenticatorSelection: { ...o.authenticatorSelection,
        authenticatorAttachment: 'platform', residentKey: 'required', userVerification: 'required' } };
    return serialize(await navigator.credentials.create({ publicKey }));
  };
  window.safiPasskeyGet = async (json) => {
    const o = JSON.parse(json);
    const publicKey = { ...o, challenge: decode(o.challenge),
      allowCredentials: descriptors(o.allowCredentials), userVerification: 'required' };
    return serialize(await navigator.credentials.get({ publicKey }));
  };
})();
