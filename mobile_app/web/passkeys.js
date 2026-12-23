// WebAuthn runs in the browser's secure context. The authenticator retains keys.
(() => {
  const decode = (s) => {
    if (!s) return new Uint8Array(0);
    const pad = s.length % 4 === 0 ? '' : '='.repeat(4 - (s.length % 4));
    const b = (s + pad).replace(/-/g, '+').replace(/_/g, '/');
    return Uint8Array.from(atob(b), (c) => c.charCodeAt(0));
  };
  const encode = (buffer) => {
    if (buffer == null) return null;
    let s = '';
    for (const byte of new Uint8Array(buffer)) s += String.fromCharCode(byte);
    return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  };
  const descriptors = (items) =>
    items?.map((x) => ({ ...x, id: decode(x.id) }));

  const serialize = (c) => {
    if (!c) throw new Error('No credential returned');
    if (typeof c.toJSON === 'function') {
      return JSON.stringify(c.toJSON());
    }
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
    return JSON.stringify({
      id: c.id,
      rawId: encode(c.rawId),
      type: c.type,
      authenticatorAttachment: c.authenticatorAttachment,
      response,
      clientExtensionResults: c.getClientExtensionResults(),
    });
  };

  window.safiPasskeySupported = () =>
    !!(
      window.isSecureContext &&
      window.PublicKeyCredential &&
      navigator.credentials
    );

  window.safiPasskeyCreate = async (json) => {
    const parsed = JSON.parse(json);
    const o = parsed.publicKey || parsed;
    let publicKey;
    if (typeof PublicKeyCredential.parseCreationOptionsFromJSON === 'function') {
      publicKey = PublicKeyCredential.parseCreationOptionsFromJSON(o);
    } else {
      publicKey = {
        ...o,
        challenge: decode(o.challenge),
        user: { ...o.user, id: decode(o.user.id) },
        excludeCredentials: descriptors(o.excludeCredentials),
        authenticatorSelection: {
          residentKey: 'preferred',
          userVerification: 'preferred',
          ...(o.authenticatorSelection || {}),
        },
      };
    }
    const cred = await navigator.credentials.create({ publicKey });
    return serialize(cred);
  };

  window.safiPasskeyGet = async (json) => {
    const parsed = JSON.parse(json);
    const o = parsed.publicKey || parsed;
    let publicKey;
    if (typeof PublicKeyCredential.parseRequestOptionsFromJSON === 'function') {
      publicKey = PublicKeyCredential.parseRequestOptionsFromJSON(o);
    } else {
      publicKey = {
        ...o,
        challenge: decode(o.challenge),
        allowCredentials: descriptors(o.allowCredentials),
        userVerification: o.userVerification || 'preferred',
      };
    }
    const cred = await navigator.credentials.get({ publicKey });
    return serialize(cred);
  };
})();
