// Kehyssuojaus: GitHub Pages ei anna asettaa X-Frame-Optionsia eikä meta-CSP tue frame-ancestorsia, joten toisen
// sivuston kehyksessä sivu piilotetaan ja tilalle tulee linkki, joka avaa sen omaan ikkunaan (clickjacking).
(function () {
  if (window.top === window.self) return;
  // Selainversion ?lang=en voittaa (yötesti 5.12.: kehyksessä linkki oli suomeksi suomenkielisessä selaimessa).
  var q = /[?&]lang=([a-z]+)/.exec(window.location.search);
  var kieli = q ? q[1] : document.documentElement.lang === 'en' ? 'en' : (navigator.language || 'fi').slice(0, 2);
  var en = kieli !== 'fi' && kieli !== 'se';
  document.documentElement.classList.add('kehyksessa');
  function nayta() {
    var a = document.createElement('a');
    a.href = window.location.href;
    a.target = '_top';
    a.rel = 'noopener';
    a.className = 'kehyslinkki';
    a.textContent = en ? 'Open Gievra in its own window' : 'Avaa Gievra omassa ikkunassaan';
    document.body.appendChild(a);
  }
  if (document.body) nayta();
  else document.addEventListener('DOMContentLoaded', nayta);
})();
