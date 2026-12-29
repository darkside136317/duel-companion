(() => {
  const post = (data) => fetch('/log', { method: 'POST', body: JSON.stringify(data) }).catch(() => {});
  const text = (value) => String(value?.stack ?? value).slice(0, 600);
  addEventListener('error', (e) => post({ kind: 'error', text: text(e.error ?? e.message ?? e.target?.src) }), true);
  addEventListener('unhandledrejection', (e) => post({ kind: 'rejection', text: text(e.reason) }));
  for (const level of ['log', 'warn', 'error']) {
    const show = console[level];
    console[level] = (...all) => { post({ kind: level, text: all.map(text).join(' ') }); show.apply(console, all); };
  }
  let first; let longest = 0; let last = performance.now();
  addEventListener('flutter-first-frame', () => { first = Math.round(performance.now()); }, { once: true });
  const frame = (now) => { longest = Math.max(longest, now - last); last = now; requestAnimationFrame(frame); };
  requestAnimationFrame(frame);
  const files = async () => {
    if (!(await indexedDB.databases()).some((d) => d.name === 'duel_companion')) return [];
    const database = await new Promise((done, fail) => {
      const request = indexedDB.open('duel_companion');
      request.onsuccess = () => done(request.result); request.onerror = fail;
    });
    const names = await new Promise((done, fail) => {
      const request = database.transaction('info').objectStore('info').getAllKeys();
      request.onsuccess = () => done(request.result); request.onerror = fail;
    });
    database.close();
    return names;
  };
  setInterval(async () => {
    const state = { kind: 'page', first, longest: Math.round(longest) };
    longest = 0;
    try {
      const inset = document.createElement('div');
      inset.style.cssText = 'position:fixed;visibility:hidden;padding:env(safe-area-inset-top) 0 env(safe-area-inset-bottom)';
      document.documentElement.append(inset);
      const style = getComputedStyle(inset);
      Object.assign(state, {
        width: innerWidth, height: innerHeight, screen: [screen.width, screen.height],
        insets: [style.paddingTop, style.paddingBottom],
        view: [Math.round(visualViewport.height), Math.round(visualViewport.offsetTop), visualViewport.scale, scrollY],
        standalone: matchMedia('(display-mode: standalone)').matches,
      });
      inset.remove();
      const names = await files();
      state.files = names.length;
      state.cards = names.includes('/data/cards.json');
      state.decks = names.filter((name) => name.startsWith('/decks/')).length;
      const kept = [];
      for (const name of await caches.keys()) kept.push([name, (await (await caches.open(name)).keys()).length]);
      state.caches = kept;
      state.worker = navigator.serviceWorker?.controller?.state ?? null;
      const room = await navigator.storage.estimate();
      state.room = [room.usage, room.quota];
      state.persisted = await navigator.storage.persisted();
    } catch (error) { state.problem = text(error); }
    post(state);
  }, 2000);
})();
