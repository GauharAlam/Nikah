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

  // ── Gold stars: an eight-pointed lattice, lit by the pointer and by waves ──
  function sky(canvas, strong) {
    var box = canvas.parentElement, c = canvas.getContext('2d');
    var hover = matchMedia('(hover: hover)').matches;
    var w, h, R = 30, star, waves = [], seen = false, raf = 0, last = 0;
    var light = { x: 0, y: 0, tx: 0, ty: 0, until: 0 };
    function size() {
      var d = Math.min(devicePixelRatio || 1, 1.5);
      w = box.clientWidth; h = box.clientHeight;
      canvas.width = w * d; canvas.height = h * d; c.setTransform(d, 0, 0, d, 0, 0);
      R = w < 700 ? 24 : 30; star = new Path2D();
      [R, R * 0.42].forEach(function (r) {
        for (var i = 0; i < 16; i++) {
          var a = i * Math.PI / 8, q = i % 2 ? r * 0.7654 : r;
          star[i ? 'lineTo' : 'moveTo'](q * Math.cos(a), q * Math.sin(a));
        }
        star.closePath();
      });
      if (!light.x) { light.x = light.tx = w * 0.74; light.y = light.ty = h * 0.45; }
      draw(performance.now());
    }
    function draw(now) {
      if (now > light.until) { // nobody is pointing: the light wanders
        light.tx = w * (0.62 + 0.3 * Math.sin(now / 5200)); light.ty = h * (0.45 + 0.3 * Math.cos(now / 6900));
      }
      light.x += (light.tx - light.x) * 0.05; light.y += (light.ty - light.y) * 0.05;
      waves = waves.filter(function (v) { return now - v.t < 2600; });
      c.clearRect(0, 0, w, h); c.strokeStyle = '#E3AC45'; c.lineWidth = 0.9;
      var reach = Math.min(420, w * 0.6);
      // Only the rows on the screen.
      var above = -box.getBoundingClientRect().top;
      for (var y = Math.max(0, Math.floor((above - R) / (2 * R)) * 2 * R); y < Math.min(h + R, above + innerHeight + R); y += 2 * R) for (var x = (w / 2) % (2 * R) - 2 * R; x < w + R; x += 2 * R) {
        var near = Math.max(0, 1 - Math.hypot(x - light.x, y - light.y) / reach);
        var a = (0.035 + 0.3 * near * near) * strong;
        waves.forEach(function (v) {
          var age = (now - v.t) / 2600, off = Math.abs(Math.hypot(x - v.x, y - v.y) - age * Math.max(w, h) * 0.85);
          if (off < 110) a += (1 - off / 110) * (1 - age) * 0.95;
        });
        c.globalAlpha = Math.min(a, 1); c.translate(x, y); c.stroke(star); c.translate(-x, -y);
      }
      c.globalAlpha = 1;
    }
    function loop(now) {
      if (!seen) { raf = 0; return; }
      if (now - last > (waves.length || hover ? 30 : 64)) { last = now; draw(now); }
      raf = requestAnimationFrame(loop);
    }
    new ResizeObserver(size).observe(box); size();
    if (!still) {
      new IntersectionObserver(function (e) { seen = e[0].isIntersecting; if (seen && !raf) raf = requestAnimationFrame(loop); }).observe(box);
      box.addEventListener('pointermove', function (e) {
        if (e.pointerType === 'touch') return;
        var r = box.getBoundingClientRect(); light.tx = e.clientX - r.left; light.ty = e.clientY - r.top; light.until = performance.now() + 2500;
      });
    }
    return function (el) { // a ring of light from the middle of [el]
      if (still) return;
      var r = box.getBoundingClientRect(), m = el.getBoundingClientRect();
      waves.push({ x: m.left - r.left + m.width / 2, y: m.top - r.top + m.height / 2, t: performance.now() });
    };
  }
  var skies = new Map();
  if (window.Path2D && window.ResizeObserver && 'IntersectionObserver' in window) {
    // The pages with a light title get a quieter sky; the legal pages get none.
    document.querySelectorAll('.page-hero:not(.page-hero-legal)').forEach(function (el) {
      var canvas = document.createElement('canvas');
      canvas.className = 'sky'; canvas.setAttribute('aria-hidden', 'true'); el.prepend(canvas);
      sky(canvas, 1.5);
    });
    document.querySelectorAll('[data-sky]').forEach(function (canvas) { skies.set(canvas.parentElement, sky(canvas, 1)); });
  }
  var wave = function (section, from) { if (skies.has(section)) skies.get(section)(from); };

  // ── The logo is written, right to left, and the gold stroke closes it ──
  var ease = function (t) { return t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2; };
  function pen(mark) {
    var nib = mark.querySelector('.nib'), strokes = mark.querySelectorAll('[data-pen]');
    strokes.forEach(function (p) { p.style.strokeDasharray = '1 1.2'; p.style.strokeDashoffset = 1; });
    var draw = function (stroke, ms, done) {
      var start = performance.now(), length = stroke.getTotalLength();
      (function step(now) {
        var t = Math.min(1, Math.max(0, now - start) / ms), p = ease(t), at = stroke.getPointAtLength(p * length);
        stroke.style.strokeDashoffset = 1 - p;
        nib.setAttribute('cx', at.x); nib.setAttribute('cy', at.y); nib.style.opacity = t < 1 ? 1 : 0;
        if (t < 1) requestAnimationFrame(step); else done();
      })(start);
    };
    return {
      finish: function () { mark.classList.add('written', 'whole-on'); },
      write: function (done) {
        draw(strokes[0], 1500, function () {
          mark.classList.add('written');
          draw(strokes[1], 750, function () { mark.classList.add('whole-on'); done(); });
        });
      },
    };
  }

  // ── Home: the opening. Once in a visit, and again on a refresh ───────
  var root = document.documentElement;
  var hero = document.querySelector('[data-opening]');
  if (hero) {
    var heroMark = hero.querySelector('[data-mark]');
    var heroPen = pen(heroMark);
    var visit = performance.getEntriesByType && performance.getEntriesByType('navigation')[0];
    var before = false;
    try { before = sessionStorage.getItem('opened') === '1'; sessionStorage.setItem('opened', '1'); } catch (e) { /* private mode */ }
    if (still || (before && !(visit && visit.type === 'reload'))) {
      heroPen.finish(); root.classList.add('seen', 'settled');
    } else {
      root.classList.add('play');
      heroPen.write(function () { wave(hero, heroMark); setTimeout(function () { root.classList.add('settled'); }, 260); });
    }
    // The phone leans towards the pointer.
    var tilt = hero.querySelector('[data-tilt]');
    if (!still && matchMedia('(hover: hover)').matches) {
      hero.addEventListener('pointermove', function (e) {
        var r = tilt.getBoundingClientRect();
        tilt.style.setProperty('--ry', ((e.clientX - r.left - r.width / 2) / innerWidth * 16).toFixed(2) + 'deg');
        tilt.style.setProperty('--rx', (-(e.clientY - r.top - r.height / 2) / innerHeight * 10).toFixed(2) + 'deg');
      });
    }
  }

  // ── The download section: the word is written when it comes into view ─
  var bandEnd = document.querySelector('.band-end');
  if (bandEnd) {
    var endMark = bandEnd.querySelector('[data-mark]'), endPen = pen(endMark);
    if (still || !('IntersectionObserver' in window)) { endPen.finish(); bandEnd.classList.add('in'); }
    else new IntersectionObserver(function (entries, me) {
      if (!entries[0].isIntersecting) return;
      me.disconnect(); bandEnd.classList.add('in');
      endPen.write(function () { wave(bandEnd.closest('.band'), endMark); });
    }, { threshold: 0.35 }).observe(bandEnd);
  }

  // ── Home: the biodata goes from phone to phone, then back into the app ─
  var leak = document.querySelector('[data-leak]');
  if (leak && !still) {
    var sheets = leak.querySelector('.sheets'), leakQueued = false;
    var part = function (p, from, to) { return ease(Math.min(1, Math.max(0, (p - from) / (to - from)))); };
    var spread = function () {
      leakQueued = false;
      var pinned = matchMedia('(min-width: 921px)').matches, r = (pinned ? leak : sheets).getBoundingClientRect();
      var p = pinned ? -r.top / (r.height - innerHeight) : (innerHeight * 0.85 - r.top) / (innerHeight * 0.95);
      sheets.style.setProperty('--a', (pinned ? part(p, 0.02, 0.4) : part(p, 0.05, 0.42)).toFixed(3));
      sheets.style.setProperty('--b', (pinned ? part(p, 0.55, 0.88) : part(p, 0.56, 0.88)).toFixed(3));
      leak.classList.toggle('told', p > 0.55);
    };
    var spreadSoon = function () { if (!leakQueued) { leakQueued = true; requestAnimationFrame(spread); } };
    window.addEventListener('scroll', spreadSoon, { passive: true });
    window.addEventListener('resize', spreadSoon);
    spread();
  }

  // ── Home: the price falls to nothing ─────────────────────────────────
  var zero = document.querySelector('[data-zero]');
  if (zero && !still && 'IntersectionObserver' in window) {
    new IntersectionObserver(function (entries, me) {
      if (!entries[0].isIntersecting) return;
      me.disconnect();
      var start = performance.now();
      (function fall(now) {
        var t = Math.min(1, Math.max(0, now - start) / 1500);
        zero.textContent = '₹' + Math.round(999 * Math.pow(1 - t, 3));
        if (t < 1) requestAnimationFrame(fall);
      })(start);
    }, { threshold: 1 }).observe(zero);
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
        if (!root.classList.contains('settled')) return;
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
    var talePhone = tale.querySelector('.story-phone-col .phone');
    var turnsOf = [-13, 12, -11, 13, -12, 0];
    var showStep = function (n) {
      if (!still) talePhone.style.setProperty('--turn', turnsOf[n] + 'deg');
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
        step.style.setProperty('--fill', Math.min(1, Math.max(0, (window.innerHeight / 2 - r.top) / r.height)).toFixed(3));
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
    var shine = null;
    var draw = function () {
      var both = said.sara && said.yusuf;
      Object.keys(said).forEach(function (who) {
        var other = names[who === 'sara' ? 'yusuf' : 'sara'];
        yes.classList.toggle('said-' + who, said[who]);
        var button = yes.querySelector('[data-yes-by="' + who + '"]');
        button.setAttribute('aria-pressed', String(said[who]));
        button.textContent = said[who] ? 'You said yes' : 'Say yes';
        button.disabled = both;
        yes.querySelector('[data-yes-text="' + who + '"]').textContent = said[who]
          ? 'Only you can see this. ' + other + ' is not told.'
          : 'Do you want to go ahead?';
      });
      yes.classList.toggle('both', both);
      yes.classList.toggle('any', said.sara || said.yusuf);
      clearTimeout(shine);
      if (both) {
        result.textContent = 'Alhamdulillah.\nYou have both said yes.';
        shine = setTimeout(function () { wave(yes, yes.querySelector('.yes-heart')); }, 1850);
      }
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
