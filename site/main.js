// BendyFree site: scroll-driven lid close, live clock, and phone-friendly download buttons.
(function () {
  'use strict';

  var figure = document.querySelector('.figure');
  var lid = document.getElementById('lid');
  var wallpaperImg = document.getElementById('wallpaperImg');
  var shade = document.getElementById('shade');
  var reduced = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  // ── Footer year ──
  var yearEl = document.getElementById('year');
  if (yearEl) yearEl.textContent = new Date().getFullYear();

  // ── Clock on the illustrated screen ──
  var DAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  var MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  var dateEl = document.getElementById('clockDate');
  var timeEl = document.getElementById('clockTime');
  function updateClock() {
    var now = new Date();
    var h = now.getHours() % 12 || 12;
    var m = now.getMinutes();
    if (dateEl) dateEl.textContent = DAYS[now.getDay()] + ', ' + MONTHS[now.getMonth()] + ' ' + now.getDate();
    if (timeEl) timeEl.textContent = h + ':' + (m < 10 ? '0' : '') + m;
  }
  updateClock();
  setInterval(updateClock, 30000);

  // ── Toast ──
  var toast = document.getElementById('toast');
  var toastTimer;
  function showToast(text) {
    if (!toast) return;
    toast.textContent = text;
    toast.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { toast.classList.remove('show'); }, 2600);
  }

  // ── Phones and tablets can't run a Mac app: offer to send the link instead ──
  var ua = navigator.userAgent;
  var isTouchMacLike = /Macintosh/.test(ua) && navigator.maxTouchPoints > 1; // iPadOS reports as Mac
  var isMobile = /iPhone|iPad|iPod|Android/i.test(ua) || isTouchMacLike;
  if (isMobile) {
    var pageUrl = 'https://trybendyfree.in/';
    var canShare = typeof navigator.share === 'function';
    document.querySelectorAll('.js-download').forEach(function (btn) {
      btn.removeAttribute('download');
      btn.setAttribute('href', pageUrl);
      var label = btn.querySelector('.js-download-label');
      if (label) label.textContent = canShare ? 'Send to my Mac' : 'Copy link for my Mac';
      else btn.textContent = canShare ? 'Share' : 'Copy link';
      btn.addEventListener('click', function (e) {
        e.preventDefault();
        if (canShare) {
          navigator.share({ title: 'BendyFree', text: 'Free lid close effect for MacBook', url: pageUrl }).catch(function () {});
        } else if (navigator.clipboard) {
          navigator.clipboard.writeText(pageUrl).then(
            function () { showToast('Link copied. Open it on your Mac.'); },
            function () { showToast('Open trybendyfree.in on your Mac.'); }
          );
        } else {
          showToast('Open trybendyfree.in on your Mac.');
        }
      });
    });
    document.querySelectorAll('.js-download-meta').forEach(function (el) {
      el.textContent = 'BendyFree runs on Apple Silicon MacBooks. Send yourself the link.';
    });
  }

  // ── Scroll-driven lid close ──
  if (!figure || !lid || !wallpaperImg || !shade) return;

  var lead = 250;    // px: start closing this far before the figure reaches the top
  var travel = 400;  // px: scroll distance from open to fully closed
  var maxBlur = 14;  // px: blur radius when fully closed
  var anchor = 0;
  var current = 0;
  var target = 0;
  var running = false;

  function clamp01(v) { return Math.min(Math.max(v, 0), 1); }
  function smoothstep(t) { return t * t * (3 - 2 * t); }

  function computeAnchor() {
    // offsetTop is unaffected by the figure's transform and by scroll position.
    anchor = figure.offsetTop;
  }

  // Bounded window around the figure, so reopening never needs a scroll back to the top.
  function progress() {
    return clamp01((window.scrollY - (anchor - lead)) / travel);
  }

  function paint(raw) {
    var closeP = smoothstep(clamp01(raw / 0.85));
    var blurP = smoothstep(clamp01((raw - 0.15) / 0.85));
    if (!reduced) {
      // Stop short of 90deg so the closed lid still reads as a lid, not a line.
      lid.style.transform = 'perspective(8000px) rotateX(' + (-(closeP * 86)).toFixed(2) + 'deg)';
    }
    wallpaperImg.style.filter = blurP > 0.001 ? 'blur(' + (blurP * maxBlur).toFixed(2) + 'px)' : '';
    shade.style.opacity = (closeP * 0.25 + blurP * 0.45).toFixed(3);
  }

  // Only animate while moving toward the target; stop once settled to save CPU and battery.
  function frame() {
    current = reduced ? target : current + (target - current) * 0.1;
    if (Math.abs(target - current) < 0.0005) current = target;
    paint(current);
    if (current !== target) {
      requestAnimationFrame(frame);
    } else {
      running = false;
    }
  }

  function kick() {
    target = progress();
    if (!running && target !== current) {
      running = true;
      requestAnimationFrame(frame);
    }
  }

  function start() {
    computeAnchor();
    target = current = progress();
    paint(current);
    window.addEventListener('scroll', kick, { passive: true });
    window.addEventListener('resize', function () { computeAnchor(); kick(); }, { passive: true });
  }

  if (document.readyState === 'complete') start();
  else window.addEventListener('load', start);
})();
