// NotchIsland website. Everything on the page can be read without this file; it adds the page's own
// notch, the films, the resize demo, the filters and the pictures of each look.
(() => {
  const $ = (s, r = document) => r.querySelector(s);
  const $$ = (s, r = document) => [...r.querySelectorAll(s)];
  const still = matchMedia("(prefers-reduced-motion: reduce)");
  document.documentElement.classList.add("js");

  /* ── The bar and the page's notch ───────────────────────── */
  const bar = $(".bar"), notch = $("#notch"), hero = $("#desk");
  if (notch) {
    const button = $(".notch-button", notch), name = $("#notch-name"), ring = $(".notch-ring-on", notch);
    const sections = $$("[data-name]");
    notch.hidden = false;
    notch.classList.add("is-away");
    const open = (on) => {
      notch.classList.toggle("is-open", on);
      button.setAttribute("aria-expanded", on);
    };
    let ticking = false;
    const place = () => {
      ticking = false;
      const past = hero ? hero.getBoundingClientRect().bottom < 60 : true;
      bar.classList.toggle("is-down", past);
      notch.classList.toggle("is-away", !past);
      if (!past) open(false);
      const line = innerHeight * 0.4;
      let now = null;
      for (const s of sections) if (s.getBoundingClientRect().top <= line) now = s;
      name.textContent = now ? now.dataset.name : "NotchIsland";
      const end = document.documentElement.scrollHeight - innerHeight;
      ring.style.setProperty("--p", end > 0 ? Math.min(1, scrollY / end).toFixed(3) : 0);
      $$(".notch-menu a", notch).forEach((a) => {
        if (now && a.hash === "#" + now.id) a.setAttribute("aria-current", "true");
        else a.removeAttribute("aria-current");
      });
    };
    addEventListener("scroll", () => { if (!ticking) { ticking = true; requestAnimationFrame(place); } }, { passive: true });
    addEventListener("resize", place);
    place();

    // As on the Mac: open on hover, after a moment; a click works too.
    let timer;
    if (matchMedia("(hover: hover)").matches) {
      notch.addEventListener("pointerenter", () => { clearTimeout(timer); timer = setTimeout(() => open(true), 100); });
      notch.addEventListener("pointerleave", () => { clearTimeout(timer); timer = setTimeout(() => open(false), 180); });
      button.addEventListener("click", (e) => { clearTimeout(timer); if (e.detail === 0) open(!notch.classList.contains("is-open")); else open(true); });
    } else {
      button.addEventListener("click", () => open(!notch.classList.contains("is-open")));
      document.addEventListener("pointerdown", (e) => { if (!notch.contains(e.target)) open(false); });
    }
    notch.addEventListener("focusout", (e) => { if (e.relatedTarget && !notch.contains(e.relatedTarget)) open(false); });
    addEventListener("keydown", (e) => { if (e.key === "Escape" && notch.classList.contains("is-open")) { open(false); button.focus(); } });
    $$(".notch-menu a", notch).forEach((a) => a.addEventListener("click", () => open(false)));
  }

  /* ── The island in the page's pictures ───────────────────── */
  // `name` is one of the pictures in it; null closes it to the notch.
  const turn = (isle, name) => {
    const next = name && $(`img[data-scene="${name}"]`, isle);
    isle.classList.toggle("is-closed", !next);
    if (!next) return;
    next.loading = "eager";
    $$("img", isle).forEach((i) => i.classList.toggle("is-on", i === next));
    for (const k of ["w", "h", "r", "s"]) isle.style.setProperty("--" + k, next.dataset[k]);
  };
  const press = (group, name) => $$("button", group).forEach((b) => b.setAttribute("aria-pressed", b.dataset.go === name));

  /* ── The hero: it opens under the pointer, as on the Mac ─── */
  const isle = hero && $(".isle", hero);
  if (isle) {
    const tabs = $(".desk-tabs", hero);
    let page = "home", timer, inside = false;
    const wait = (ms, f) => { clearTimeout(timer); timer = setTimeout(f, ms); };
    const go = (name) => {
      page = name; hero.classList.remove("is-shut");
      turn(isle, name); press(tabs, name);
      isle.classList.toggle("has-pages", name !== "search");
    };
    const shut = () => { turn(isle, null); hero.classList.add("is-shut"); };
    hero.addEventListener("click", (e) => { const b = e.target.closest("[data-go]"); if (b) { clearTimeout(timer); go(b.dataset.go); } });
    if (matchMedia("(hover: hover)").matches) {
      $(".isle-body", isle).addEventListener("pointerenter", () => { inside = true; wait(80, () => go(page)); });
      // It closes when the pointer goes, and is back by itself for whoever reads on.
      $(".isle-body", isle).addEventListener("pointerleave", () => { if (inside) { inside = false; wait(350, () => { shut(); wait(2600, () => go(page)); }); } });
    }
    if (still.matches) go("home");
    // Home first, then search by itself once, unless somebody has taken over.
    else { shut(); hero.classList.remove("is-shut"); wait(650, () => { go("home"); wait(2800, () => go("search")); }); }
  }

  /* ── Search: one picture for each sort of question ───────── */
  const searches = $("#search-media");
  if (searches) $(".seg", searches).addEventListener("click", (e) => {
    const b = e.target.closest("button"); if (!b) return;
    turn($(".isle", searches), b.dataset.go); press($(".seg", searches), b.dataset.go);
  });

  /* ── The others open as they come into view ──────────────── */
  if (!still.matches) {
    const come = new IntersectionObserver((entries) => {
      for (const { target, isIntersecting } of entries) if (isIntersecting) {
        come.unobserve(target);
        const isle = $(".isle", target), first = target.dataset.first;
        setTimeout(() => { if (first) turn(isle, first); else isle.classList.remove("is-closed"); }, 220);
        if (first) setTimeout(() => turn(isle, $("img", isle).dataset.scene), 1900);
      }
    }, { threshold: 0.6 });
    $$("[data-opens]").forEach((s) => { if (s.getBoundingClientRect().top > innerHeight) { $(".isle", s).classList.add("is-closed"); come.observe(s); } });
  }

  /* ── At the notch: the step in the middle sets the island ── */
  const steps = $$(".live-steps li"), stage = $("#live-stage .isle");
  if (stage && steps.length) {
    let on = -1, turns = [];
    const pick = (i) => {
      if (i === on) return;
      on = i;
      steps.forEach((s, n) => s.classList.toggle("is-on", n === i));
      turns.forEach(clearTimeout); turns = [];
      const shows = steps[i].dataset.shows.split(" ");
      turn(stage, shows[0]);
      // The second state after a while, and the first again.
      if (shows[1] && !still.matches) turns = [setTimeout(() => turn(stage, shows[1]), 1900), setTimeout(() => turn(stage, shows[0]), 5200)];
    };
    pick(0);
    // From the start once it can be seen.
    const seen = new IntersectionObserver(([e]) => { if (e.isIntersecting) { seen.disconnect(); const i = on; on = -1; pick(i); } }, { threshold: 0.5 });
    seen.observe(stage.closest(".scr"));
    const middle = new IntersectionObserver((entries) => {
      for (const e of entries) if (e.isIntersecting) pick(steps.indexOf(e.target));
    }, { rootMargin: "-46% 0px -46% 0px" });
    steps.forEach((s) => middle.observe(s));
  }

  /* ── A window, dragged to the notch and held ─────────────── */
  const anchor = $(".anchor-scr");
  if (anchor) {
    const held = $(".isle", anchor), again = $("#anchor-again");
    let turns = [];
    const at = (place) => ["is-away", "is-near", "is-held"].forEach((c) => anchor.classList.toggle(c, c === place));
    held.classList.add("is-closed");
    if (!still.matches) at("is-away");
    const run = () => {
      turns.forEach(clearTimeout);
      at("is-away"); held.classList.add("is-closed");
      turns = [[600, () => at("is-near")], [1250, () => held.classList.remove("is-closed")], [2900, () => { at("is-held"); held.classList.add("is-closed"); }]].map(([ms, f]) => setTimeout(f, ms));
    };
    if (!still.matches) {
      again.hidden = false;
      again.addEventListener("click", run);
      const come = new IntersectionObserver(([e]) => { if (e.isIntersecting) { come.disconnect(); run(); } }, { threshold: 0.6 });
      come.observe(anchor);
    }
  }

  /* ── Resize a widget ─────────────────────────────────────── */
  const board = $("#fit-board");
  if (board) {
    const sizes = {
      systemStats: ["2x1","2x2","3x1","3x2","4x1","4x2","4x3","5x1","5x2","5x3","6x1","6x2","6x3","7x3","12x1"],
      battery: ["1x1","2x1","2x2","3x1","3x2","4x1","4x2","4x3","5x1","5x2","5x3","6x1","6x2","6x3"],
      fanControl: ["2x1","2x2","3x1","3x2","4x1","4x2","4x3","5x1","5x2","5x3","6x1","6x2","6x3","7x3","12x1"],
      monthCalendar: ["3x2","4x2","4x3","5x2","5x3","6x2","6x3"],
      batteryUsage: ["3x2","4x2","4x3","5x2","5x3","6x2","6x3","7x3"],
      timer: ["3x1","3x2","4x1","4x2","4x3","5x1","5x2","5x3","6x1","6x2","6x3","7x3","12x1"],
    };
    const tours = {
      systemStats: ["2x1","2x2","4x2","6x3"], battery: ["1x1","2x2","4x1","4x2"], fanControl: ["2x2","4x2","6x3"],
      monthCalendar: ["3x2","4x2","6x3"], batteryUsage: ["3x2","5x2","6x3"], timer: ["3x1","4x2","6x3"],
    };
    const widget = $("#fit-widget"), handle = $(".fit-handle"), label = $("#fit-size"), cells = $(".fit-cells");
    let kind = "systemStats", size = "6x3", unit = 1.5, columns = 12, touring = null, asked = 0;
    for (let i = 0; i < 36; i++) cells.append(document.createElement("i"));
    const split = (s) => s.split("x").map(Number);
    const fitting = () => sizes[kind].filter((s) => split(s)[0] <= columns);
    const length = (n) => (n * 48 - 8) * unit;
    const url = (k, s) => `media/widgets/${k}-${s}.png`;
    const gsapOn = () => window.gsap && !still.matches;
    const fit = () => {
      // Half the columns on a phone, so the widgets stay large enough to read.
      const room = board.parentElement.clientWidth;
      columns = room < 560 ? 6 : 12;
      unit = Math.min(2, room / (columns * 48 - 8));
      board.style.setProperty("--u", unit);
      board.style.setProperty("--c", columns);
      [...cells.children].forEach((c, i) => { c.hidden = i >= columns * 3; });
      if (split(size)[0] > columns) { stop(); show(tours[kind].at(-1), true); }
      const [w, h] = split(size);
      if (window.gsap) gsap.killTweensOf(widget);
      Object.assign(widget.style, { width: length(w) + "px", height: length(h) + "px" });
    };
    const show = (next, quick) => {
      if (next === size && widget.dataset.kind === kind) return;
      size = next; widget.dataset.kind = kind;
      const [w, h] = split(size), mine = ++asked;
      label.textContent = `${w} × ${h} cells`;
      const img = new Image(length(w), length(h));
      img.alt = `The ${$(`[data-kind=${kind}]`).textContent} widget, ${w} by ${h} cells`;
      img.src = url(kind, size);
      const swap = () => {
        if (mine !== asked) return; // a newer size was asked for while this picture came
        const old = $$("img", widget), clean = () => old.forEach((i) => i.remove());
        widget.insertBefore(img, handle);
        if (gsapOn()) {
          const grows = length(w) * length(h) > widget.offsetWidth * widget.offsetHeight;
          gsap.to(old, { opacity: 0, duration: 0.13, ease: "none", overwrite: true });
          gsap.fromTo(img, { opacity: 0 }, { opacity: 1, duration: 0.2, delay: 0.09, ease: "none", onComplete: clean });
          gsap.to(widget, { width: length(w), height: length(h), duration: quick ? 0.28 : 0.55, ease: quick || !grows ? "power3.out" : "back.out(1.2)", overwrite: "auto" });
        } else { clean(); Object.assign(widget.style, { width: length(w) + "px", height: length(h) + "px" }); }
      };
      img.decode ? img.decode().then(swap, swap) : swap();
    };
    // The rows first, then the width among the sizes with as many.
    const nearest = (w, h) => {
      const all = fitting().map(split), off = (a, b) => Math.abs(length(a) - b);
      const rows = all.map((s) => s[1]).sort((a, b) => off(a, h) - off(b, h))[0];
      return all.filter((s) => s[1] === rows).sort((a, b) => off(a[0], w) - off(b[0], w))[0].join("x");
    };
    const stop = () => { clearInterval(touring); touring = null; };
    const tour = () => {
      stop();
      if (still.matches) return show(tours[kind].at(-1));
      const list = tours[kind]; let i = 0;
      show(list[0]);
      touring = setInterval(() => { if (++i >= list.length) return stop(); show(list[i]); }, 1100);
    };
    $$(".fit-kinds button").forEach((b) => b.addEventListener("click", () => {
      $$(".fit-kinds button").forEach((o) => o.setAttribute("aria-pressed", o === b));
      kind = b.dataset.kind;
      fitting().forEach((s) => { new Image().src = url(kind, s); });
      tour();
    }));
    handle.addEventListener("pointerdown", (e) => {
      stop(); e.preventDefault(); handle.focus({ preventScroll: true });
      handle.setPointerCapture(e.pointerId);
      widget.classList.add("is-dragging");
      const box = board.getBoundingClientRect();
      const move = (m) => show(nearest(m.clientX - box.left, m.clientY - box.top), true);
      const up = () => { widget.classList.remove("is-dragging"); handle.removeEventListener("pointermove", move); };
      handle.addEventListener("pointermove", move);
      handle.addEventListener("pointerup", up, { once: true });
      handle.addEventListener("pointercancel", up, { once: true });
    });
    handle.addEventListener("keydown", (e) => {
      const step = { ArrowRight: [1, 0], ArrowLeft: [-1, 0], ArrowDown: [0, 1], ArrowUp: [0, -1] }[e.key];
      if (!step) return;
      e.preventDefault(); stop();
      const [w, h] = split(size);
      const next = fitting().filter((s) => { const [a, b] = split(s); return step[0] ? b === h && (a - w) * step[0] > 0 : (b - h) * step[1] > 0; })
        .sort((s, t) => { const [a, b] = split(s), [c, d] = split(t); return Math.abs(a - w) + Math.abs(b - h) - Math.abs(c - w) - Math.abs(d - h); })[0];
      if (next) show(next);
    });
    addEventListener("resize", fit);
    widget.dataset.kind = kind;
    fit();
    const once = new IntersectionObserver(([e]) => { if (e.isIntersecting) { once.disconnect(); tour(); } }, { threshold: 1 });
    once.observe(board);
  }

  /* ── The wall of widgets ─────────────────────────────────── */
  const wall = $("#wall");
  if (wall) {
    const all = $$(".w", wall), more = $("#wall-more");
    let filter = "all", whole = false;
    const first = () => (innerWidth < 640 ? 12 : innerWidth < 900 ? 15 : innerWidth < 1160 ? 20 : 25);
    const show = () => {
      let n = 0;
      all.forEach((w) => {
        const match = filter === "all" || w.dataset.cat === filter;
        if (match) n++;
        w.hidden = !match || (!whole && filter === "all" && n > first());
      });
      more.hidden = whole || filter !== "all";
      if (window.ScrollTrigger) ScrollTrigger.refresh();
    };
    // On the first page, a mix of all sorts rather than 27 switches in a row.
    const lead = ["nowPlaying","batteryChart","systemStats","timer","monthCalendar","fanControl","clipboard","appUsage","analogClock","shelf","wifi","battery","batteryUsage","worldClock","chipTemperature","darkMode","batteryHealth","dateTime","keepAwake","memory","assistant","batteryPower","screenRecording","diskSpace","volume"];
    lead.slice().reverse().forEach((k) => { const w = all.find((o) => $("img", o).src.includes(`/${k}-`)); if (w) wall.prepend(w); });
    all.splice(0, all.length, ...$$(".w", wall));
    $$(".filters button").forEach((b) => b.addEventListener("click", () => {
      $$(".filters button").forEach((o) => o.setAttribute("aria-pressed", o === b));
      filter = b.dataset.filter; show();
    }));
    more.addEventListener("click", () => { whole = true; const next = all.find((w) => w.hidden); show(); if (next) { next.tabIndex = -1; next.focus({ preventScroll: true }); } });
    show();
  }

  /* ── The table in a narrow window: one app beside NotchIsland ────── */
  const other = $("#with");
  if (other) {
    const pick = () => $$(".compare tr").forEach((tr) => {
      if (tr.matches(".group")) return;
      [...tr.children].forEach((c, i) => c.classList.toggle("off", i > 1 && i - 2 !== other.selectedIndex));
    });
    // The empty cells beside a group's name span the five apps, or the one a phone shows.
    const narrow = matchMedia("(max-width: 900px)");
    const span = () => $$(".compare .group td:last-child").forEach((td) => { td.colSpan = narrow.matches ? 1 : 5; });
    other.addEventListener("change", pick);
    narrow.addEventListener("change", span);
    pick();
    span();
  }

  /* ── Looks ───────────────────────────────────────────────── */
  const look = $("#look-img");
  if (look) {
    const words = { smoked: "Clear", fade: "Fade", black: "Black", extraSmall: "Extra Small", small: "Small", compact: "Standard", standard: "Large", large: "Extra Large", system: "dark", systemLight: "light" };
    const now = { style: "fade", size: "compact", desktop: "systemLight" };
    $$(".look-controls .seg").forEach((seg) => seg.addEventListener("click", (e) => {
      const b = e.target.closest("button"); if (!b) return;
      $$("button", seg).forEach((o) => o.setAttribute("aria-pressed", o === b));
      now[seg.dataset.look] = b.dataset.value;
      const img = new Image(720, 405);
      img.src = `media/looks/${now.desktop}-${now.style}-${now.size}.jpg`;
      img.alt = `The open island in the ${words[now.style]} look, ${words[now.size]} size, on a ${words[now.desktop]} desktop`;
      const wanted = { ...now };
      const put = () => {
        if (Object.keys(now).some((k) => now[k] !== wanted[k])) return;
        const box = $(".look-shot"); const old = $$("img", box);
        box.append(img);
        const done = () => old.forEach((o) => o.remove());
        if (window.gsap && !still.matches) gsap.fromTo(img, { opacity: 0 }, { opacity: 1, duration: 0.35, ease: "none", onComplete: done }); else done();
      };
      img.decode().then(put, put);
    }));
  }

  /* ── Moves tied to scrolling ─────────────────────────────── */
  addEventListener("load", () => {
    if (!window.gsap || !window.ScrollTrigger) return;
    gsap.registerPlugin(ScrollTrigger);
    gsap.matchMedia().add("(prefers-reduced-motion: no-preference)", () => {
      // The black panel opens out of the bar above it, as the island does.
      const island = $("#widgets-island");
      if (island) gsap.fromTo(island, { clipPath: "inset(0% 34% 82% 34% round 0px 0px 40px 40px)" }, {
        clipPath: "inset(0% 0% 0% 0% round 0px 0px 40px 40px)", ease: "power2.out",
        scrollTrigger: { trigger: ".widgets", start: "top bottom", end: "top 70%", scrub: 0.4 },
      });
      // Its words come once it is wide enough for them.
      if (island) gsap.fromTo("#widgets-island > *", { opacity: 0 }, { opacity: 1, ease: "none", scrollTrigger: { trigger: ".widgets", start: "top 82%", end: "top 68%", scrub: 0.4 } });
    });
  });

  /* ── The download buttons ────────────────────────────────── */
  const files = $$('a.pill[href$=".dmg"]');
  if (matchMedia("(hover: none) and (pointer: coarse)").matches) {
    // A phone can't use the disk image, but it can hand the page to the Mac.
    if (navigator.canShare?.({ url: location.href })) files.forEach((a) => {
      a.textContent = a.classList.contains("pill-small") ? "Send" : "Send it to your Mac";
      a.addEventListener("click", (e) => {
        e.preventDefault();
        navigator.share({ title: "NotchIsland", url: location.origin + location.pathname }).catch((err) => { if (err.name !== "AbortError") location.href = a.href; });
      });
    });
  } else {
    // The steps for the first opening, on screen while it downloads.
    const install = $("#install");
    if (install) files.forEach((a) => { if (!install.contains(a)) a.addEventListener("click", () => setTimeout(() => install.scrollIntoView(), 500)); });
  }

  /* ── The feature list: search and the place in it ────────── */
  const find = $("#find");
  if (find) {
    // Letters and digits only, and one spelling, so "wifi" finds Wi-Fi and "color" finds colour.
    const bare = (t) => t.toLowerCase().replace(/[^\p{L}\p{N}⌘⌥⇧%]/gu, "").replace(/colour/g, "color");
    const rows = $$(".f").map((f) => [f, bare($("h2", f.closest(".cat")).textContent + f.textContent)]), out = $("#found"), cats = $$(".cat");
    const run = () => {
      const terms = find.value.split(/\s+/).map(bare).filter(Boolean);
      let n = 0;
      rows.forEach(([f, text]) => { const on = terms.every((t) => text.includes(t)); f.hidden = !on; if (on) n++; });
      cats.forEach((c) => { c.hidden = !$(".f:not([hidden])", c); });
      out.textContent = terms.length ? (n ? `${n} ${n === 1 ? "feature" : "features"} found` : "Nothing by that name. Try a shorter word.") : "";
    };
    find.addEventListener("input", run);
    const toc = $(".toc"), links = $$("a", toc);
    const spy = new IntersectionObserver((entries) => {
      for (const e of entries) if (e.isIntersecting) links.forEach((a) => {
        if (a.hash !== "#" + e.target.id) return a.removeAttribute("aria-current");
        a.setAttribute("aria-current", "true");
        // On a phone the list is one row that scrolls sideways.
        if (toc.scrollWidth > toc.clientWidth) toc.scrollTo({ left: a.offsetLeft - toc.clientWidth / 2 + a.offsetWidth / 2, behavior: still.matches ? "auto" : "smooth" });
      });
    }, { rootMargin: "-20% 0px -70% 0px" });
    cats.forEach((c) => spy.observe(c));
  }
})();
