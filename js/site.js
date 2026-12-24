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
    // A finger turns the pages, as two do on the Mac.
    const pages = ["home", "shelf", "timerpage", "search"];
    let from = null;
    hero.addEventListener("pointerdown", (e) => { from = e.pointerType === "mouse" || e.target.closest("button") ? null : [e.clientX, e.clientY]; });
    hero.addEventListener("pointerup", (e) => {
      if (!from) return;
      const dx = e.clientX - from[0], dy = e.clientY - from[1]; from = null;
      if (Math.abs(dx) < 36 || Math.abs(dx) < Math.abs(dy) * 1.4) return;
      clearTimeout(timer);
      go(pages[Math.max(0, Math.min(pages.length - 1, pages.indexOf(page) + (dx < 0 ? 1 : -1)))]);
    });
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
    // Down the page beside the picture; on a phone, cards under it that go sideways.
    const list = steps[0].parentElement, narrow = matchMedia("(max-width: 900px)");
    let middle;
    const watch = () => {
      middle?.disconnect();
      middle = new IntersectionObserver((entries) => {
        for (const e of entries) if (e.isIntersecting) pick(steps.indexOf(e.target));
      }, narrow.matches ? { root: list, rootMargin: "0px -49% 0px -49%" } : { rootMargin: "-46% 0px -46% 0px" });
      steps.forEach((s) => middle.observe(s));
    };
    watch();
    narrow.addEventListener("change", watch);
  }

  /* ── Things to drag to the notch ─────────────────────────── */
  // `moved` gets the way so far in the Mac's points; a press without a move is `tapped`.
  const drag = (thing, scr, { start, moved, ended, tapped }) => {
    thing.addEventListener("pointerdown", (e) => {
      if (e.button) return;
      e.preventDefault();
      const pt = scr.clientWidth / parseFloat(getComputedStyle(scr).getPropertyValue("--span")), x = e.clientX, y = e.clientY;
      let far = false;
      try { thing.setPointerCapture(e.pointerId); } catch {}
      const move = (m) => {
        const dx = (m.clientX - x) / pt, dy = (m.clientY - y) / pt;
        if (!far && Math.hypot(dx, dy) < 5) return;
        if (!far) { far = true; start(); }
        moved(dx, dy);
      };
      const end = () => {
        thing.removeEventListener("pointermove", move);
        thing.removeEventListener("pointerup", end);
        thing.removeEventListener("pointercancel", end);
        if (far) ended(); else tapped?.();
      };
      thing.addEventListener("pointermove", move);
      thing.addEventListener("pointerup", end);
      thing.addEventListener("pointercancel", end);
    });
  };
  const clamp = (n, a, b) => Math.max(a, Math.min(b, n));

  /* A window, held under the notch */
  const anchor = $(".anchor-scr");
  if (anchor) {
    const held = $(".isle", anchor), again = $("#anchor-again"), hint = $("#anchor-try"), win = $(".win", anchor);
    let turns = [], at = [0, 32], from = at, near = false;
    const stop = () => { turns.forEach(clearTimeout); turns = []; };
    const place = (name) => {
      ["is-away", "is-near", "is-held"].forEach((c) => anchor.classList.toggle(c, c === name));
      win.style.translate = ""; const css = getComputedStyle(anchor); at = { "is-away": [+css.getPropertyValue("--ax"), +css.getPropertyValue("--ay")], "is-near": [26, 98], "is-held": [0, 32] }[name];
      hint.textContent = name === "is-held" ? "Held. Pull it away and it’s free" : "Drag the window to the notch";
    };
    const run = () => {
      stop(); place("is-away"); held.classList.add("is-closed");
      turns = [[600, () => place("is-near")], [1250, () => held.classList.remove("is-closed")], [2900, () => { place("is-held"); held.classList.add("is-closed"); }]].map(([ms, f]) => setTimeout(f, ms));
    };
    held.classList.add("is-closed");
    hint.hidden = again.hidden = false;
    place(still.matches ? "is-held" : "is-away");
    again.addEventListener("click", run);
    drag(win, anchor, {
      start: () => { stop(); from = at; near = false; anchor.classList.remove("is-away", "is-near", "is-held"); anchor.classList.add("is-dragging"); },
      moved: (dx, dy) => {
        at = [clamp(from[0] + dx, -300, 300), clamp(from[1] + dy, 32, 330)];
        win.style.translate = `calc(${at[0]} * var(--pt)) calc(${at[1]} * var(--pt))`;
        near = at[1] < 112 && Math.abs(at[0]) < 150;
        held.classList.toggle("is-closed", !near);
        hint.textContent = near ? "Now let go" : "Drag the window to the notch";
      },
      ended: () => {
        anchor.classList.remove("is-dragging"); held.classList.add("is-closed");
        if (near) place("is-held");
      },
    });
    if (!still.matches) {
      const come = new IntersectionObserver(([e]) => { if (e.isIntersecting) { come.disconnect(); if (anchor.matches(".is-away")) turns = [setTimeout(run, 2200)]; } }, { threshold: 0.6 });
      come.observe(anchor);
    }
  }

  /* A file, for the Shelf */
  const shelf = $("#shelf-scr");
  if (shelf) {
    const isle = $(".isle", shelf), file = $("#file"), again = $("#shelf-again");
    let turns = [], near = false;
    const stop = () => { turns.forEach(clearTimeout); turns = []; };
    const put = (x, y) => { file.style.translate = `calc(${x} * var(--pt)) calc(${y} * var(--pt))`; };
    const wait = () => { stop(); turn(isle, null); put(0, 0); file.classList.remove("is-kept"); file.disabled = false; again.hidden = true; };
    const keep = () => { file.classList.add("is-kept"); file.disabled = true; turn(isle, "shelf"); again.hidden = false; };
    const alone = () => {
      stop(); file.classList.add("is-gliding"); put(0, -150);
      turns = [setTimeout(() => turn(isle, "drop"), 420), setTimeout(() => { file.classList.remove("is-gliding"); keep(); }, still.matches ? 0 : 1500)];
    };
    file.hidden = false;
    wait();
    again.addEventListener("click", () => { wait(); file.focus({ preventScroll: true }); });
    file.addEventListener("keydown", (e) => { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); alone(); } });
    drag(file, shelf, {
      start: () => { stop(); near = false; file.classList.remove("is-gliding"); file.classList.add("is-dragging"); },
      moved: (dx, dy) => {
        const x = clamp(dx, -290, 290), y = clamp(dy, -200, 30);
        put(x, y);
        const now = y < -70 && Math.abs(x) < 190;
        if (now !== near) { near = now; turn(isle, near ? "drop" : null); }
      },
      ended: () => { file.classList.remove("is-dragging"); if (near) keep(); else { file.classList.add("is-gliding"); put(0, 0); } },
      tapped: alone,
    });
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
    const first = () => (innerWidth < 641 ? 58 : innerWidth < 900 ? 15 : innerWidth < 1160 ? 20 : 25);
    const show = () => {
      let n = 0;
      all.forEach((w) => {
        const match = filter === "all" || w.dataset.cat === filter;
        if (match) n++;
        w.hidden = !match || (!whole && filter === "all" && n > first());
      });
      more.hidden = whole || filter !== "all" || n <= first();
      wall.scrollLeft = 0;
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
    more.addEventListener("click", () => { whole = true; const next = all.find((w) => w.hidden); show(); if (next) $("button", next).focus({ preventScroll: true }); });
    show();

    // An island to fill: a widget picked below flies into it, one tapped there goes.
    const mine = $("#mine"), slots = $$(".slot", mine), say = $("#mine-say"), picked = Array(6).fill(null);
    const nameOf = (w) => $("strong", w).textContent;
    const flat = () => window.gsap && !still.matches;
    const draw = (i) => {
      const w = picked[i], slot = slots[i];
      slot.replaceChildren();
      if (!w) return;
      const b = document.createElement("button"), img = new Image(368, 176);
      b.type = "button"; b.setAttribute("aria-label", `Take out ${nameOf(w)}`);
      img.src = $("img", w).src; img.alt = ""; b.append(img); slot.append(b);
      b.addEventListener("click", () => { out(i); say.textContent = `${nameOf(w)} is out. Pick another one below.`; });
    };
    const out = (i) => { $("button", picked[i]).setAttribute("aria-pressed", "false"); picked[i] = null; draw(i); };
    let oldest = 0;
    const into = (w, fly) => {
      let i = picked.indexOf(null);
      if (i < 0) { i = oldest; oldest = (oldest + 1) % 6; out(i); }
      picked[i] = w; draw(i);
      $("button", w).setAttribute("aria-pressed", "true");
      if (!fly) return;
      say.replaceChildren(Object.assign(document.createElement("strong"), { textContent: nameOf(w) }), " " + $("span", w).textContent);
      if (!flat()) return;
      const img = $("img", slots[i]), a = $("img", w).getBoundingClientRect(), b = img.getBoundingClientRect();
      // Over everything on its way, as the island cuts off what leaves it.
      const ghost = img.cloneNode();
      Object.assign(ghost.style, { position: "fixed", zIndex: 30, left: b.left + "px", top: b.top + "px", width: b.width + "px", height: b.height + "px", maxWidth: "none", borderRadius: getComputedStyle(img).borderRadius, transformOrigin: "0 0", pointerEvents: "none" });
      document.body.append(ghost); img.style.opacity = 0;
      gsap.fromTo(ghost, { x: a.left - b.left, y: a.top - b.top, scale: a.width / b.width }, { x: 0, y: 0, scale: 1, duration: .6, ease: "back.out(1.15)", onComplete: () => { img.style.opacity = ""; ghost.remove(); } });
    };
    mine.hidden = false;
    ["nowPlaying", "monthCalendar", "systemStats", "batteryChart"].forEach((k) => into(all.find((w) => $("img", w).src.includes(`/${k}-`))));
    all.forEach((w) => $("button", w).addEventListener("click", () => {
      const i = picked.indexOf(w);
      if (i < 0) into(w, true); else { out(i); say.textContent = `${nameOf(w)} is out.`; }
    }));
  }

  /* ── What each key searches ──────────────────────────────── */
  const keys = $("#keys");
  if (keys) {
    const say = $("#keys-say"), all = $$("button", keys);
    const pick = (b) => { all.forEach((o) => o.setAttribute("aria-pressed", o === b)); say.textContent = $("span", b).textContent; };
    say.hidden = false; pick(all[0]);
    all.forEach((b) => b.addEventListener("click", () => pick(b)));
  }

  /* ── A field that answers ────────────────────────────────── */
  const ask = $("#ask");
  if (ask) {
    const field = $("#ask-field"), out = $("#ask-out");
    const zones = { london: "Europe/London", budapest: "Europe/Budapest", paris: "Europe/Paris", berlin: "Europe/Berlin", madrid: "Europe/Madrid", rome: "Europe/Rome", vienna: "Europe/Vienna", istanbul: "Europe/Istanbul", dubai: "Asia/Dubai", delhi: "Asia/Kolkata", singapore: "Asia/Singapore", "hong kong": "Asia/Hong_Kong", tokyo: "Asia/Tokyo", seoul: "Asia/Seoul", sydney: "Australia/Sydney", "new york": "America/New_York", chicago: "America/Chicago", "los angeles": "America/Los_Angeles", "san francisco": "America/Los_Angeles", toronto: "America/Toronto", "sao paulo": "America/Sao_Paulo" };
    const name = (c) => c.replace(/\b\w/g, (l) => l.toUpperCase());
    // Minutes a zone is ahead of UTC today.
    const ahead = (zone) => {
      const d = new Date(), p = Object.fromEntries(new Intl.DateTimeFormat("en-US", { timeZone: zone, hourCycle: "h23", year: "numeric", month: "numeric", day: "numeric", hour: "numeric", minute: "numeric" }).formatToParts(d).map((x) => [x.type, +x.value]));
      return Math.round((Date.UTC(p.year, p.month - 1, p.day, p.hour, p.minute) - d) / 60000);
    };
    // Plus and minus, times and divided by, brackets; a percentage after + or − is of what came before.
    const sum = (text) => {
      const s = text.replace(/[×x]/g, "*").replace(/[÷:]/g, "/").replace(/−/g, "-").replace(/,/g, ".").replace(/\s/g, "");
      if (!/^[\d.+\-*/()%]+$/.test(s) || !/\d/.test(s)) return null;
      let i = 0;
      const one = () => {
        if (s[i] === "-") { i++; return { v: -one().v }; }
        let v;
        if (s[i] === "(") { i++; v = plus(); if (s[i++] !== ")") throw 0; }
        else { const m = /^\d*\.?\d+/.exec(s.slice(i)); if (!m) throw 0; i += m[0].length; v = +m[0]; }
        if (s[i] === "%") { i++; return { v: v / 100, percent: true }; }
        return { v };
      };
      const times = () => { let a = one(); while (s[i] === "*" || s[i] === "/") { const o = s[i++], b = one(); a = { v: o === "*" ? a.v * b.v : a.v / b.v }; } return a; };
      const plus = () => { let v = times().v; while (s[i] === "+" || s[i] === "-") { const o = s[i++], b = times(), n = b.percent ? v * b.v : b.v; v = o === "+" ? v + n : v - n; } return v; };
      try { const v = plus(); return i === s.length && Number.isFinite(v) ? v : null; } catch { return null; }
    };
    const answer = (typed) => {
      const q = typed.trim().toLowerCase().replace(/\s+/g, " ");
      if (!q) return "Type a sum, a time in a city, or a date";
      const n = sum(q);
      if (n !== null) return new Intl.NumberFormat("en-US", { maximumFractionDigits: 6 }).format(n);
      let m = /^(\d{1,2})(?::(\d\d))? ?(am|pm)? (?:in )?([a-z ]+?) (?:in|to) ([a-z ]+)$/.exec(q);
      if (m && zones[m[4]] && zones[m[5]]) {
        const h = m[3] ? (+m[1] % 12) + (m[3] === "pm" ? 12 : 0) : +m[1];
        if (h > 23 || +(m[2] ?? 0) > 59) return "There’s no such time";
        const t = h * 60 + +(m[2] ?? 0) + ahead(zones[m[5]]) - ahead(zones[m[4]]), day = Math.floor(t / 1440), at = t - day * 1440;
        return `${String(Math.floor(at / 60)).padStart(2, "0")}:${String(at % 60).padStart(2, "0")} in ${name(m[5])}${day ? (day > 0 ? ", the next day" : ", the day before") : ""}`;
      }
      m = /^days until (.+)$/.exec(q);
      if (m) {
        const now = new Date(), today = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()), months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
        const d = /^(\d{1,2}) ([a-z]{3})[a-z]*$/.exec(m[1]);
        const on = m[1] === "christmas" ? [11, 25] : /^new year/.test(m[1]) ? [0, 1] : d && months.includes(d[2]) && +d[1] >= 1 && +d[1] <= 31 ? [months.indexOf(d[2]), +d[1]] : null;
        if (on) {
          let then = Date.UTC(now.getFullYear(), ...on); if (then < today) then = Date.UTC(now.getFullYear() + 1, ...on);
          const n = Math.round((then - today) / 864e5);
          return n ? `${n} ${n === 1 ? "day" : "days"}` : "Today";
        }
      }
      m = /^timer (\d{1,3})(?: ?min(?:utes?)?)?$/.exec(q);
      if (m) return `${m[1]} ${m[1] === "1" ? "minute" : "minutes"}, counting down beside the notch`;
      if (/^[\d.,]+ ?[a-z]{3} (?:in|to) [a-z]{3}$/.test(q)) return "In the app: at the European Central Bank’s daily rate, if you turn it on";
      return "In the app, this searches your apps, files and windows";
    };
    const run = () => { out.textContent = answer(field.value); };
    ask.hidden = false; $("#ask-note").hidden = false;
    ask.addEventListener("submit", (e) => e.preventDefault());
    field.addEventListener("input", run);
    let typing;
    field.addEventListener("pointerdown", () => clearInterval(typing));
    field.addEventListener("keydown", () => clearInterval(typing));
    $$("#chips button").forEach((b) => b.addEventListener("click", () => {
      clearInterval(typing);
      const text = b.textContent; let n = 0;
      if (still.matches) { field.value = text; return run(); }
      field.value = ""; out.textContent = "…";
      typing = setInterval(() => { field.value = text.slice(0, ++n); if (n >= text.length) { clearInterval(typing); run(); } }, 28);
    }));
    run();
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
