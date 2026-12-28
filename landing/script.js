// Enhancements for the landing site. Without this file the pages still read
// and work: every phone shows its first screen and every section is visible.
(function () {
  var still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  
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

  // ── The header turns solid once the page moves ───────────────────────
  var top = document.querySelector('.top');
  if (top) {
    var mark = function () { top.classList.toggle('moved', window.scrollY > 24); };
    window.addEventListener('scroll', mark, { passive: true });
    mark();
  }

  // ── The phone at the top: a small working Today ──────────────────────
  var demo = document.querySelector('[data-demo]');
  if (demo) {
    var deck = demo.querySelector('[data-deck]');
    var waiting = Array.prototype.slice.call(deck.querySelectorAll('[data-name]'));
    var everyone = waiting.slice();
    var end = demo.querySelector('[data-end]');
    var toast = demo.querySelector('[data-toast]');
    var leftLabel = demo.querySelector('[data-left]');
    var leftDots = demo.querySelectorAll('[data-dots] i');
    var left = 4; // the picture shows a member who has sent one proposal today
    var busy = false;
    var toastTimer = null;
    demo.classList.add('demo-invite');

    var showLeft = function () {
      leftLabel.textContent = left + ' left today';
      leftDots.forEach(function (dot, i) { dot.classList.toggle('on', i < left); });
    };
    var say = function (text) {
      toast.textContent = text;
      toast.classList.add('show');
      clearTimeout(toastTimer);
      toastTimer = setTimeout(function () { toast.classList.remove('show'); }, 1900);
    };
    var place = function (card, name) {
      card.style.transition = 'none';
      card.classList.remove('is-current', 'is-gone', 'is-sent');
      if (name) card.classList.add(name);
      void card.offsetHeight; // apply the jump before turning transitions back on
      card.style.transition = '';
    };
    // The first card leaves; `keep` puts it at the back, as a swipe does.
    var leave = function (how, keep) {
      if (busy || !waiting.length) return;
      busy = true;
      var card = waiting.shift();
      if (keep) waiting.push(card);
      card.classList.remove('is-current');
      card.classList.add(how);
      if (waiting.length) waiting[0].classList.add('is-current');
      else { end.classList.add('on'); demo.classList.add('demo-over'); }
      setTimeout(function () { if (keep && waiting[0] !== card) place(card); busy = false; }, still ? 0 : 580);
    };
    var name = function () { return waiting.length ? waiting[0].getAttribute('data-name') : ''; };

    // It moves by itself through the examples once, then waits for the visitor.
    var touched = false;
    var turns = 3;
    if (!still) {
      var auto = setInterval(function () {
        if (touched || !turns) { clearInterval(auto); return; }
        if (demo.getBoundingClientRect().bottom < 0 || document.hidden) return;
        turns--;
        leave('is-gone', true);
      }, 3600);
    }

    demo.addEventListener('click', function (e) {
      var button = e.target.closest('[data-act]');
      if (!button) return;
      touched = true;
      demo.classList.remove('demo-invite');
      var act = button.getAttribute('data-act');
      if (act === 'again') {
        waiting = everyone.slice();
        waiting.forEach(function (card, i) { place(card, i ? '' : 'is-current'); });
        end.classList.remove('on');
        demo.classList.remove('demo-over');
        left = 4;
        showLeft();
        return;
      }
      if (busy) return;
      if (act === 'propose') {
        left--;
        showLeft();
        say('Proposal sent to ' + name());
        leave('is-sent', false);
      } else {
        leave('is-gone', false);
      }
    });

    // Swipe up for the next one, as in the app.
    var startY = null;
    deck.addEventListener('pointerdown', function (e) { startY = e.clientY; });
    deck.addEventListener('pointerup', function (e) {
      if (startY !== null && startY - e.clientY > 36 && waiting.length > 1) { touched = true; leave('is-gone', true); }
      startY = null;
    });
    deck.addEventListener('pointercancel', function () { startY = null; });
  }

  // ── Home: the phone beside the story shows the step in the middle ─────
  var tale = document.querySelector('[data-tale]');
  if (tale) {
    var pictures = tale.querySelectorAll('[data-tale-screens] img');
    var steps = Array.prototype.slice.call(tale.querySelectorAll('[data-tale-step]'));
    var showStep = function (n) {
      steps.forEach(function (step, i) { step.classList.toggle('on', i === n); });
      pictures.forEach(function (picture, i) { picture.classList.toggle('on', i === n); });
    };
    var taleQueued = false;
    var nearest = function () {
      taleQueued = false;
      var best = 0;
      var gap = Infinity;
      steps.forEach(function (step, i) {
        var r = step.getBoundingClientRect();
        var d = Math.abs(r.top + r.height / 2 - window.innerHeight / 2);
        if (d < gap) { gap = d; best = i; }
      });
      showStep(best);
    };
    window.addEventListener('scroll', function () {
      if (!taleQueued) { taleQueued = true; requestAnimationFrame(nearest); }
    }, { passive: true });
    window.addEventListener('resize', nearest);
    nearest();
  }

  // ── Home: one yes is a secret, two open the door ─────────────────────
  var yes = document.querySelector('[data-yes]');
  if (yes) {
    var said = { sara: false, yusuf: false };
    var names = { sara: 'Sara', yusuf: 'Yusuf' };
    var result = yes.querySelector('[data-yes-result]');
    var again = yes.querySelector('[data-yes-again]');
    var draw = function () {
      var both = said.sara && said.yusuf;
      Object.keys(said).forEach(function (who) {
        var other = names[who === 'sara' ? 'yusuf' : 'sara'];
        yes.querySelector(who === 'sara' ? '.yes-l' : '.yes-r').classList.toggle('said', said[who]);
        var button = yes.querySelector('[data-yes-by="' + who + '"]');
        button.setAttribute('aria-pressed', String(said[who]));
        button.textContent = said[who] ? 'You said yes' : 'Say yes';
        yes.querySelector('[data-yes-text="' + who + '"]').textContent = said[who]
          ? 'Only you can see this. ' + other + ' is not told.'
          : 'Do you want to go ahead?';
      });
      yes.classList.toggle('both', both);
      yes.classList.toggle('any', said.sara || said.yusuf);
      if (both) result.textContent = 'Alhamdulillah.\nYou have both said yes.';
      else if (said.sara || said.yusuf) {
        var quiet = said.sara ? 'Yusuf' : 'Sara';
        result.textContent = quiet + '’s phone has not changed. If ' + quiet + ' says no, or never answers, this yes stays private.';
      } else result.textContent = 'Nobody has answered yet.';
    };
    draw();
    yes.querySelectorAll('[data-yes-by]').forEach(function (button) {
      button.addEventListener('click', function () {
        var who = button.getAttribute('data-yes-by');
        said[who] = !said[who];
        draw();
        if (said.sara && said.yusuf) again.focus({ preventScroll: true });
      });
    });
    again.addEventListener('click', function () {
      said = { sara: false, yusuf: false };
      draw();
      yes.querySelector('[data-yes-by="sara"]').focus({ preventScroll: true });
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

  }

  var year = document.querySelector('[data-year]');
  if (year) year.textContent = String(new Date().getFullYear());
})();
