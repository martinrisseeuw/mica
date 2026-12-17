// Run only in the disposable localhost browser test, with no permission grants.
(async () => {
  document.title = 'Dora capability checks';
  const video = document.createElement('video');
  const audio = document.createElement('audio');
  const types = {
    h264: 'video/mp4; codecs="avc1.42E01E"',
    hevc: 'video/mp4; codecs="hvc1.1.6.L93.B0"',
    av1: 'video/mp4; codecs="av01.0.05M.08"',
    vp8: 'video/webm; codecs="vp8"', vp9: 'video/webm; codecs="vp9"',
    aac: 'audio/mp4; codecs="mp4a.40.2"', mp3: 'audio/mpeg',
    opus: 'audio/ogg; codecs="opus"', vorbis: 'audio/ogg; codecs="vorbis"',
    flac: 'audio/flac', pcm: 'audio/wav; codecs="1"',
    ac3: 'audio/mp4; codecs="ac-3"', eac3: 'audio/mp4; codecs="ec-3"'
  };
  const result = {
    engine: navigator.userAgent,
    secureContext: isSecureContext,
    codecs: Object.fromEntries(Object.entries(types).map(([name, type]) =>
      [name, (type.startsWith('audio') ? audio : video).canPlayType(type)])),
    mediaSource: Object.fromEntries(Object.entries(types).map(([name, type]) =>
      [name, typeof MediaSource !== 'undefined' && MediaSource.isTypeSupported(type)])),
    css: Object.fromEntries(Object.entries({grid:'display:grid', subgrid:'grid-template-columns:subgrid',
      containerQueries:'container-type:inline-size', has:'selector(:has(*))',
      nesting:'selector(&)', colorP3:'color:color(display-p3 1 0 0)'}).map(([name, value]) =>
        [name, CSS.supports(value.startsWith('selector(') ? value : '(' + value + ')')])),
    apiPresence: {
      webRTC: typeof RTCPeerConnection === 'function',
      cameraMicrophone: typeof navigator.mediaDevices?.getUserMedia === 'function',
      screenCapture: typeof navigator.mediaDevices?.getDisplayMedia === 'function',
      geolocation: 'geolocation' in navigator,
      notifications: typeof Notification === 'function',
      webAuthn: typeof PublicKeyCredential === 'function',
      filePicker: typeof showOpenFilePicker === 'function',
      directoryPicker: typeof showDirectoryPicker === 'function',
      webUSB: 'usb' in navigator, webBluetooth: 'bluetooth' in navigator,
      webHID: 'hid' in navigator, webSerial: 'serial' in navigator,
      clipboard: 'clipboard' in navigator, webCodecs: typeof VideoDecoder === 'function',
      webTransport: typeof WebTransport === 'function',
      fullscreen: document.fullscreenEnabled, pictureInPicture: document.pictureInPictureEnabled,
      pdfViewer: navigator.pdfViewerEnabled
    },
    operations: {}, images: {}, drm: {}, playback: {}
  };
  const attempt = async (name, operation) => {
    try { result.operations[name] = await operation(); }
    catch (error) { result.operations[name] = {error: error.name, message: error.message}; }
  };
  await attempt('webAssembly', async () => { await WebAssembly.instantiate(new Uint8Array([0,97,115,109,1,0,0,0])); return true; });
  await attempt('webCrypto', async () => (await crypto.subtle.digest('SHA-256', new Uint8Array([1]))).byteLength === 32);
  await attempt('localStorage', async () => {
    localStorage.setItem('dora-probe', 'ok'); const ok = localStorage.getItem('dora-probe') === 'ok';
    localStorage.removeItem('dora-probe'); return ok;
  });
  await attempt('indexedDB', () => new Promise((resolve, reject) => {
    const request = indexedDB.open('dora-probe', 1);
    request.onupgradeneeded = () => request.result.createObjectStore('test');
    request.onerror = () => reject(request.error);
    request.onsuccess = () => {
      const db = request.result, transaction = db.transaction('test', 'readwrite');
      transaction.objectStore('test').put('ok', 'key');
      transaction.oncomplete = () => {
        const read = db.transaction('test').objectStore('test').get('key');
        read.onsuccess = () => { db.close(); indexedDB.deleteDatabase('dora-probe'); resolve(read.result === 'ok'); };
        read.onerror = () => { db.close(); reject(read.error); };
      };
      transaction.onerror = () => { db.close(); reject(transaction.error); };
    };
  }));
  await attempt('serviceWorker', async () => {
    const registration = await navigator.serviceWorker.register('/probe-worker.js');
    await navigator.serviceWorker.ready; return registration.unregister();
  });
  await attempt('cacheStorage', async () => {
    const cache = await caches.open('dora-probe'); await cache.put('/cache-probe', new Response('ok'));
    const ok = await (await cache.match('/cache-probe')).text() === 'ok';
    await caches.delete('dora-probe'); return ok;
  });
  for (const type of ['webgl', 'webgl2']) await attempt(type, async () => {
    const context = document.createElement('canvas').getContext(type);
    if (context) context.getExtension('WEBGL_lose_context')?.loseContext(); return !!context;
  });
  await attempt('webGPUAdapter', async () => !!(await navigator.gpu?.requestAdapter()));
  await attempt('platformAuthenticatorAvailable', async () =>
    typeof PublicKeyCredential === 'function' && PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable());
  const canvas = document.createElement('canvas'); canvas.width = canvas.height = 2;
  canvas.getContext('2d').fillRect(0, 0, 2, 2);
  const samples = Object.fromEntries(['png','jpeg','webp'].map(format => [format, canvas.toDataURL('image/' + format)]));
  samples.svg = 'data:image/svg+xml,' + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="2" height="2"><rect width="2" height="2"/></svg>');
  samples.gif = 'data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7';
  for (const [format, source] of Object.entries(samples)) {
    const image = new Image(); image.src = source;
    try { await image.decode(); result.images[format] = image.naturalWidth > 0 && source.startsWith('data:image/' + format); }
    catch { result.images[format] = false; }
  }
  result.images.avifDecoderAdvertised = typeof ImageDecoder !== 'undefined' && await ImageDecoder.isTypeSupported('image/avif');
  result.images.jxlDecoderAdvertised = typeof ImageDecoder !== 'undefined' && await ImageDecoder.isTypeSupported('image/jxl');
  for (const format of ['heic','heif','tiff']) result.images[format + 'DecoderAdvertised'] =
    typeof ImageDecoder !== 'undefined' && await ImageDecoder.isTypeSupported('image/' + format);
  for (const system of ['com.widevine.alpha', 'org.w3.clearkey']) {
    try {
      await navigator.requestMediaKeySystemAccess(system, [{initDataTypes:['webm'],
        videoCapabilities:[{contentType:'video/webm; codecs="vp9"'}]}]);
      result.drm[system] = 'available';
    } catch (error) { result.drm[system] = error.name; }
  }
  for (const [name, source] of Object.entries({h264_aac:'/media/h264-aac.mp4', vp9_opus:'/media/vp9-opus.webm'})) {
    result.playback[name] = await new Promise(resolve => {
      const player = document.createElement('video');
      player.muted = true; player.autoplay = true; player.playsInline = true;
      let settled = false;
      const finish = state => {
        if (settled) return; settled = true; clearTimeout(timer);
        const data = {state, currentTime:player.currentTime, width:player.videoWidth,
          errorCode:player.error?.code ?? null, error:player.error?.message ?? null};
        player.pause(); player.removeAttribute('src'); player.load(); player.remove(); resolve(data);
      };
      const timer = setTimeout(() => finish('timeout'), 8000);
      player.addEventListener('error', () => finish('error'), {once:true});
      player.addEventListener('timeupdate', () => { if (player.currentTime > 0.05) finish('playing'); });
      player.src = source; document.body.appendChild(player);
    });
  }
  await fetch('/capabilities-report', {method:'POST', headers:{'Content-Type':'application/json'}, body:JSON.stringify(result)});
  document.title = 'Searchlight fixture';
})().catch(async error => {
  await fetch('/capabilities-report', {method:'POST', body:JSON.stringify({probeError:error.stack || String(error)})});
  document.title = 'Searchlight fixture';
});
