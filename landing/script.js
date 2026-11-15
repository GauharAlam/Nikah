// Enhancements for the landing page. Without this file the page still reads
// and works: the phone shows its first profile and every section is visible.
(function () {
  var still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var finePointer = window.matchMedia('(pointer: fine)').matches;

  // ── Mobile menu ───────────────────────────────────────────────────────
  var menu = document.querySelector('.menu-btn');
  var nav = document.getElementById('nav');
  if (menu && nav) {
    var setOpen = function (open) {
      nav.classList.toggle('open', open);
      menu.setAttribute('aria-expanded', String(open));
    };
    menu.addEventListener('click', function () { setOpen(menu.getAttribute('aria-expanded') !== 'true'); });
    nav.addEventListener('click', function (e) { if (e.target.closest('a')) setOpen(false); });
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape' && nav.classList.contains('open')) { setOpen(false); menu.focus(); }
    });
  }

  // ── Sections fade in as they arrive ──────────────────────────────────
  var reveals = document.querySelectorAll('.reveal');
  if (still || !('IntersectionObserver' in window)) {
    reveals.forEach(function (el) { el.classList.add('in'); });
  } else {
    var seen = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) { entry.target.classList.add('in'); seen.unobserve(entry.target); }
      });
    }, { rootMargin: '0px 0px -8% 0px' });
    reveals.forEach(function (el) { seen.observe(el); });
  }

  // ── The hero phone: it rises once, then follows the pointer ──────────
  var tilt = document.querySelector('[data-tilt]');
  var hero = document.querySelector('.hero');
  if (tilt) {
    // After the opening, the tilt is driven by CSS variables alone.
    tilt.addEventListener('animationend', function (e) {
      if (e.target === tilt) tilt.style.animation = 'none';
    });
    if (!still && finePointer && hero) {
      hero.addEventListener('pointermove', function (e) {
        var r = hero.getBoundingClientRect();
        var x = (e.clientX - r.left) / r.width - 0.5;
        var y = (e.clientY - r.top) / r.height - 0.5;
        tilt.style.setProperty('--ry', (x * 26 - 4).toFixed(2) + 'deg');
        tilt.style.setProperty('--rx', (8 - y * 14).toFixed(2) + 'deg');
      });
      hero.addEventListener('pointerleave', function () {
        tilt.style.removeProperty('--ry');
        tilt.style.removeProperty('--rx');
      });
    }
  }

  // ── The deck: example profiles slide up like reels ───────────────────
  var deck = document.querySelector('[data-deck]');
  if (deck) {
    var cards = Array.prototype.slice.call(deck.querySelectorAll('.d-card'));
    var toast = document.querySelector('[data-toast]');
    var sentLabel = document.querySelector('[data-sent]');
    var current = 0;
    var sent = 0;
    var busy = false;
    var toastTimer = null;
    cards[0].classList.add('is-current');

    var settle = function (card, classes) {
      card.style.transition = 'none';
      card.classList.remove('is-current', 'is-gone');
      classes.forEach(function (c) { card.classList.add(c); });
      void card.offsetHeight; // apply the jump before turning transitions back on
      card.style.transition = '';
    };

    var next = function () {
      if (busy) return;
      busy = true;
      var from = cards[current];
      current = (current + 1) % cards.length;
      var to = cards[current];
      settle(to, []); // start below, out of sight
      from.classList.remove('is-current');
      from.classList.add('is-gone');
      to.classList.add('is-current');
      setTimeout(function () { settle(from, []); busy = false; }, still ? 0 : 600);
    };

    var say = function (text) {
      if (!toast) return;
      toast.textContent = text;
      toast.classList.add('show');
      clearTimeout(toastTimer);
      toastTimer = setTimeout(function () { toast.classList.remove('show'); }, 1800);
    };

    // Autoplay until the visitor takes over, and only while the hero is on screen.
    var auto = null;
    var visible = true;
    var userAt = 0;
    var tick = function () {
      if (visible && Date.now() - userAt > 9000) next();
    };
    if (!still) {
      setTimeout(function () { auto = setInterval(tick, 3200); }, 3400);
      if ('IntersectionObserver' in window) {
        new IntersectionObserver(function (entries) { visible = entries[0].isIntersecting; }).observe(deck);
      }
    }
    var touched = function () { userAt = Date.now(); };

    document.querySelectorAll('[data-act]').forEach(function (button) {
      button.addEventListener('click', function () {
        touched();
        var name = cards[current].getAttribute('data-name');
        var act = button.getAttribute('data-act');
        if (act === 'propose') {
          if (sent >= 5) { say('Daily limit reached in this example'); return; }
          sent++;
          if (sentLabel) sentLabel.textContent = sent + '/5 proposals sent';
          say('Proposal sent to ' + name);
        } else if (act === 'contact') {
          say('Request sent. ' + name + ' decides');
        }
        setTimeout(next, act === 'pass' ? 0 : 700);
      });
    });

    // Swipe up on the card, or press the arrow keys, for the next profile.
    deck.setAttribute('tabindex', '0');
    deck.setAttribute('aria-label', 'Example profiles. Swipe up or press the up arrow for the next one');
    var startY = null;
    deck.addEventListener('pointerdown', function (e) { startY = e.clientY; touched(); });
    deck.addEventListener('pointerup', function (e) {
      if (startY !== null && startY - e.clientY > 36) next();
      startY = null;
    });
    deck.addEventListener('pointercancel', function () { startY = null; });
    deck.addEventListener('keydown', function (e) {
      if (e.key === 'ArrowUp' || e.key === 'ArrowDown') { e.preventDefault(); touched(); next(); }
    });
  }

  // ── Inside the app: the screen follows the scroll ────────────────────
  var story = document.querySelector('[data-story]');
  if (story) {
    var screens = story.querySelectorAll('[data-screen]');
    var callouts = story.querySelectorAll('[data-step]');
    var dots = story.querySelectorAll('[data-dot]');
    var storyPhone = story.querySelector('.phone-story');
    var angles = [-10, 9, -7, 10];
    var shown = -1;
    var show = function (step) {
      if (step === shown) return;
      shown = step;
      screens.forEach(function (s) { s.classList.toggle('on', Number(s.getAttribute('data-screen')) === step); });
      callouts.forEach(function (c) { c.classList.toggle('on', Number(c.getAttribute('data-step')) === step); });
      dots.forEach(function (d) { d.classList.toggle('on', Number(d.getAttribute('data-dot')) === step); });
      if (storyPhone && !still) storyPhone.style.setProperty('--sy', angles[step] + 'deg');
    };
    var queued = false;
    var update = function () {
      queued = false;
      var r = story.getBoundingClientRect();
      var span = r.height - window.innerHeight;
      var p = span > 0 ? Math.min(1, Math.max(0, -r.top / span)) : 0;
      show(Math.min(3, Math.floor(p * 4)));
    };
    window.addEventListener('scroll', function () {
      if (!queued) { queued = true; requestAnimationFrame(update); }
    }, { passive: true });
    window.addEventListener('resize', update);
    update();

    // The closing band shows the same phone, still.
    var band = document.querySelector('[data-band-phone]');
    if (band && storyPhone) {
      var copy = storyPhone.cloneNode(true);
      copy.classList.remove('phone-story');
      band.appendChild(copy);
    }
  }

  var year = document.querySelector('[data-year]');
  if (year) year.textContent = String(new Date().getFullYear());
})();
