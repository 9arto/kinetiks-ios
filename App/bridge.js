/* Pont Kinetiks ↔ coque iPhone. Injecté par l'appli native ; le site n'est pas modifié. */
(() => {
  const post = (m) => window.webkit.messageHandlers.shell.postMessage(m);
  const $ = (id) => document.getElementById(id);
  if (!window.K || !K.app) return;

  // Éléments web remplacés par de vrais composants Apple.
  const st = document.createElement('style');
  st.textContent = `
    .bottom-nav { display: none !important; }
    #avatarBtn { visibility: hidden !important; }
    body:not(.live) .timer-pill { display: none !important; }
    body:not(.live) .container { padding-bottom: calc(env(safe-area-inset-bottom) + 130px) !important; }`;
  document.head.appendChild(st);

  let last = '';
  const state = () => {
    const p = K.profiles.active();
    const open = (id) => !!($(id) && $(id).classList.contains('open'));
    const rest = $('restOverlay');
    const live = document.body.classList.contains('live');
    const t = K.state.tab;
    return {
      type: 'state',
      tab: t === 'seance' ? 'programme' : t,
      tabs: K.app.navList(p).map((x) => x[0]),
      covered: !p || live || open('sheetBackdrop') || open('onboarding') || !!(rest && !rest.hidden),
      letter: p ? p.name.charAt(0).toUpperCase() : 'K',
      theme: K.theme.get(),
      rest: $('timerPill').classList.contains('visible') && !live ? $('timerDisplay').textContent : '',
      // Kinetiks v0.35 : séance réduite, toucher le bandeau ramène dans la séance.
      session: $('timerPill').classList.contains('ses')
    };
  };
  const send = () => {
    const s = state(), k = JSON.stringify(s);
    if (k === last) return;
    last = k;
    post(s);
  };
  let queued = false;
  const later = () => { if (queued) return; queued = true; setTimeout(() => { queued = false; send(); }, 16); };
  new MutationObserver(later).observe(document.documentElement, {
    subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: ['class', 'hidden', 'data-theme']
  });

  // Vraies vibrations de l'iPhone.
  K.ui.haptic = () => post({ type: 'haptic' });

  window.KShell = {
    tab(id) { if (K.state.tab === id) window.scrollTo({ top: 0, behavior: 'smooth' }); else switchTab(id); },
    profile() { toggleProfile(); },
    rest() { (K.timer.openPill || K.timer.expand).call(K.timer); },
    skip() { K.timer.skip(); }
  };
  send();
})();
