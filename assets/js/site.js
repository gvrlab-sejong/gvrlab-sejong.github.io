(function () {
  'use strict';

  var reduceMotion = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  /* ---------- Compact top bar after scrolling past the header ---------- */
  var header = document.querySelector('.page-header');
  var toTop = document.getElementById('to-top');
  function onScroll() {
    var y = window.pageYOffset || document.documentElement.scrollTop;
    var limit = header ? header.offsetHeight - 40 : 200;
    document.body.classList.toggle('scrolled', y > limit);
    if (toTop) toTop.classList.toggle('show', y > 600);
  }
  window.addEventListener('scroll', onScroll, { passive: true });
  onScroll();

  if (toTop) {
    toTop.addEventListener('click', function () {
      window.scrollTo({ top: 0, behavior: reduceMotion ? 'auto' : 'smooth' });
    });
  }

  /* ---------- Reveal-on-scroll ---------- */
  var revealSel = '.main-content h1, .main-content h2, .main-content > p, .main-content > ul, ' +
    '.member, .prof-more, .stat, .contact-grid > div, .year-title, .lab-photo, .join-box';
  var revealEls = document.querySelectorAll(revealSel);
  if (!reduceMotion && 'IntersectionObserver' in window) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (e) {
        if (e.isIntersecting) { e.target.classList.add('in'); io.unobserve(e.target); }
      });
    }, { rootMargin: '0px 0px -8% 0px' });
    revealEls.forEach(function (el) { el.classList.add('reveal'); io.observe(el); });
  }

  /* ---------- Count-up numbers (About page) ---------- */
  var counters = document.querySelectorAll('[data-count]');
  function runCount(el) {
    var target = parseInt(el.getAttribute('data-count'), 10) || 0;
    if (reduceMotion) { el.textContent = target; return; }
    var start = null, dur = 1200;
    function step(ts) {
      if (!start) start = ts;
      var p = Math.min((ts - start) / dur, 1);
      el.textContent = Math.round(target * (1 - Math.pow(1 - p, 3)));
      if (p < 1) requestAnimationFrame(step);
    }
    requestAnimationFrame(step);
  }
  if (counters.length) {
    if ('IntersectionObserver' in window) {
      var cio = new IntersectionObserver(function (entries) {
        entries.forEach(function (e) {
          if (e.isIntersecting) { runCount(e.target); cio.unobserve(e.target); }
        });
      });
      counters.forEach(function (el) { cio.observe(el); });
    } else {
      counters.forEach(runCount);
    }
  }

  /* ---------- Publications: category / year / search filters ---------- */
  var controls = document.getElementById('pub-controls');
  if (!controls) return;

  var items = Array.prototype.slice.call(document.querySelectorAll('.pub-item'));
  var blocks = Array.prototype.slice.call(document.querySelectorAll('.cat-block'));
  var sections = Array.prototype.slice.call(document.querySelectorAll('.year-sec'));
  var catChips = Array.prototype.slice.call(document.querySelectorAll('#cat-chips .chip'));
  var yearChips = Array.prototype.slice.call(document.querySelectorAll('#year-chips .chip'));
  var search = document.getElementById('pub-search');
  var status = document.getElementById('pub-status');
  var state = { cat: 'all', year: 'all', q: '' };

  items.forEach(function (li) {
    li._year = parseInt(li.closest('.year-sec').getAttribute('data-year'), 10);
    li._cat = li.getAttribute('data-cat');
    li._text = li.textContent.toLowerCase();
  });

  function yearOk(y, sel) {
    if (sel === 'all') return true;
    if (sel === 'earlier') return y <= 2017;
    return y === parseInt(sel, 10);
  }
  function qOk(li) { return !state.q || li._text.indexOf(state.q) !== -1; }

  function apply() {
    var shown = 0;
    items.forEach(function (li) {
      var ok = (state.cat === 'all' || li._cat === state.cat) && yearOk(li._year, state.year) && qOk(li);
      li.hidden = !ok;
      if (ok) shown++;
    });
    blocks.forEach(function (b) { b.hidden = !b.querySelector('.pub-item:not([hidden])'); });
    sections.forEach(function (s) {
      var n = s.querySelectorAll('.pub-item:not([hidden])').length;
      s.hidden = n === 0;
      var c = s.querySelector('.year-count');
      if (c) c.textContent = n;
    });

    // live counts on category chips (for the current year + search)
    catChips.forEach(function (ch) {
      var cat = ch.getAttribute('data-cat');
      var n = items.filter(function (li) {
        return (cat === 'all' || li._cat === cat) && yearOk(li._year, state.year) && qOk(li);
      }).length;
      ch.querySelector('.count').textContent = n;
      ch.classList.toggle('empty', n === 0);
    });
    // dim years that have nothing for the current category + search
    yearChips.forEach(function (ch) {
      var y = ch.getAttribute('data-year');
      var any = items.some(function (li) {
        return (state.cat === 'all' || li._cat === state.cat) && yearOk(li._year, y) && qOk(li);
      });
      ch.classList.toggle('empty', !any);
    });

    status.textContent = shown === items.length
      ? 'Showing all ' + items.length + ' items'
      : 'Showing ' + shown + ' of ' + items.length + ' items';
  }

  function activate(chips, btn) {
    chips.forEach(function (c) { c.classList.toggle('active', c === btn); c.setAttribute('aria-pressed', c === btn); });
  }

  catChips.forEach(function (btn) {
    btn.addEventListener('click', function () {
      state.cat = btn.getAttribute('data-cat');
      activate(catChips, btn);
      apply();
    });
  });
  yearChips.forEach(function (btn) {
    btn.addEventListener('click', function () {
      state.year = btn.getAttribute('data-year');
      activate(yearChips, btn);
      apply();
      var top = controls.getBoundingClientRect().top + window.pageYOffset - 70;
      if (window.pageYOffset > top) window.scrollTo({ top: top, behavior: reduceMotion ? 'auto' : 'smooth' });
    });
  });

  var timer;
  search.addEventListener('input', function () {
    clearTimeout(timer);
    timer = setTimeout(function () { state.q = search.value.trim().toLowerCase(); apply(); }, 150);
  });

  apply();
})();
