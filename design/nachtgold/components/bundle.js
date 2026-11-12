/* @ds-bundle: {"format":4,"namespace":"Nachtgold","components":[{"name":"Plasma"},{"name":"Icon"},{"name":"AiOrb"},{"name":"Eyebrow"},{"name":"MetricCard"},{"name":"LoadBars"},{"name":"StageBar"},{"name":"HourBars"},{"name":"GoalCurve"},{"name":"TrendChart"},{"name":"RangeIndicator"},{"name":"RecoveryDial"},{"name":"ZoneScale"},{"name":"ScoreComposition"},{"name":"DeviationGauge"},{"name":"ScoreBreakdown"},{"name":"ScoreHistory"},{"name":"ScoreCurve"},{"name":"InfoList"},{"name":"RecoveryPage"},{"name":"NightCurve"},{"name":"SleepWindows"},{"name":"Disclosure"},{"name":"SleepPage"},{"name":"LoadDay"},{"name":"LoadZones"},{"name":"LoadSplit"},{"name":"LoadHistory"},{"name":"LoadCurve"},{"name":"LoadPage"},{"name":"StatusPill"},{"name":"InsightRow"},{"name":"VitalsCard"},{"name":"DetailHeader"},{"name":"PlayButton"},{"name":"SlideToConfirm"},{"name":"SessionCard"},{"name":"FactorRow"},{"name":"GlassButton"},{"name":"GlassGroup"},{"name":"TabBar"},{"name":"LiveActivity"},{"name":"Sheet"},{"name":"ZoomTransition"},{"name":"TrainingArea"},{"name":"TrainingTab"},{"name":"TodayCard"},{"name":"WeekStrip"},{"name":"GoalCard"},{"name":"PhaseBar"},{"name":"DetectedBanner"},{"name":"WorkoutRow"},{"name":"TypeIcon"},{"name":"Segmented"},{"name":"ChipRow"},{"name":"Stepper"},{"name":"Toggle"},{"name":"OptionRow"},{"name":"HoldButton"},{"name":"SensorPill"},{"name":"StartPicker"},{"name":"CardioSetup"},{"name":"MapPreview"},{"name":"GoalBanner"},{"name":"Countdown"},{"name":"CardioLive"},{"name":"ZoneMeter"},{"name":"ZoneTimes"},{"name":"RouteMap"},{"name":"SplitList"},{"name":"HeartBeat"},{"name":"LiveTile"},{"name":"Spark"},{"name":"StrengthLive"},{"name":"SetTable"},{"name":"ExercisePicker"},{"name":"WorkoutSummary"},{"name":"RpeScale"},{"name":"KeyStats"},{"name":"ConfirmDialog"},{"name":"AiNote"},{"name":"GoalReview"},{"name":"UnitRow"},{"name":"GoalForm"},{"name":"MonthGrid"},{"name":"GoalPlanLoading"},{"name":"GoalPlan"},{"name":"PlanWeeks"},{"name":"EventDayCard"},{"name":"GoalResultCard"},{"name":"WeekPrompt"},{"name":"WorkoutsPage"},{"name":"WeekSummary"},{"name":"WorkoutDetail"},{"name":"EffectMeter"},{"name":"ExerciseDetail"},{"name":"DevelopmentPage"},{"name":"StackBars"},{"name":"TemplatesPage"},{"name":"AdoptSheet"},{"name":"LogPage"},{"name":"SectionHead"},{"name":"EmptyState"},{"name":"WinHead"},{"name":"NutritionArea"},{"name":"NutritionTab"},{"name":"EnergyBar"},{"name":"MacroTrio"},{"name":"MacroSplit"},{"name":"MacroRows"},{"name":"WaterGlasses"},{"name":"MealRow"},{"name":"DayStrip"},{"name":"WeekBars"},{"name":"KcalBars"},{"name":"FoodRow"},{"name":"LogWindow"},{"name":"FoodDetail"},{"name":"CameraView"},{"name":"AiResult"},{"name":"TextLog"},{"name":"QuickAdd"},{"name":"RecipeForm"},{"name":"MealPage"},{"name":"NutrientsPage"},{"name":"HistoryPage"},{"name":"GoalsForm"},{"name":"WeightForm"},{"name":"DayArea"},{"name":"DayTab"},{"name":"CheckRow"},{"name":"Checklist"},{"name":"RoutineProgress"},{"name":"WeekScroller"},{"name":"DayTimeline"},{"name":"SwapStage"},{"name":"PlaceMap"},{"name":"EventPage"},{"name":"CalendarPage"},{"name":"RoutinesPage"},{"name":"NewEntry"},{"name":"EditList"},{"name":"TaskList"},{"name":"TomorrowCard"},{"name":"TodayStage"},{"name":"SessionShape"},{"name":"WeekMedals"},{"name":"GoalJourney"},{"name":"MomentCard"},{"name":"WeekCard"},{"name":"TodayFold"},{"name":"DetectedNote"},{"name":"DaySteps"},{"name":"Planner"},{"name":"AgendaCard"},{"name":"DayDone"},{"name":"DayDial"},{"name":"TabDial"},{"name":"WeekDial"},{"name":"TabStage"},{"name":"AyriButton"},{"name":"AyriChat"},{"name":"LaunchSequence"},{"name":"MorningTour"},{"name":"FeelScale"},{"name":"SayLine"},{"name":"TourQuestion"},{"name":"TourChips"},{"name":"HeadNote"},{"name":"Settings"},{"name":"SetGroup"},{"name":"SetRow"}]} */
(function () {
  'use strict';
  var React = window.React;
  var h = React.createElement;
  var useState = React.useState;
  var useEffect = React.useEffect;
  var useRef = React.useRef;
  var useMemo = React.useMemo;
  var useLayoutEffect = React.useLayoutEffect;

  /* ---------- helpers ---------- */
  function cx() {
    var out = [];
    for (var i = 0; i < arguments.length; i++) if (arguments[i]) out.push(arguments[i]);
    return out.join(' ');
  }
  function prefersReduced() {
    try { return window.matchMedia('(prefers-reduced-motion: reduce)').matches; } catch (e) { return false; }
  }
  function assign() {
    var o = {};
    for (var i = 0; i < arguments.length; i++) {
      var s = arguments[i];
      if (s) for (var k in s) if (Object.prototype.hasOwnProperty.call(s, k)) o[k] = s[k];
    }
    return o;
  }
  var TONES = {
    gold: { solid: 'var(--gold)', text: 'var(--gold-light)', plasma: '#c9a45a' },
    jade: { solid: 'var(--jade)', text: 'var(--jade-light)', plasma: '#3fae86' },
    copper: { solid: 'var(--copper)', text: 'var(--copper-light)', plasma: '#c8683a' },
    moon: { solid: 'var(--moon)', text: 'var(--moon-light)', plasma: '#4f74d0' },
    leaf: { solid: 'var(--leaf)', text: 'var(--leaf-light)', plasma: '#7f9a3e' },
    dawn: { solid: 'var(--dawn)', text: 'var(--dawn-light)', plasma: '#d4876a' },
    alert: { solid: 'var(--alert)', text: 'var(--alert-light)', plasma: '#b8443c' }
  };
  function tone(t) { return TONES[t] || TONES.gold; }
  var uid = 0;
  function useId(prefix) {
    var r = useRef(null);
    if (r.current === null) { uid += 1; r.current = (prefix || 'ng') + uid; }
    return r.current;
  }
  function useReady(delay) {
    var s = useState(prefersReduced());
    useEffect(function () {
      if (s[0]) return undefined;
      var id = setTimeout(function () { s[1](true); }, delay == null ? 80 : delay);
      return function () { clearTimeout(id); };
    }, []);
    return s[0];
  }
  function useCountUp(target, duration, delay) {
    var s = useState(prefersReduced() ? target : 0);
    var from = useRef(0);
    useEffect(function () {
      if (prefersReduced()) { s[1](target); return undefined; }
      var raf = 0;
      var start = from.current;
      var t0 = performance.now() + (delay || 0);
      function step(now) {
        var k = Math.max(0, Math.min((now - t0) / (duration || 1400), 1));
        var e = k === 1 ? 1 : 1 - Math.pow(2, -10 * k);
        var v = start + (target - start) * e;
        from.current = v;
        s[1](v);
        if (k < 1) raf = requestAnimationFrame(step);
      }
      raf = requestAnimationFrame(step);
      return function () { cancelAnimationFrame(raf); };
    }, [target]);
    return s[0];
  }
  function formatNumber(v, decimals) {
    return Number(v).toLocaleString('de-DE', { minimumFractionDigits: decimals || 0, maximumFractionDigits: decimals || 0 });
  }
  function clamp01(v) { return v < 0 ? 0 : (v > 1 ? 1 : v); }
  function lerp(a, b, t) { return a + (b - a) * t; }
  function smooth(v) { v = clamp01(v); return v * v * (3 - 2 * v); }
  function easeOut3(v) { v = clamp01(v); return 1 - Math.pow(1 - v, 3); }
  function bezier(x1, y1, x2, y2) {
    function at(a1, a2, t) { return ((1 - 3 * a2 + 3 * a1) * t + (3 * a2 - 6 * a1)) * t * t + 3 * a1 * t; }
    return function (x) {
      if (x <= 0) return 0;
      if (x >= 1) return 1;
      var lo = 0, hi = 1;
      for (var i = 0; i < 22; i++) { var m = (lo + hi) / 2; if (at(x1, x2, m) < x) lo = m; else hi = m; }
      return at(y1, y2, (lo + hi) / 2);
    };
  }
  var EASE_ZOOM = bezier(0.32, 0.72, 0, 1);
  var EASE_LUXE = bezier(0.22, 1, 0.36, 1);
  var CHART_ASPECT = 0.3;
  function useWidth(ref, fallback) {
    var s = useState(fallback);
    useLayoutEffect(function () {
      var el = ref.current;
      if (!el) return undefined;
      var last = fallback;
      function measure() { var w = el.clientWidth; if (w && w !== last) { last = w; s[1](w); } }
      measure();
      if (typeof ResizeObserver === 'undefined') return undefined;
      var ro = new ResizeObserver(measure);
      ro.observe(el);
      return function () { ro.disconnect(); };
    }, []);
    return s[0];
  }
  function outOfRange(v, low, high) {
    if (low != null && v < low) return 'low';
    if (high != null && v > high) return 'high';
    return null;
  }

  /* ---------- Icon ---------- */
  var STROKE = {
    heute: 'M3 18h18M7 18a5 5 0 0 1 10 0M12 5v3M5.2 9.2l2 2M18.8 9.2l-2 2M2.5 14.5h2M19.5 14.5h2',
    koerper: 'M3 12h4l3-7 4 14 3-7h4',
    training: 'M6 7v10M18 7v10M3 10v4M21 10v4M6 12h12',
    ernaehrung: 'M4 11h16a8 7 0 0 1-16 0zM9 3.5c0 2 1.2 2 1.2 4M13.5 3.5c0 2 1.2 2 1.2 4',
    tag: 'M4 6h16v14H4zM4 10h16M9 3v4M15 3v4',
    kalender: 'M7 5h10a3 3 0 0 1 3 3v9a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3zM4 10h16M9 3v4M15 3v4',
    plus: 'M12 5v14M5 12h14',
    chevron: 'M9 6l6 6-6 6',
    'chevron-down': 'M6 9l6 6 6-6',
    close: 'M6 6l12 12M18 6L6 18',
    check: 'M5 12.5l4.5 4.5L19 7.5',
    clock: 'M12 7.5V12l3 2M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0z',
    search: 'M16 16l4 4M17.5 11a6.5 6.5 0 1 1-13 0 6.5 6.5 0 0 1 13 0z',
    back: 'M15 5.5L8.5 12l6.5 6.5',
    info: 'M12 11v5.5M12 7.6v.01M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0z',
    run: 'M15.6 4.2a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM8.5 8.5l3.5-1.5 2.5 3 3 1M12 7l-2 5.5 3.5 2.5-1.5 5M10 12.5L8 16H4.5',
    bike: 'M9.5 16.5a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0zM21.5 16.5a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0zM6 16.5L9.5 9h6l2.5 7.5M9.5 9l3.5 7.5M8.5 6h3',
    walk: 'M13.7 4.2a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM12 7.5v6l-2.5 6.5M12 13.5l3 6.5M8.5 11l3.5-3.5 3.5 3',
    swim: 'M2.5 18c1.6 0 1.6-1.3 3.2-1.3s1.6 1.3 3.2 1.3 1.6-1.3 3.2-1.3 1.6 1.3 3.2 1.3 1.6-1.3 3.2-1.3 1.6 1.3 3 1.3M17.7 8.2a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM4 13.5l5.5-4 3.5 3 2.5-1.5',
    bolt: 'M13.5 2.5L5 13.5h6.5l-1 8 8.5-11h-6.5l1-8z',
    lotus: 'M13.7 5a1.7 1.7 0 1 1-3.4 0 1.7 1.7 0 0 1 3.4 0zM12 8.5v5M5 18.5c2.2-2.6 4.4-3.5 7-3.5s4.8.9 7 3.5M7 13l5-2.5 5 2.5',
    dots: 'M6 12h.01M12 12h.01M18 12h.01',
    heart: 'M12 19.5s-7-4.3-7-9.7A3.9 3.9 0 0 1 12 7.4a3.9 3.9 0 0 1 7 2.4c0 5.4-7 9.7-7 9.7z',
    lock: 'M7.5 11V8a4.5 4.5 0 0 1 9 0v3M6.5 11h11a1 1 0 0 1 1 1v7a1 1 0 0 1-1 1h-11a1 1 0 0 1-1-1v-7a1 1 0 0 1 1-1z',
    minus: 'M5 12h14',
    flag: 'M5.5 21V4M5.5 4.5h11l-2.2 4 2.2 4h-11',
    swap: 'M5 8h13l-3.5-3.5M19 16H6l3.5 3.5',
    mic: 'M12 3.5a3 3 0 0 0-3 3v4.5a3 3 0 0 0 6 0V6.5a3 3 0 0 0-3-3zM6 11a6 6 0 0 0 12 0M12 17v3.5',
    trash: 'M4.5 7h15M10 11v6M14 11v6M6.5 7l1 13h9l1-13M9.5 7V4.5h5V7',
    edit: 'M4.5 19.5h4l10-10-4-4-10 10v4zM13 7.5l3.5 3.5',
    repeat: 'M4.5 12a7.5 7.5 0 0 1 13-5.1M19.5 12a7.5 7.5 0 0 1-13 5.1M17.5 3.5v3.5H14M6.5 20.5V17H10',
    trophy: 'M8 4h8v5a4 4 0 0 1-8 0V4zM8 6H5.5a2.5 2.5 0 0 0 2.6 3.6M16 6h2.5a2.5 2.5 0 0 1-2.6 3.6M12 13v4M8.5 20h7M10 17h4',
    pin: 'M12 21s-6-5.4-6-10.5a6 6 0 0 1 12 0C18 15.6 12 21 12 21zM14 10.5a2 2 0 1 1-4 0 2 2 0 0 1 4 0z',
    grip: 'M9 7h.01M15 7h.01M9 12h.01M15 12h.01M9 17h.01M15 17h.01',
    camera: 'M4 8.5a2 2 0 0 1 2-2h2l1.5-2h5l1.5 2h2a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2zM15.5 12.5a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0z',
    barcode: 'M3.5 8V5.5a2 2 0 0 1 2-2H8M16 3.5h2.5a2 2 0 0 1 2 2V8M20.5 16v2.5a2 2 0 0 1-2 2H16M8 20.5H5.5a2 2 0 0 1-2-2V16M8 8v8M11 8v8M14 8v8M17 8v8',
    glass: 'M6 4h12l-1.5 15a1.5 1.5 0 0 1-1.5 1.4H9a1.5 1.5 0 0 1-1.5-1.4zM6.6 9.5h10.8',
    star: 'M12 4l2.4 4.9 5.4.8-3.9 3.8.9 5.4L12 16.4l-4.8 2.5.9-5.4-3.9-3.8 5.4-.8z',
    sunrise: 'M3 18h18M7 18a5 5 0 0 1 10 0M12 4v5M9.5 6.5L12 4l2.5 2.5M4.5 13.5l1.5 1M19.5 13.5l-1.5 1',
    sun: 'M16 12a4 4 0 1 1-8 0 4 4 0 0 1 8 0zM12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6L7 7M17 17l1.4 1.4M5.6 18.4L7 17M17 7l1.4-1.4',
    moon: 'M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10z',
    apple: 'M12 7.5c-2-1.5-6-1-6 3.5 0 4 2.5 8.5 4.5 8.5 1 0 1-.5 1.5-.5s.5.5 1.5.5c2 0 4.5-4.5 4.5-8.5 0-4.5-4-5-6-3.5zM12 7.5c0-2 1-3.5 2.5-4',
    scale: 'M6 4h12a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2zM8.5 10a4.5 4.5 0 0 1 7 0M12 10l1.4-2',
    sliders: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 5v4M9 15v4',
    copy: 'M9 9h10v11H9zM5 15V4h10',
    bookmark: 'M7 4h10v16l-5-3.5L7 20z',
    rain: 'M7 15a4 4 0 0 1-.4-8 5.5 5.5 0 0 1 10.6 1.5A3.3 3.3 0 0 1 17 15zM8.5 18l-1 2M12.5 18l-1 2M16.5 18l-1 2',
    bag: 'M5 8h14l-1 11.5a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 6 19.5zM9 8V6.5a3 3 0 0 1 6 0V8',
    alarm: 'M12 21a7.5 7.5 0 1 0 0-15 7.5 7.5 0 0 0 0 15zM12 10v3.5l2 1.5M4.5 5.5L7 3.5M19.5 5.5L17 3.5',
    bed: 'M3 19V6M21 19v-5a3 3 0 0 0-3-3h-8v6M3 15h18M6.5 12a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3z',
    video: 'M4 7.5a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2zM16 10.5l4-2.5v8l-4-2.5',
    bell: 'M6 16v-5a6 6 0 0 1 12 0v5l1.5 2h-15zM10 20.5a2 2 0 0 0 4 0',
    route: 'M6 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM18 9a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM8 17h7.5a3 3 0 0 0 0-6h-7a3 3 0 0 1 0-6H16',
    list: 'M9 6h11M9 12h11M9 18h11M4.5 6h.01M4.5 12h.01M4.5 18h.01',
    arrow: 'M5 12h14M13 6l6 6-6 6'
  };
  var FILLED = {
    play: 'M7 4.5v15a1 1 0 0 0 1.5.86l12.5-7.5a1 1 0 0 0 0-1.72L8.5 3.64A1 1 0 0 0 7 4.5z',
    pause: 'M6.5 4h3a1.5 1.5 0 0 1 1.5 1.5v13a1.5 1.5 0 0 1-1.5 1.5h-3A1.5 1.5 0 0 1 5 18.5v-13A1.5 1.5 0 0 1 6.5 4zM14.5 4h3a1.5 1.5 0 0 1 1.5 1.5v13a1.5 1.5 0 0 1-1.5 1.5h-3a1.5 1.5 0 0 1-1.5-1.5v-13A1.5 1.5 0 0 1 14.5 4z',
    stop: 'M8 5h8a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3z',
    'heart-fill': 'M12 20s-7.5-4.6-7.5-10.4A4.1 4.1 0 0 1 12 7.2a4.1 4.1 0 0 1 7.5 2.4C19.5 15.4 12 20 12 20z',
    'star-fill': 'M12 4l2.4 4.9 5.4.8-3.9 3.8.9 5.4L12 16.4l-4.8 2.5.9-5.4-3.9-3.8 5.4-.8z'
  };
  function Icon(p) {
    var name = p.name;
    var filled = FILLED[name];
    var size = p.size || 22;
    return h('svg', {
      width: size, height: size, viewBox: '0 0 24 24',
      className: cx('ng-icon', p.className), style: p.style,
      role: p.label ? 'img' : undefined, 'aria-label': p.label, 'aria-hidden': p.label ? undefined : 'true',
      fill: filled ? 'currentColor' : 'none', stroke: filled ? 'none' : 'currentColor',
      strokeWidth: filled ? undefined : (p.strokeWidth || 1.9), strokeLinecap: 'round', strokeLinejoin: 'round'
    }, h('path', { d: filled || STROKE[name] || '' }));
  }
  Icon.names = Object.keys(STROKE).concat(Object.keys(FILLED));

  /* ---------- AiOrb ---------- */
  function AiOrb(p) {
    var size = p.size || 24;
    return h('span', { className: cx('ng-orb', p.className), 'aria-hidden': 'true', style: assign({ width: size, height: size }, p.style) },
      h('span', { className: 'ng-orb-swirl' }),
      h('span', { className: 'ng-orb-gloss' }));
  }

  /* ---------- Eyebrow ---------- */
  function Eyebrow(p) {
    return h('span', { className: cx('ng-eyebrow eyebrow', p.className), style: p.style, 'data-zoom': p.zoom, 'data-zoom-mode': p.zoom ? 'text' : undefined },
      h('span', { className: 'ng-dot', style: { background: tone(p.tone).solid } }),
      p.children);
  }

  /* ---------- MetricCard ---------- */
  function MetricCard(p) {
    var t = tone(p.tone);
    var interactive = typeof p.onPress === 'function';
    var Tag = interactive ? 'button' : 'div';
    return h(Tag, {
      type: interactive ? 'button' : undefined,
      onClick: p.onPress, 'aria-label': p.ariaLabel,
      className: cx('ng-material ng-card', interactive && 'ng-press', p.className),
      style: assign({ height: p.height }, p.style)
    },
      h(Eyebrow, { tone: p.tone, zoom: p.zoom ? 'title' : undefined }, p.label),
      h('span', { className: 'ng-card-value' },
        h('span', { className: p.size === 'l' ? 'metric-l ng-num' : 'metric ng-num', style: { color: t.text }, 'data-zoom': p.zoom ? 'value' : undefined, 'data-zoom-mode': p.zoom ? 'text' : undefined },
          p.value,
          p.unit ? h('span', { className: 'ng-unit' }, ' ' + p.unit) : null),
        p.caption ? h('span', { className: 'meta ng-muted', 'data-zoom': p.zoom ? 'caption' : undefined, 'data-zoom-mode': p.zoom ? 'text' : undefined }, p.caption) : null),
      p.children ? h('span', { className: 'ng-card-viz' }, p.children) : null);
  }

  /* ---------- LoadBars ---------- */
  function LoadBars(p) {
    var values = p.values || [];
    var max = p.max || Math.max.apply(null, values.concat(p.target ? [p.target[1]] : [])) * 1.1;
    var height = p.height || 50;
    var ready = useReady(p.delay == null ? 160 : p.delay);
    var t = tone(p.tone || 'copper');
    var band = p.target ? h('span', {
      className: 'ng-band',
      style: {
        bottom: (p.target[0] / max * height) + 'px',
        height: ((p.target[1] - p.target[0]) / max * height) + 'px',
        background: p.tone === 'copper' || !p.tone ? 'rgba(224,138,90,.12)' : 'rgba(247,243,236,.06)',
        borderColor: p.tone === 'copper' || !p.tone ? 'rgba(224,138,90,.45)' : 'rgba(247,243,236,.3)'
      }
    }) : null;
    return h('span', { className: cx('ng-bars', p.className), style: { height: height }, role: 'img', 'aria-label': p.label || ('Verlauf: ' + values.join(', ')) },
      band,
      values.map(function (v, i) {
        var last = i === values.length - 1;
        return h('span', {
          key: i, className: 'ng-bar',
          style: {
            height: height,
            background: last ? t.solid : 'var(--fill-strong)',
            transform: 'scaleY(' + (ready ? Math.max(0.03, v / max).toFixed(3) : 0.04) + ')',
            transitionDelay: (i * 60) + 'ms'
          }
        });
      }));
  }

  /* ---------- StageBar ---------- */
  var STAGE_COLORS = ['var(--stage-deep)', 'var(--stage-core)', 'var(--stage-rem)', 'var(--stage-awake)'];
  function StageBar(p) {
    var stages = p.stages || [];
    var readyRaw = useReady(p.delay == null ? 200 : p.delay);
    var ready = !!p.instant || readyRaw;
    var bar = h('span', { className: cx('ng-stages', p.instant && 'ng-stages-static'), style: { height: p.height || 8 }, 'data-zoom': p.zoom },
      stages.map(function (s, i) {
        return h('span', {
          key: i, className: 'ng-stage',
          style: {
            flex: s.value, background: s.color || STAGE_COLORS[i % 4],
            transform: 'scaleX(' + (ready ? 1 : 0) + ')', transitionDelay: (i * 130) + 'ms'
          }
        });
      }));
    if (!p.legend) return h('span', { className: p.className, role: 'img', 'aria-label': stages.map(function (s) { return s.label + ' ' + (s.duration || ''); }).join(', ') }, bar);
    return h('span', { className: cx('ng-stages-wrap', p.className) }, bar,
      h('span', { className: 'ng-legend' }, stages.map(function (s, i) {
        return h('span', { key: i, className: 'meta ng-legend-item' },
          h('span', { className: 'ng-dot', style: { background: s.color || STAGE_COLORS[i % 4] } }),
          s.label + (s.duration ? ' ' + s.duration : ''));
      })));
  }

  /* ---------- HourBars: der Tag in Stunden (bisher), z. B. verbrannte Kalorien ----------
     Vergangene Stunden neutral, die laufende Stunde im Ton, kommende als Punkte auf der Grundlinie. */
  function HourBars(p) {
    var values = p.values || [];
    var hours = p.hours || 24, height = p.height || 50;
    var max = p.max || Math.max.apply(null, values.concat([1])) * 1.08;
    var ready = useReady(p.delay == null ? 160 : p.delay);
    var t = tone(p.tone || 'copper');
    var cur = values.length - 1;
    var cells = [];
    for (var i = 0; i < hours; i++) {
      if (i < values.length) {
        cells.push(h('span', {
          key: i, className: 'ng-hbar',
          style: {
            height: height, background: i === cur ? t.solid : 'var(--fill-strong)',
            transform: 'scaleY(' + (ready ? Math.max(0.04, values[i] / max).toFixed(3) : 0.04) + ')',
            transitionDelay: Math.round(i * 22) + 'ms'
          }
        }));
      } else cells.push(h('span', { key: i, className: 'ng-hbar is-later' }));
    }
    return h('span', { className: cx('ng-hbars', p.className), style: { height: height }, role: 'img', 'aria-label': p.label || ('Bisher je Stunde: ' + values.join(', ')) }, cells);
  }

  /* ---------- GoalCurve: Summe über den Tag bis jetzt, gegen eine Ziellinie (z. B. Schritte) ---------- */
  function GoalCurve(p) {
    var values = p.values || [];
    var hours = p.hours || 24, W = 140, H = p.height || 50, pad = 4;
    var sum = 0, pts = [[0, 0]];
    values.forEach(function (v, i) { sum += v; pts.push([i + 1, sum]); });
    if (p.nowHour != null && pts.length) pts[pts.length - 1][0] = p.nowHour;
    var top = Math.max(p.goal || 0, sum) * 1.08 || 1;
    function X(hh) { return (hh / hours * W); }
    function Y(v) { return H - pad - (v / top) * (H - pad * 2); }
    var d = pts.map(function (q, i) { return (i ? 'L' : 'M') + X(q[0]).toFixed(1) + ' ' + Y(q[1]).toFixed(1); }).join(' ');
    var last = pts[pts.length - 1];
    var area = d + ' L' + X(last[0]).toFixed(1) + ' ' + (H - pad) + ' L0 ' + (H - pad) + ' Z';
    var ready = useReady(p.delay == null ? 160 : p.delay);
    var t = tone(p.tone || 'copper'), gid = useId('gc');
    var reached = p.goal && sum >= p.goal;
    return h('span', { className: cx('ng-gcurve', ready && 'is-ready', p.className), role: 'img', 'aria-label': p.label || ('Bis jetzt ' + sum + (p.goal ? ', Ziel ' + p.goal : '')) },
      h('svg', { viewBox: '0 0 ' + W + ' ' + H, width: '100%', height: H, preserveAspectRatio: 'none', 'aria-hidden': 'true' },
        h('defs', null, h('linearGradient', { id: gid, x1: 0, y1: 0, x2: 0, y2: 1 },
          h('stop', { offset: '0%', stopColor: t.plasma, stopOpacity: 0.32 }), h('stop', { offset: '100%', stopColor: t.plasma, stopOpacity: 0 }))),
        p.goal ? h('line', { className: 'ng-gcurve-goal', x1: 0, x2: W, y1: Y(p.goal), y2: Y(p.goal), stroke: reached ? t.solid : 'var(--ink-muted)', strokeWidth: 1, strokeDasharray: '3 3', vectorEffect: 'non-scaling-stroke' }) : null,
        h('path', { className: 'ng-gcurve-area', d: area, fill: 'url(#' + gid + ')' }),
        h('path', { className: 'ng-gcurve-line', d: d, pathLength: 1, fill: 'none', stroke: t.solid, strokeWidth: 2, strokeLinejoin: 'round', strokeLinecap: 'round', vectorEffect: 'non-scaling-stroke' })),
      h('span', { className: 'ng-gcurve-dot', style: { left: (X(last[0]) / W * 100) + '%', top: Y(last[1]), background: t.solid, boxShadow: '0 0 10px ' + t.plasma } }));
  }

  /* ---------- TrendChart ---------- */
  function TrendChart(p) {
    var values = p.values || [];
    var labels = p.labels || [];
    var W = p.width || 322, H = p.height || 96;
    var unit = p.unit == null ? 'ms' : p.unit;
    var dec = p.decimals || 0;
    var fmt = p.format || function (v) { return formatNumber(v, dec); };
    var t = tone(p.tone || 'gold');
    var band = p.band && p.band.length === 2 ? p.band : null;
    var gid = useId('ngtrend');
    var d0 = p.delay == null ? 200 : p.delay;
    var drawMs = p.drawMs || 1700;
    var readyRaw = useReady(d0);
    var settledRaw = useReady(d0 + drawMs - 100);
    var ready = !!p.instant || readyRaw, settled = !!p.instant || settledRaw;
    var sc = useState(-1); var scrub = sc[0], setScrub = sc[1];
    var active = useRef(false), timer = useRef(0), tipRef = useRef(null);
    var geo = useMemo(function () {
      var lo = Math.min.apply(null, values.concat(band ? [band[0]] : []));
      var hi = Math.max.apply(null, values.concat(band ? [band[1]] : []));
      var pad = (hi - lo) * 0.16 || 1;
      var mn = p.min != null ? p.min : (band ? lo - pad : lo - 4);
      var mx = p.max != null ? p.max : (band ? hi + pad : hi + 3);
      var top = 12, bot = 8, n = values.length;
      function yOf(v) { return top + (1 - (v - mn) / (mx - mn || 1)) * (H - top - bot); }
      var pts = values.map(function (v, i) { return [n > 1 ? i * (W / (n - 1)) : W / 2, yOf(v)]; });
      var d = pts.length ? 'M' + pts[0][0].toFixed(1) + ' ' + pts[0][1].toFixed(1) : '';
      var len = 0;
      for (var i = 0; i < pts.length - 1; i++) {
        var p0 = pts[i - 1] || pts[i], p1 = pts[i], p2 = pts[i + 1], p3 = pts[i + 2] || p2;
        var c1x = p1[0] + (p2[0] - p0[0]) / 6, c1y = p1[1] + (p2[1] - p0[1]) / 6;
        var c2x = p2[0] - (p3[0] - p1[0]) / 6, c2y = p2[1] - (p3[1] - p1[1]) / 6;
        d += ' C' + c1x.toFixed(1) + ' ' + c1y.toFixed(1) + ' ' + c2x.toFixed(1) + ' ' + c2y.toFixed(1) + ' ' + p2[0].toFixed(1) + ' ' + p2[1].toFixed(1);
        len += Math.hypot(p2[0] - p1[0], p2[1] - p1[1]);
      }
      var out = band ? values.some(function (v) { return v < band[0] || v > band[1]; }) : false;
      return {
        pts: pts, line: d, area: d + ' L' + W + ' ' + H + ' L0 ' + H + ' Z', len: Math.ceil(len * 1.12) + 2,
        avgY: p.average != null ? yOf(p.average) : null,
        bandY: band ? [yOf(band[1]), yOf(band[0])] : null, out: out
      };
    }, [values.join(','), W, H, p.min, p.max, p.average, band ? band.join(',') : '']);
    useEffect(function () { return function () { clearTimeout(timer.current); }; }, []);
    function idxFrom(e) {
      var r = e.currentTarget.getBoundingClientRect();
      var x = (e.clientX - r.left) / r.width * W;
      var n = values.length - 1;
      return Math.max(0, Math.min(n, Math.round(x / (W / Math.max(1, n)))));
    }
    function set(i) {
      if (i !== scrub) { setScrub(i); if (p.onScrub) p.onScrub(i); }
    }
    var shown = scrub >= 0 ? scrub : values.length - 1;
    var pt = geo.pts[shown] || [0, 0];
    var sv = values[shown] || 0;
    var dotOut = band ? (sv < band[0] || sv > band[1]) : false;
    var withTip = p.tooltip !== false;
    var tipW = tipRef.current ? tipRef.current.offsetWidth : 92;
    var tipLeft = Math.max(0, Math.min(W - tipW, pt[0] - tipW / 2));
    var lineStyle = { strokeDasharray: geo.len, strokeDashoffset: ready ? 0 : geo.len, transitionDuration: drawMs + 'ms' };
    return h('div', {
      className: cx('ng-chart', p.className),
      style: assign({ width: W, height: H }, p.style),
      'data-zoom': p.zoom,
      role: 'img',
      'aria-label': p.label || ('Verlauf: ' + values.map(function (v, i) { return (labels[i] || '') + ' ' + fmt(v) + ' ' + unit; }).join(', ')),
      onPointerDown: function (e) {
        try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { }
        active.current = true; clearTimeout(timer.current); set(idxFrom(e));
      },
      onPointerMove: function (e) { if (active.current) set(idxFrom(e)); },
      onPointerUp: function () {
        active.current = false; clearTimeout(timer.current);
        timer.current = setTimeout(function () { setScrub(-1); if (p.onScrub) p.onScrub(-1); }, 1100);
      },
      onPointerCancel: function () { active.current = false; setScrub(-1); if (p.onScrub) p.onScrub(-1); }
    },
      h('svg', { width: W, height: H, viewBox: '0 0 ' + W + ' ' + H, 'aria-hidden': 'true', className: 'ng-chart-svg' },
        h('defs', null,
          h('linearGradient', { id: gid, x1: 0, y1: 0, x2: 0, y2: 1 },
            h('stop', { offset: 0, style: { stopColor: t.solid, stopOpacity: 0.32 } }),
            h('stop', { offset: 1, style: { stopColor: t.solid, stopOpacity: 0 } })),
          geo.out ? h('clipPath', { id: gid + 'o', clipPathUnits: 'userSpaceOnUse' },
            h('rect', { x: -12, y: -40, width: W + 24, height: geo.bandY[0] + 40 }),
            h('rect', { x: -12, y: geo.bandY[1], width: W + 24, height: H - geo.bandY[1] + 40 })) : null),
        geo.bandY ? h('g', { className: 'ng-chart-band', style: { opacity: ready ? 1 : 0 } },
          h('rect', { x: 0, y: geo.bandY[0], width: W, height: Math.max(0, geo.bandY[1] - geo.bandY[0]) }),
          h('line', { x1: 0, x2: W, y1: geo.bandY[0], y2: geo.bandY[0] }),
          h('line', { x1: 0, x2: W, y1: geo.bandY[1], y2: geo.bandY[1] })) : null,
        geo.avgY != null ? h('line', { x1: 0, x2: W, y1: geo.avgY, y2: geo.avgY, className: 'ng-chart-avg' }) : null,
        h('path', { d: geo.area, fill: 'url(#' + gid + ')', className: 'ng-chart-area', style: { opacity: ready ? 1 : 0, transitionDelay: p.instant ? '0ms' : undefined } }),
        h('path', { d: geo.line, fill: 'none', className: 'ng-chart-line', style: assign({ stroke: t.text }, lineStyle) }),
        geo.out ? h('path', { d: geo.line, fill: 'none', className: 'ng-chart-line', clipPath: 'url(#' + gid + 'o)', style: assign({ stroke: 'var(--alert-light)' }, lineStyle) }) : null),
      geo.avgY != null ? h('span', { className: 'ng-chart-avglbl', style: { top: (geo.avgY - 15) + 'px' } }, 'Ø ' + fmt(p.average)) : null,
      h('span', { className: 'ng-chart-hair', style: { transform: 'translateX(' + pt[0].toFixed(1) + 'px)', opacity: scrub >= 0 ? 1 : 0 } }),
      h('span', { className: 'ng-chart-dot', style: { transform: 'translate(' + pt[0].toFixed(1) + 'px,' + pt[1].toFixed(1) + 'px)', opacity: settled || scrub >= 0 ? 1 : 0 } },
        h('span', { className: 'ng-halo', style: { background: dotOut ? 'var(--alert-light)' : t.text } }),
        h('span', { className: 'ng-chart-core', style: dotOut ? { background: '#ffe6e2', boxShadow: '0 0 0 2px var(--ground), 0 0 14px rgba(238, 111, 106, .9)' } : null })),
      withTip ? h('span', { ref: tipRef, className: 'ng-chart-tip meta', style: { transform: 'translateX(' + tipLeft.toFixed(1) + 'px)', opacity: scrub >= 0 ? 1 : 0 } },
        (labels[shown] || '') + ' · ' + fmt(sv) + (unit ? ' ' + unit : '')) : null);
  }

  /* ---------- RecoveryDial ---------- */
  function RecoveryDial(p) {
    var value = p.value == null ? 78 : p.value;
    var max = p.max || 100;
    var size = p.size || 280;
    var s = size / 280;
    var t = tone(p.tone || 'jade');
    var readyRaw = useReady(120);
    var settledRaw = useReady(1900);
    var counted = useCountUp(value, 1400, 380);
    var ready = !!p.instant || readyRaw, settled = !!p.instant || settledRaw;
    var shown = p.instant ? value : counted;
    var N = 60, lit = Math.round(Math.min(1, value / max) * N);
    var ticks = [];
    for (var i = 0; i <= N; i++) {
      var major = i % 5 === 0;
      var th = (major ? 15 : 9) * s, tw = (major ? 2.8 : 1.9) * s;
      var ang = -135 + 270 * i / N;
      var on = ready && i <= lit;
      ticks.push(h('span', {
        key: i, className: 'ng-tick',
        style: {
          width: tw, height: th, marginLeft: -tw / 2, marginTop: -th / 2, left: size / 2, top: size / 2,
          background: on ? t.solid : (major ? 'var(--tick-major-off)' : 'var(--tick-off)'),
          opacity: on ? (0.38 + 0.62 * (i / Math.max(1, lit))).toFixed(2) : 1,
          transform: 'rotate(' + ang.toFixed(2) + 'deg) translateY(-' + (118 * s - th / 2).toFixed(2) + 'px)',
          transitionDelay: settled ? '0ms' : (420 + i * 17) + 'ms'
        }
      }));
    }
    var markAng = -135 + 270 * lit / N;
    var interactive = typeof p.onPress === 'function';
    var Tag = interactive ? 'button' : 'div';
    return h(Tag, {
      type: interactive ? 'button' : undefined, onClick: p.onPress,
      className: cx('ng-dial', interactive && 'ng-press', p.instant && 'ng-dial-static', p.className),
      style: assign({ width: size, height: size }, p.style), 'data-zoom': p.zoom,
      'aria-label': (p.label || 'Erholung') + ' ' + value + ' von ' + max + (interactive ? ', Details öffnen' : ''),
      role: interactive ? undefined : 'img'
    },
      h('svg', { className: 'ng-dial-bezel', width: size, height: size, viewBox: '0 0 280 280', 'aria-hidden': 'true' },
        h('circle', { cx: 140, cy: 140, r: 133, fill: 'none', stroke: 'rgba(201,164,90,.42)', strokeWidth: 1.6, strokeLinecap: 'round', strokeDasharray: '0.6 6.4' })),
      ticks,
      h('span', {
        className: 'ng-dial-mark', 'aria-hidden': 'true',
        style: { left: size / 2, top: size / 2, opacity: ready ? 1 : 0, transform: 'rotate(' + markAng.toFixed(2) + 'deg) translateY(-' + (129 * s).toFixed(1) + 'px)', transitionDelay: settled ? '0ms' : (420 + lit * 17) + 'ms' }
      },
        h('span', { className: 'ng-halo', style: { background: t.solid } }),
        h('span', { className: 'ng-dial-mark-core' })),
      h('span', { className: 'ng-dial-center', 'aria-hidden': 'true' },
        h(Eyebrow, { tone: p.tone || 'jade', className: 'ng-dial-label' }, (p.label || 'Erholung').toUpperCase()),
        h('span', { className: 'numeral-xl ng-num ng-dial-value', style: { fontSize: Math.round(112 * s) + 'px' } }, Math.round(shown)),
        p.delta ? h('span', { className: 'meta', style: { color: t.text } }, p.delta) : null));
  }

  /* ---------- StatusPill ---------- */
  function StatusPill(p) {
    var t = tone(p.tone || 'jade');
    var icon = p.icon === 'none' ? null : h('svg', { width: 14, height: 14, viewBox: '0 0 14 14', 'aria-hidden': 'true' },
      h('rect', { x: 1, y: 8, width: 3, height: 5, rx: 1, fill: t.solid }),
      h('rect', { x: 5.5, y: 5, width: 3, height: 8, rx: 1, fill: t.solid }),
      h('rect', { x: 10, y: 1.5, width: 3, height: 11.5, rx: 1, fill: t.solid }));
    return h('span', { className: cx('ng-pill callout', p.className), style: p.style }, icon, p.children);
  }

  /* ---------- InsightRow ---------- */
  function InsightRow(p) {
    var st = useState(!!p.defaultOpen);
    var open = p.open != null ? p.open : st[0];
    function toggle() { if (p.onToggle) p.onToggle(!open); if (p.open == null) st[1](!open); }
    var did = useId('ngins');
    return h('div', { className: cx('ng-material ng-insight', p.className), style: p.style },
      h('button', { type: 'button', className: 'ng-insight-head', onClick: toggle, 'aria-expanded': open ? 'true' : 'false', 'aria-controls': did },
        h(AiOrb, { size: 24 }),
        h('span', { className: 'ng-insight-line body' },
          h('span', { className: 'ng-strong' }, p.title || 'AyriAI'),
          h('span', { className: 'ng-soft' }, ' · ' + (p.text || ''))),
        h(Icon, { name: 'chevron-down', size: 14, strokeWidth: 2.4, className: 'ng-chev', style: { transform: open ? 'rotate(180deg)' : 'rotate(0deg)' } })),
      h('div', { id: did, className: 'ng-fold', style: { gridTemplateRows: open ? '1fr' : '0fr' } },
        h('div', { className: 'ng-fold-inner' },
          h('p', { className: 'ng-insight-detail' }, p.detail))));
  }

  /* ---------- PlayButton ---------- */
  function PlayButton(p) {
    var size = p.size || 56;
    return h('button', {
      type: 'button', className: cx('ng-play', p.className), onClick: p.onPress,
      'aria-label': p.label || (p.playing ? 'Training beenden' : 'Training starten'),
      style: assign({ width: size, height: size }, p.style)
    }, h(Icon, { name: p.playing ? 'stop' : 'play', size: Math.round(size * 0.36), style: p.playing ? null : { marginLeft: 2 } }));
  }

  /* ---------- SlideToConfirm ---------- */
  function SlideToConfirm(p) {
    var side = p.side === 'end' ? 'end' : 'start';
    var trackRef = useRef(null);
    var W = useWidth(trackRef, 322);
    var KNOB = 52, INSET = 4;
    var xmax = Math.max(0, W - KNOB - INSET * 2);
    var rest = side === 'start' ? 0 : xmax;
    var dir = side === 'start' ? 1 : -1;
    var xs = useState(null); var x = xs[0] == null ? rest : xs[0];
    var ds = useState(false); var dragging = ds[0];
    var ns = useState(false); var nudging = ns[0];
    var dn = useState(false); var done = dn[0];
    var drag = useRef(null), justDragged = useRef(false), timers = useRef([]);
    var latest = useRef(p); latest.current = p;
    useEffect(function () { return function () { timers.current.forEach(clearTimeout); }; }, []);
    useEffect(function () { xs[1](null); dn[1](false); }, [side]);
    function later(fn, ms) { timers.current.push(setTimeout(fn, ms)); }
    function progressOf(px) { return xmax ? clamp01(dir > 0 ? px / xmax : (xmax - px) / xmax) : 0; }
    function report(v) { if (latest.current.onProgress) latest.current.onProgress(v); }
    function confirm() {
      if (latest.current.disabled) return;
      ds[1](false); ns[1](false); xs[1](side === 'start' ? xmax : 0); dn[1](true); report(1);
      later(function () { report(0); if (latest.current.onConfirm) latest.current.onConfirm(); }, 260);
      later(function () { xs[1](null); dn[1](false); }, 1100);
    }
    function down(e) {
      if (p.disabled || (e.button != null && e.button !== 0)) return;
      var tr = trackRef.current, r = tr.getBoundingClientRect();
      drag.current = { id: e.pointerId, x0: e.clientX, base: x, last: x, k: (r.width / (tr.offsetWidth || 1)) || 1, moved: false, samples: [[performance.now(), e.clientX]] };
      try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { }
    }
    function move(e) {
      var d = drag.current;
      if (!d || d.id !== e.pointerId) return;
      var dx = (e.clientX - d.x0) / d.k;
      if (!d.moved) { if (Math.abs(dx) < 3) return; d.moved = true; ds[1](true); ns[1](false); }
      var nx = Math.max(0, Math.min(xmax, d.base + dx));
      d.last = nx;
      xs[1](nx); report(progressOf(nx));
      var now = performance.now();
      d.samples.push([now, e.clientX]);
      while (d.samples.length > 2 && now - d.samples[0][0] > 90) d.samples.shift();
    }
    function up(e, cancelled) {
      var d = drag.current;
      if (!d || d.id !== e.pointerId) return;
      drag.current = null;
      if (!d.moved) return;
      justDragged.current = true;
      later(function () { justDragged.current = false; }, 60);
      ds[1](false);
      var a = d.samples[0], b = d.samples[d.samples.length - 1];
      var v = (b[1] - a[1]) / Math.max(1, b[0] - a[0]) / d.k * dir;
      var pr = progressOf(d.last);
      if (!cancelled && (pr >= (p.threshold || 0.86) || (pr > 0.5 && v > 0.6))) confirm();
      else { xs[1](null); report(0); }
    }
    function click(e) {
      if (justDragged.current) { justDragged.current = false; return; }
      if (e.detail === 0) { confirm(); return; }
      ns[1](true);
      xs[1](side === 'start' ? Math.min(xmax, 26) : Math.max(0, xmax - 26));
      later(function () { ns[1](false); xs[1](null); }, 170);
    }
    var pr = progressOf(x);
    var reach = INSET + KNOB / 2;
    var fullTrail = Math.max(reach, W - reach);
    return h('div', {
      ref: trackRef, style: p.style,
      className: cx('ng-slide', side === 'end' && 'ng-slide-back', dragging && 'is-drag', nudging && 'is-nudge', done && 'is-done', p.className)
    },
      h('span', { className: 'ng-slide-trail', 'aria-hidden': 'true', style: { left: 0, width: side === 'start' ? x + reach : fullTrail, opacity: side === 'start' ? 1 : 0 } }),
      h('span', { className: 'ng-slide-trail ng-slide-trail-back', 'aria-hidden': 'true', style: { right: 0, width: side === 'end' ? W - x - reach : fullTrail, opacity: side === 'end' ? 1 : 0 } }),
      h('span', {
        className: 'ng-slide-label', 'aria-hidden': 'true',
        style: { left: side === 'start' ? INSET + KNOB : 0, right: side === 'start' ? 0 : INSET + KNOB, opacity: Math.max(0, 1 - pr * 1.9), translate: (dir * pr * 26).toFixed(1) + 'px 0' }
      }, h('span', { className: 'ng-slide-shine' }, p.label || 'Zum Starten schieben')),
      h('button', {
        type: 'button', className: 'ng-slide-knob', disabled: p.disabled,
        'aria-label': p.ariaLabel || p.label || 'Bestätigen',
        style: { transform: 'translateX(' + x.toFixed(1) + 'px)' },
        onPointerDown: down, onPointerMove: move,
        onPointerUp: function (e) { up(e, false); }, onPointerCancel: function (e) { up(e, true); },
        onClick: click
      },
        h('span', { className: 'ng-slide-icon', style: { opacity: side === 'start' ? 1 : 0, scale: side === 'start' ? '1' : '.5' } }, h(Icon, { name: p.icon || 'play', size: 22 })),
        h('span', { className: 'ng-slide-icon', style: { opacity: side === 'end' ? 1 : 0, scale: side === 'end' ? '1' : '.5' } }, h(Icon, { name: p.endIcon || 'stop', size: 18 }))));
  }

  /* ---------- SessionCard ---------- */
  function SessionCard(p) {
    var phases = p.phases || [
      { name: 'Einlaufen', detail: '15 min', minutes: 15 },
      { name: '6 × 800 m', detail: '4:05–4:15 /km', minutes: 27, main: true },
      { name: 'Auslaufen', detail: '10 min', minutes: 10 }
    ];
    var reps = p.reps || 6;
    var timeScale = p.timeScale || 30;
    var total = phases.reduce(function (a, ph) { return a + ph.minutes * 60; }, 0);
    var mainIdx = Math.max(0, phases.findIndex ? phases.findIndex(function (ph) { return ph.main; }) : 1);
    var rs = useState(false); var running = rs[0], setRunning = rs[1];
    var ss = useState(0); var sim = ss[0], setSim = ss[1];
    var paused = useRef(false);
    paused.current = !!p.paused;
    var iv = useRef(0);
    useEffect(function () { return function () { clearInterval(iv.current); }; }, []);
    function info(T) {
      var acc = 0, idx = phases.length - 1, start = 0;
      for (var i = 0; i < phases.length; i++) {
        var d = phases[i].minutes * 60;
        if (T < acc + d) { idx = i; start = acc; break; }
        acc += d;
      }
      var rep = 0;
      if (idx === mainIdx) rep = Math.min(reps, Math.floor((T - start) / (phases[mainIdx].minutes * 60 / reps)) + 1);
      else if (idx > mainIdx) rep = reps;
      return { phase: idx, rep: rep, elapsed: T, progress: Math.min(1, T / total) };
    }
    function start() {
      clearInterval(iv.current);
      setSim(0); setRunning(true);
      if (p.onStart) p.onStart();
      var T = 0;
      iv.current = setInterval(function () {
        if (paused.current) return;
        T += timeScale * 0.2;
        if (T >= total) { clearInterval(iv.current); setRunning(false); setSim(0); if (p.onStop) p.onStop(true); return; }
        setSim(T);
        if (p.onTick) p.onTick(info(T));
      }, 200);
    }
    function stop() { clearInterval(iv.current); setRunning(false); setSim(0); if (p.onStop) p.onStop(false); }
    var cur = info(sim);
    var prog = running ? cur.progress : 0;
    var curPhase = running ? cur.phase : mainIdx;
    var label = running ? (p.paused ? 'PAUSIERT' : 'LÄUFT') : (p.label || 'JETZT DRAN');
    var cols = phases.map(function (ph, i) { return i === mainIdx ? '1.35fr' : '1fr'; }).join(' ');
    return h('section', { className: cx('ng-material ng-session', p.className), style: p.style, 'aria-label': p.title || 'Training' },
      h('div', { className: 'ng-row-between' },
        h(Eyebrow, { tone: 'copper' }, label),
        h('span', { className: 'meta ng-muted' }, p.meta || '52 min · Zone 4')),
      h('span', { className: 'title' }, p.title || 'Intervalle 6 × 800 m'),
      h('div', { className: 'ng-timeline', 'aria-hidden': 'true' },
        phases.map(function (ph, i) {
          if (i !== mainIdx) return h('span', { key: i, className: 'ng-seg', style: { flex: ph.minutes } });
          var blocks = [];
          for (var r = 0; r < reps; r++) {
            var done = running && (cur.phase > mainIdx || (cur.phase === mainIdx && r < cur.rep - 1));
            var now = running && cur.phase === mainIdx && r === cur.rep - 1;
            blocks.push(h('span', { key: r, className: 'ng-rep', style: { background: done ? 'rgba(224,138,90,.85)' : (now ? 'var(--copper-light)' : 'rgba(224,138,90,.38)') } }));
          }
          return h('span', { key: i, className: 'ng-seg ng-seg-main', style: { flex: ph.minutes } }, blocks);
        }),
        h('span', { className: 'ng-prog', style: { transform: 'scaleX(' + prog.toFixed(4) + ')', opacity: running ? 1 : 0 } }),
        h('span', { className: 'ng-head', style: { left: (prog * 100).toFixed(2) + '%', opacity: running ? 1 : 0 } })),
      h('div', { className: 'ng-phases', style: { gridTemplateColumns: cols } },
        phases.map(function (ph, i) {
          var on = i === curPhase;
          return h('span', { key: i, className: 'ng-chip', style: { background: on ? 'var(--fill-active)' : 'var(--fill-faint)', boxShadow: 'inset 0 0 0 .5px ' + (on ? 'var(--hairline-strong)' : 'var(--hairline)') } },
            h('span', { className: 'callout ng-ellipsis' }, ph.name),
            h('span', { className: 'meta', style: { color: ph.main ? 'var(--copper-light)' : 'var(--ink-muted)' } }, ph.detail));
        })),
      h(SlideToConfirm, {
        side: running ? 'end' : 'start', icon: 'play', endIcon: 'stop',
        label: running ? (p.stopLabel || 'Zum Beenden schieben') : (p.startLabel || 'Zum Starten schieben'),
        ariaLabel: running ? 'Training beenden' : 'Training starten',
        onConfirm: running ? stop : start, onProgress: p.onSlide
      }));
  }

  /* ---------- FactorRow ---------- */
  function FactorRow(p) {
    var ready = useReady(p.delay == null ? 260 : p.delay);
    var on = (p.active == null ? true : p.active) && ready;
    return h('div', { className: cx('ng-factor', p.className), style: p.style },
      h('div', { className: 'ng-row-between' },
        h('span', { className: 'body ng-body' }, p.name),
        h('span', { className: 'body ng-strong ng-num' }, p.value)),
      h('span', { className: 'ng-track' },
        h('span', { className: 'ng-fill', style: { background: tone(p.tone).text, transform: 'scaleX(' + (on ? Math.max(0, Math.min(1, p.ratio || 0)) : 0) + ')', transitionDelay: (p.stagger || 0) + 'ms' } })));
  }

  /* ---------- Glass ---------- */
  function GlassButton(p) {
    var size = p.size || 48;
    return h('button', {
      type: 'button', className: cx('ng-glass ng-spring ng-glass-btn', p.className), onClick: p.onPress,
      'aria-label': p.label, style: assign({ width: size, height: size }, p.style)
    }, p.children || (p.icon ? h(Icon, { name: p.icon, size: Math.round(size * 0.45) }) : null));
  }
  function GlassGroup(p) {
    return h('div', { className: cx('ng-glass ng-spring ng-glass-group', p.className), style: p.style, role: 'group', 'aria-label': p.label },
      (p.items || []).map(function (it, i) {
        return h('button', { key: i, type: 'button', className: 'ng-glass-item', onClick: it.onPress, 'aria-label': it.label },
          it.content || (it.icon ? h(Icon, { name: it.icon, size: 21 }) : null));
      }),
      p.children);
  }

  /* ---------- TabBar ---------- */
  var DEFAULT_TABS = [
    { label: 'Heute', icon: 'heute' }, { label: 'Training', icon: 'training' },
    { label: 'Ernährung', icon: 'ernaehrung' }, { label: 'Tag', icon: 'tag' }
  ];
  function TabBar(p) {
    var tabs = p.tabs || DEFAULT_TABS;
    var st = useState(p.defaultValue || 0);
    var value = p.value != null ? p.value : st[0];
    var sq = useState(false);
    var timer = useRef(0);
    useEffect(function () { return function () { clearTimeout(timer.current); }; }, []);
    function pick(i) {
      if (i === value) return;
      if (p.value == null) st[1](i);
      if (p.onChange) p.onChange(i);
      clearTimeout(timer.current); sq[1](true);
      timer.current = setTimeout(function () { sq[1](false); }, 220);
    }
    var n = tabs.length;
    return h('nav', { className: cx('ng-glass ng-tabbar', p.className), style: assign({ gridTemplateColumns: 'repeat(' + n + ', minmax(0, 1fr))' }, p.style), 'aria-label': p.label || 'Hauptnavigation' },
      h('span', {
        className: 'ng-lens', 'aria-hidden': 'true',
        style: {
          width: 'calc((100% - 8px) / ' + n + ')',
          background: sq[0] ? 'var(--lens-lit)' : 'var(--lens)',
          transform: 'translateX(' + (value * 100) + '%) scale(' + (sq[0] ? '1.16, 1.1' : '1, 1') + ')'
        }
      }),
      tabs.map(function (tb, i) {
        var on = i === value;
        return h('button', {
          key: i, type: 'button', className: 'ng-tab', onClick: function () { pick(i); },
          'aria-current': on ? 'page' : undefined, style: { color: on ? 'var(--gold-light)' : 'var(--ink)' }
        }, h(Icon, { name: tb.icon, size: 23, strokeWidth: 1.8 }), h('span', { className: 'tab-label' }, tb.label),
          p.dots && p.dots.indexOf(i) >= 0 ? h('span', { className: 'ng-tab-dot', 'aria-label': 'neu' }) : null);
      }));
  }

  /* ---------- LiveActivity ---------- */
  function LiveActivity(p) {
    var visible = p.visible == null ? true : p.visible;
    var prog = Math.max(0, Math.min(1, p.progress || 0));
    var C = 106.8;
    return h('div', {
      className: cx('ng-glass ng-live', p.className),
      style: assign({ opacity: visible ? 1 : 0, translate: visible ? '0px 0px' : '0px 24px', pointerEvents: visible ? 'auto' : 'none' }, p.style),
      role: 'status', 'aria-live': 'polite', 'aria-hidden': visible ? undefined : 'true'
    },
      h('span', { className: 'ng-live-ring' },
        h('svg', { width: 42, height: 42, viewBox: '0 0 42 42', 'aria-hidden': 'true' },
          h('circle', { cx: 21, cy: 21, r: 17, fill: 'none', stroke: 'var(--fill-strong)', strokeWidth: 3 }),
          h('circle', { cx: 21, cy: 21, r: 17, fill: 'none', stroke: 'var(--gold)', strokeWidth: 3, strokeLinecap: 'round', transform: 'rotate(-90 21 21)', className: 'ng-ring', style: { strokeDasharray: C, strokeDashoffset: (C * (1 - prog)).toFixed(2) } })),
        h('span', { className: 'ng-live-badge ng-num' }, p.badge || '')),
      h('span', { className: 'ng-live-text' },
        h('span', { className: 'ng-strong ng-ellipsis', style: { fontSize: 15 } }, p.title),
        h('span', { className: 'meta ng-num', style: { fontWeight: 500 } }, p.subtitle)),
      h('button', { type: 'button', className: 'ng-round ng-spring-btn', onClick: p.onTogglePause, 'aria-label': p.paused ? 'Fortsetzen' : 'Pausieren' },
        h(Icon, { name: p.paused ? 'play' : 'pause', size: 16 })));
  }

  /* ---------- Sheet ---------- */
  function Sheet(p) {
    var open = !!p.open;
    var t = tone(p.tone || 'gold');
    var dy = useState(0); var drag = useState(false);
    var start = useRef({ y: 0, t: 0, scale: 1 });
    var height = p.height || 572;
    useEffect(function () {
      if (!open) return undefined;
      function onKey(e) { if (e.key === 'Escape' && p.onClose) p.onClose(); }
      document.addEventListener('keydown', onKey);
      return function () { document.removeEventListener('keydown', onKey); };
    }, [open]);
    useEffect(function () { if (!open) { dy[1](0); drag[1](false); } }, [open]);
    function down(e) {
      if (e.target && e.target.closest && e.target.closest('button')) return;
      try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { }
      var r = e.currentTarget.getBoundingClientRect();
      start.current = { y: e.clientY, t: performance.now(), scale: (r.width / e.currentTarget.offsetWidth) || 1 };
      drag[1](true);
    }
    function move(e) {
      if (!drag[0]) return;
      var d = (e.clientY - start.current.y) / start.current.scale;
      dy[1](d > 0 ? d : d * 0.22);
    }
    function up() {
      if (!drag[0]) return;
      var v = dy[0] / Math.max(1, performance.now() - start.current.t);
      drag[1](false);
      if (dy[0] > 120 || v > 0.6) { if (p.onClose) p.onClose(); } else dy[1](0);
    }
    return h(React.Fragment, null,
      h('button', { type: 'button', tabIndex: -1, 'aria-label': 'Schließen', className: 'ng-dim', onClick: p.onClose, style: { opacity: open ? 1 : 0, pointerEvents: open ? 'auto' : 'none' } }),
      h('section', {
        className: cx('ng-sheet', p.className), role: 'dialog', 'aria-modal': 'true', 'aria-hidden': open ? undefined : 'true', 'aria-label': p.title || p.label,
        style: assign({ height: height, transform: open ? 'translateY(' + dy[0] + 'px)' : 'translateY(' + (height + 80) + 'px)', transition: drag[0] ? 'none' : undefined }, p.style)
      },
        h('div', { className: 'ng-sheet-head', onPointerDown: down, onPointerMove: move, onPointerUp: up, onPointerCancel: up },
          h('span', { className: 'ng-grabber', 'aria-hidden': 'true' }),
          h('div', { className: 'ng-row-between' },
            h(Eyebrow, { tone: p.tone, className: 'ng-sheet-label' }, p.label),
            h('button', { type: 'button', className: 'ng-round ng-spring-btn', onClick: p.onClose, 'aria-label': 'Schließen' }, h(Icon, { name: 'close', size: 14, strokeWidth: 2.6 }))),
          p.value != null ? h('div', { className: 'ng-sheet-value' },
            h('span', { className: 'numeral-l ng-num', style: { color: t.text } }, p.value),
            p.unit ? h('span', { className: 'ng-muted', style: { fontSize: 17, fontWeight: 500 } }, p.unit) : null) : null),
        h('div', { className: 'ng-sheet-body' },
          p.note ? h('div', { className: 'ng-note' }, h(AiOrb, { size: 22 }), h('span', { className: 'body ng-body' }, p.note)) : null,
          p.children)));
  }

  /* ---------- RangeIndicator ---------- */
  function RangeIndicator(p) {
    var min = p.min == null ? 0 : p.min, max = p.max == null ? 100 : p.max;
    var span = (max - min) || 1;
    function pos(v) { return clamp01((v - min) / span) * 100; }
    var low = p.low, high = p.high, value = p.value;
    var out = outOfRange(value, low, high);
    var readyRaw = useReady(p.delay == null ? 240 : p.delay);
    var ready = !!p.instant || readyRaw;
    var a = pos(low), b = pos(high), v = pos(value), mid = (a + b) / 2;
    var dec = p.decimals || 0;
    var fmt = p.format || function (x) { return formatNumber(x, dec); };
    var lag = p.stagger || 0;
    var dot = out ? 'var(--alert)' : (p.tone ? tone(p.tone).text : 'var(--ink)');
    function edge(x) { return x > 92 ? '-100% 0' : (x < 8 ? '0 0' : '-50% 0'); }
    return h('span', {
      className: cx('ng-range', p.size === 'l' && 'ng-range-l', p.labels && 'ng-range-labeled', p.instant && 'ng-range-static', p.className),
      style: p.style, 'data-zoom': p.zoom, role: 'img',
      'aria-label': p.label || ((p.name ? p.name + ' ' : '') + fmt(value) + (p.unit ? ' ' + p.unit : '') + ', Normalbereich ' + fmt(low) + ' bis ' + fmt(high) + (out ? (out === 'high' ? ', erhöht' : ', niedrig') : ''))
    },
      h('span', { className: 'ng-range-groove' },
        h('span', { className: 'ng-range-normal', style: { left: a + '%', width: Math.max(0, b - a) + '%', transform: 'scaleX(' + (ready ? 1 : 0) + ')', transitionDelay: lag + 'ms' } })),
      h('span', { className: 'ng-range-track', style: { transform: 'translateX(' + (ready ? v : mid).toFixed(2) + '%)', transitionDelay: (lag + 160) + 'ms' } },
        h('span', { className: 'ng-range-dot', style: { scale: ready ? '1' : '0', transitionDelay: (lag + 90) + 'ms' } },
          out ? h('span', { className: 'ng-halo', style: { background: 'var(--alert)' } }) : null,
          h('span', { className: 'ng-range-core', style: { background: dot } }))),
      p.labels ? h('span', { className: 'ng-range-labels', 'aria-hidden': 'true' },
        h('span', { style: { left: a + '%', translate: edge(a) } }, fmt(low)),
        h('span', { style: { left: b + '%', translate: edge(b) } }, fmt(high))) : null);
  }

  /* ---------- VitalsCard ---------- */
  function vitalStatus(it) {
    var o = outOfRange(it.value, it.low, it.high);
    return { out: o, word: o === 'high' ? (it.statusHigh || 'erhöht') : (o === 'low' ? (it.statusLow || 'niedrig') : '') };
  }
  function vitalFormat(it) {
    if (it.format) return it.format;
    var dec = it.decimals || 0;
    return function (v) {
      var s = formatNumber(Math.abs(v), dec);
      if (it.signed) return (v > 0 ? '+' : (v < 0 ? '−' : '±')) + s;
      return (v < 0 ? '−' : '') + s;
    };
  }
  function vitalRange(it, fmt) {
    return it.signed ? fmt(it.low) + ' bis ' + fmt(it.high) : fmt(it.low) + '–' + fmt(it.high);
  }
  function VitalRow(p) {
    var it = p.item, open = !!p.open;
    var rowRef = useRef(null);
    var w = Math.max(160, useWidth(rowRef, 346) - 28);
    var mounted = useState(open);
    var sc = useState(-1); var scrub = sc[0];
    var pid = useId('ngvit');
    useEffect(function () {
      if (open) { mounted[1](true); return undefined; }
      var id = setTimeout(function () { mounted[1](false); sc[1](-1); }, 600);
      return function () { clearTimeout(id); };
    }, [open]);
    var st = vitalStatus(it), fmt = vitalFormat(it);
    var labels = it.labels || [];
    var shownV = scrub >= 0 && it.series ? it.series[scrub] : it.value;
    var showPanel = (open || mounted[0]) && it.series && it.series.length > 1;
    return h('div', { ref: rowRef, className: cx('ng-vital-row', open && 'is-open'), 'data-vital': it.key, role: 'listitem' },
      h('button', { type: 'button', className: 'ng-vital-head', onClick: p.onToggle, 'aria-expanded': open ? 'true' : 'false', 'aria-controls': pid },
        h('span', { className: 'ng-vital-line' },
          h('span', { className: 'ng-vital-name' },
            h('span', { className: 'ng-vital-label', 'data-zoom': 'title', 'data-zoom-mode': 'text' }, it.label),
            st.out ? h('span', { className: 'meta ng-vital-status', 'data-zoom': 'status', 'data-zoom-mode': 'text' }, st.word) : null),
          h('span', { className: 'ng-vital-val', style: { translate: open ? '-44px 0' : '0 0' } },
            h('span', { className: 'vital-value ng-num', 'data-zoom': 'value', 'data-zoom-mode': 'text', style: { color: st.out ? 'var(--alert-light)' : 'var(--ink)' } }, fmt(shownV)),
            it.unit ? h('span', { className: 'meta ng-muted ng-vital-unit', 'data-zoom': 'unit', 'data-zoom-mode': 'text' }, it.unit) : null)),
        h(RangeIndicator, { zoom: 'range', value: it.value, low: it.low, high: it.high, min: it.min, max: it.max, format: fmt, unit: it.unit, name: it.label, delay: p.delay, stagger: p.stagger })),
      h('button', {
        type: 'button', className: 'ng-round ng-spring-btn ng-vital-info', tabIndex: open ? 0 : -1, 'aria-hidden': open ? undefined : 'true',
        'aria-label': it.label + ': Details öffnen',
        onClick: function (e) { if (p.onInfo) p.onInfo(it.key, rowRef.current, e); },
        style: { opacity: open ? 1 : 0, scale: open ? '1' : '.55', pointerEvents: open ? 'auto' : 'none', transitionDelay: open ? '150ms, 150ms' : '0ms, 0ms' }
      }, h(Icon, { name: 'info', size: 18, strokeWidth: 2 })),
      h('div', { id: pid, className: 'ng-fold', style: { gridTemplateRows: open ? '1fr' : '0fr' } },
        h('div', { className: 'ng-fold-inner' },
          showPanel ? h('div', { className: 'ng-vital-panel', style: { opacity: open ? 1 : 0 } },
            h('div', { className: 'ng-row-between' },
              h('span', { className: 'meta ng-soft', 'data-zoom': 'period', 'data-zoom-mode': 'text' }, scrub >= 0 ? (labels[scrub] || '') : (it.period || 'Letzte 12 Nächte')),
              h('span', { className: 'meta ng-muted', 'data-zoom': 'normal', 'data-zoom-mode': 'text' }, 'Normal ' + vitalRange(it, fmt))),
            h(TrendChart, {
              zoom: 'chart', values: it.series, labels: labels, unit: it.unit || '', format: fmt, tone: it.tone, band: [it.low, it.high],
              average: it.average, width: w, height: Math.round(w * CHART_ASPECT), delay: 140, drawMs: 1150, tooltip: false,
              onScrub: function (i) { sc[1](i); }
            })) : null)));
  }
  function VitalsCard(p) {
    var items = p.items || [];
    var st = useState(p.defaultOpen == null ? null : p.defaultOpen);
    var controlled = p.open !== undefined;
    var openKey = controlled ? p.open : st[0];
    function toggle(k) {
      var next = openKey === k ? null : k;
      if (!controlled) st[1](next);
      if (p.onToggle) p.onToggle(next);
    }
    var inRange = items.filter(function (it) { return !outOfRange(it.value, it.low, it.high); }).length;
    var base = p.delay == null ? 320 : p.delay;
    return h('section', { className: cx('ng-material ng-vitals', p.className), style: p.style, 'aria-label': p.title || 'Vitalwerte' },
      h('div', { className: 'ng-vitals-head' },
        h('div', { className: 'ng-vitals-titles' },
          h('h2', { className: 'section-title ng-vitals-title' }, p.title || 'Vitalwerte'),
          h('span', { className: 'meta ng-muted' }, p.caption || (inRange + ' von ' + items.length + ' im Normalbereich'))),
        p.meta ? h('span', { className: 'meta ng-muted ng-vitals-meta' }, p.meta) : null),
      h('div', { className: 'ng-vitals-list', role: 'list' },
        items.map(function (it, i) {
          return h(VitalRow, { key: it.key || i, item: it, open: openKey != null && openKey === it.key, onToggle: function () { toggle(it.key); }, onInfo: p.onInfo, delay: base, stagger: i * 70 });
        })));
  }

  /* ---------- DetailHeader ---------- */
  function DetailHeader(p) {
    var it = p.item || {};
    var ref = useRef(null);
    var w = useWidth(ref, p.width || 358);
    var sc = useState(-1); var scrub = sc[0];
    var st = vitalStatus(it), fmt = vitalFormat(it);
    var labels = it.labels || [];
    var shownV = scrub >= 0 && it.series ? it.series[scrub] : it.value;
    return h('div', { ref: ref, className: cx('ng-detail', p.className), style: p.style },
      p.kicker ? h('span', { className: 'meta ng-soft ng-zoom-in ng-detail-kicker' }, p.kicker) : null,
      h('h2', { className: 'title-large ng-detail-title', 'data-zoom': 'title', 'data-zoom-mode': 'text' }, it.label),
      h('div', { className: 'ng-detail-value' },
        h('span', { className: 'numeral-l ng-num', 'data-zoom': 'value', 'data-zoom-mode': 'text', style: { color: st.out ? 'var(--alert-light)' : 'var(--ink)' } }, fmt(shownV)),
        it.unit ? h('span', { className: 'ng-detail-unit', 'data-zoom': 'unit', 'data-zoom-mode': 'text' }, it.unit) : null,
        h('span', { className: 'ng-detail-status callout ng-zoom-in', style: st.out ? { color: 'var(--alert-light)' } : null },
          h('span', { className: 'ng-dot', style: { background: st.out ? 'var(--alert)' : 'var(--jade)' } }),
          h('span', { 'data-zoom': st.out ? 'status' : undefined, 'data-zoom-mode': 'text' }, st.out ? st.word : (p.okLabel || 'Im Normalbereich')))),
      h(RangeIndicator, { zoom: 'range', size: 'l', labels: true, instant: true, value: it.value, low: it.low, high: it.high, min: it.min, max: it.max, format: fmt, unit: it.unit, name: it.label }),
      it.series && it.series.length > 1 ? h('div', { className: 'ng-detail-chart' },
        h('div', { className: 'ng-row-between' },
          h('span', { className: 'meta ng-soft', 'data-zoom': 'period', 'data-zoom-mode': 'text' }, scrub >= 0 ? (labels[scrub] || '') : (it.period || 'Letzte 12 Nächte')),
          h('span', { className: 'meta ng-muted', 'data-zoom': 'normal', 'data-zoom-mode': 'text' }, 'Normal ' + vitalRange(it, fmt))),
        h(TrendChart, {
          zoom: 'chart', instant: true, values: it.series, labels: labels, unit: it.unit || '', format: fmt, tone: it.tone,
          band: [it.low, it.high], average: it.average, width: w, height: Math.round(w * CHART_ASPECT), tooltip: false,
          onScrub: function (i) { sc[1](i); }
        })) : null,
      p.note ? h('div', { className: 'ng-note ng-zoom-in' }, h(AiOrb, { size: 22 }), h('span', { className: 'body ng-body' }, p.note)) : null,
      p.children);
  }

  /* ---------- ZoomTransition ---------- */
  function zoomFrame(el) {
    var r = el.getBoundingClientRect();
    var W = el.offsetWidth || 1, H = el.offsetHeight || 1;
    return { left: r.left, top: r.top, k: (r.width / W) || 1, W: W, H: H };
  }
  function rectIn(el, f) {
    var r = el.getBoundingClientRect();
    return { x: (r.left - f.left) / f.k, y: (r.top - f.top) / f.k, w: r.width / f.k, h: r.height / f.k };
  }
  function lerpBox(a, b, q) {
    return { x: lerp(a.x, b.x, q), y: lerp(a.y, b.y, q), w: lerp(a.w, b.w, q), h: lerp(a.h, b.h, q), r: lerp(a.r, b.r, q), s: lerp(a.s, b.s, q) };
  }
  var TEXT_PROPS = ['color', 'fontFamily', 'fontSize', 'fontWeight', 'fontStyle', 'letterSpacing', 'lineHeight', 'fontVariantNumeric', 'textTransform'];
  function flyClone(el) {
    var c = el.cloneNode(true);
    var cs = window.getComputedStyle(el);
    var box = el.getBoundingClientRect();
    var w = el.offsetWidth || box.width || 1, hh = el.offsetHeight || box.height || 1;
    c.removeAttribute('data-zoom');
    c.removeAttribute('id');
    for (var i = 0; i < TEXT_PROPS.length; i++) c.style[TEXT_PROPS[i]] = cs[TEXT_PROPS[i]];
    var css = c.style;
    css.position = 'absolute'; css.left = '0'; css.top = '0'; css.margin = '0';
    css.width = w + 'px'; css.height = hh + 'px'; css.boxSizing = 'border-box';
    css.transformOrigin = '0 0'; css.pointerEvents = 'none'; css.visibility = 'visible';
    css.whiteSpace = 'nowrap'; css.transition = 'none'; css.translate = 'none'; css.scale = 'none';
    css.opacity = '0'; css.willChange = 'transform, opacity';
    return { el: c, w: w, h: hh };
  }
  function radiusOf(el, w) {
    var rr = window.getComputedStyle(el).borderTopLeftRadius || '';
    var v = parseFloat(rr) || 0;
    if (rr.indexOf('%') > -1) v = v / 100 * w;
    return v || 20;
  }
  function sharedIn(el) {
    var list = Array.prototype.slice.call(el.querySelectorAll('[data-zoom]'));
    if (el.hasAttribute('data-zoom')) list.unshift(el);
    return list;
  }
  function ZoomTransition(p) {
    var ph = useState('closed'); var phase = ph[0];
    var phaseRef = useRef('closed');
    var scs = useState(false), scrolled = scs[0], scrolledRef = useRef(false);
    function onBodyScroll(e) {
      var y = (e.target && e.target.scrollTop) || 0, on = y > 46;
      if (on !== scrolledRef.current) { scrolledRef.current = on; scs[1](on); }
    }
    var latest = useRef(p); latest.current = p;
    var winRef = useRef(null), bgRef = useRef(null), clipRef = useRef(null), pageRef = useRef(null);
    var ghostRef = useRef(null), layerRef = useRef(null), backRef = useRef(null);
    var S = useRef(null);
    if (!S.current) S.current = { g: null, k: 0, b: 0, raf: 0, src: null, ghost: null, pairs: [], rest: [], drag: null, focus: null, f: null };

    function go(x) { phaseRef.current = x; ph[1](x); }
    function source() { var s = latest.current.sourceRef; return typeof s === 'function' ? s() : ((s && s.current) || null); }
    function behind() { var b = latest.current.behindRef; return (b && b.current) || null; }
    function setBehind(v) {
      var el = behind();
      S.current.b = v;
      if (!el) return;
      el.style.transition = 'none';
      el.style.transform = v > 0.001 ? 'scale(' + (1 - 0.05 * v).toFixed(4) + ')' : '';
      el.style.borderRadius = v > 0.001 ? (v * 44).toFixed(1) + 'px' : '';
    }
    function releaseBehind() {
      var el = behind();
      S.current.b = 0;
      if (el) { el.style.transform = ''; el.style.borderRadius = ''; el.style.transition = ''; }
    }
    function full() { var f = S.current.f; return { x: 0, y: 0, w: f.W, h: f.H, r: 0, s: 1 }; }
    function apply(g) {
      var f = S.current.f;
      S.current.g = g;
      var clip = 'inset(' + g.y.toFixed(2) + 'px ' + (f.W - g.x - g.w).toFixed(2) + 'px ' + (f.H - g.y - g.h).toFixed(2) + 'px ' + g.x.toFixed(2) + 'px round ' + Math.max(0, g.r).toFixed(2) + 'px)';
      clipRef.current.style.clipPath = clip; clipRef.current.style.webkitClipPath = clip;
      bgRef.current.style.clipPath = clip; bgRef.current.style.webkitClipPath = clip;
      pageRef.current.style.transform = 'translate3d(' + g.x.toFixed(2) + 'px,' + g.y.toFixed(2) + 'px,0) scale(' + g.s.toFixed(5) + ')';
    }
    function unclip() {
      clipRef.current.style.clipPath = ''; clipRef.current.style.webkitClipPath = '';
      bgRef.current.style.clipPath = ''; bgRef.current.style.webkitClipPath = '';
      pageRef.current.style.transform = '';
    }
    function setK(k) { S.current.k = k; bgRef.current.style.setProperty('--zk', clamp01(k).toFixed(4)); }
    function dropPairs() {
      var st = S.current;
      st.pairs.forEach(function (pr) { pr.a.el.remove(); pr.b.el.remove(); if (pr.hide) pr.hide.style.visibility = ''; });
      st.pairs = [];
    }
    function clearFlight() {
      var st = S.current;
      dropPairs();
      if (st.ghost) { st.ghost.remove(); st.ghost = null; }
    }
    function tween(total, step, done) {
      var st = S.current;
      cancelAnimationFrame(st.raf);
      var t0 = 0;
      function fr(now) {
        if (!t0) t0 = now;
        var ms = Math.min(total, now - t0);
        step(ms);
        if (ms < total) st.raf = requestAnimationFrame(fr);
        else { st.raf = 0; done(); }
      }
      st.raf = requestAnimationFrame(fr);
    }
    function placePair(pr, q, oa, ob) {
      var x = lerp(pr.A.x, pr.B.x, q), y = lerp(pr.A.y, pr.B.y, q), w = lerp(pr.A.w, pr.B.w, q), hh = lerp(pr.A.h, pr.B.h, q);
      var list = [[pr.a, oa], [pr.b, ob]];
      for (var i = 0; i < 2; i++) {
        var c = list[i][0], sy = hh / c.h, sx = pr.text ? sy : w / c.w;
        c.el.style.transform = 'translate3d(' + x.toFixed(2) + 'px,' + y.toFixed(2) + 'px,0) scale(' + sx.toFixed(4) + ',' + sy.toFixed(4) + ')';
        c.el.style.opacity = clamp01(list[i][1]).toFixed(3);
      }
    }
    function makeGhost(s, scale) {
      var gh = s.cloneNode(true);
      gh.removeAttribute('data-vital'); gh.removeAttribute('id');
      var nodes = gh.querySelectorAll('[data-zoom]');
      for (var i = 0; i < nodes.length; i++) nodes[i].style.visibility = 'hidden';
      var css = gh.style;
      css.position = 'absolute'; css.left = '0'; css.top = '0'; css.margin = '0';
      css.width = s.offsetWidth + 'px'; css.height = s.offsetHeight + 'px';
      css.transformOrigin = '0 0'; css.transform = 'scale(' + (1 / scale).toFixed(5) + ')';
      css.visibility = 'visible'; css.pointerEvents = 'none'; css.transition = 'none'; css.scale = 'none'; css.translate = 'none';
      ghostRef.current.appendChild(gh);
      return gh;
    }
    function zoomOf(el) { return el.getAttribute('data-zoom'); }
    function each(list, fn) { Array.prototype.forEach.call(list, fn); }

    function startOpen() {
      var st = S.current;
      cancelAnimationFrame(st.raf);
      clearFlight();
      var win = winRef.current, page = pageRef.current;
      if (!win || !page) return;
      var f = st.f = zoomFrame(win);
      var s = source();
      unclip();
      page.style.opacity = '';
      st.focus = document.activeElement;
      st.rest = Array.prototype.slice.call(page.querySelectorAll('.ng-zoom-in'));
      win.style.visibility = 'visible';
      win.style.pointerEvents = 'none';
      if (!s || prefersReduced()) {
        var fade = prefersReduced() ? 220 : 380;
        apply(full()); setK(0); setBehind(0); page.style.opacity = '0';
        tween(fade, function (ms) { var v = easeOut3(ms / fade); setK(v); setBehind(v); page.style.opacity = v.toFixed(3); }, function () { page.style.opacity = ''; finishOpen(); });
        return;
      }
      var sr = rectIn(s, f);
      var r0 = radiusOf(s, sr.w);
      var start = { x: sr.x, y: sr.y, w: sr.w, h: sr.h, r: r0, s: sr.w / f.W };
      var dests = {};
      each(page.querySelectorAll('[data-zoom]'), function (el) { dests[zoomOf(el)] = el; });
      each(sharedIn(s), function (a) {
        var b = dests[zoomOf(a)];
        if (!b) return;
        var pr = { A: rectIn(a, f), B: rectIn(b, f), a: flyClone(a), b: flyClone(b), hide: b, text: a.getAttribute('data-zoom-mode') === 'text' };
        layerRef.current.appendChild(pr.a.el); layerRef.current.appendChild(pr.b.el);
        b.style.visibility = 'hidden';
        st.pairs.push(pr);
      });
      st.ghost = s.hasAttribute('data-zoom') ? null : makeGhost(s, start.s);
      s.style.visibility = 'hidden';
      st.src = s;
      st.rest.forEach(function (el) { el.style.opacity = '0'; el.style.translate = '0 14px'; });
      var GEO = 620, total = Math.max(GEO, 170 + st.rest.length * 45 + 500);
      function step(ms) {
        var q = EASE_ZOOM(Math.min(1, ms / GEO));
        apply(lerpBox(start, full(), q));
        setK(easeOut3(ms / 420));
        setBehind(q);
        if (st.ghost) st.ghost.style.opacity = (1 - smooth(ms / 150)).toFixed(3);
        if (ms >= GEO) dropPairs();
        else st.pairs.forEach(function (pr) { placePair(pr, q, 1 - smooth((ms - 40) / 110), smooth(ms / 100)); });
        st.rest.forEach(function (el, i) {
          var v = easeOut3((ms - 170 - i * 45) / 500);
          el.style.opacity = v.toFixed(3);
          el.style.translate = '0 ' + ((1 - v) * 14).toFixed(2) + 'px';
        });
      }
      step(0);
      tween(total, step, finishOpen);
    }
    function finishOpen() {
      var st = S.current;
      clearFlight();
      st.rest.forEach(function (el) { el.style.opacity = ''; el.style.translate = ''; });
      apply(full()); unclip(); setK(1); setBehind(1);
      winRef.current.style.pointerEvents = 'auto';
      go('open');
      if (backRef.current) { try { backRef.current.focus({ preventScroll: true }); } catch (e) { } }
    }
    function startClose() {
      var st = S.current;
      if (phaseRef.current === 'closing' || phaseRef.current === 'closed') return;
      cancelAnimationFrame(st.raf);
      st.drag = null;
      if (!st.g || !winRef.current) { clearFlight(); if (st.src) st.src.style.visibility = ''; st.src = null; releaseBehind(); go('closed'); return; }
      clearFlight();
      go('closing');
      var win = winRef.current, page = pageRef.current;
      var f = st.f = zoomFrame(win);
      var s = st.src || source();
      win.style.pointerEvents = 'none';
      win.classList.remove('is-dragging');
      var g0 = st.g, k0 = st.k, b0 = st.b;
      apply(g0);
      var restNow = Array.prototype.slice.call(page.querySelectorAll('.ng-zoom-in'));
      if (!s || !s.isConnected || prefersReduced()) {
        var fade = prefersReduced() ? 200 : 300;
        tween(fade, function (ms) { var u = ms / fade; setK(k0 * (1 - u)); setBehind(b0 * (1 - u)); page.style.opacity = (1 - easeOut3(u)).toFixed(3); }, finishClose);
        return;
      }
      var dests = {};
      each(page.querySelectorAll('[data-zoom]'), function (el) { dests[zoomOf(el)] = { el: el, R: rectIn(el, f) }; });
      var bEl = behind(), keepT = '', keepR = '';
      if (bEl) { keepT = bEl.style.transform; keepR = bEl.style.borderRadius; bEl.style.transform = ''; bEl.style.borderRadius = ''; }
      var sr = rectIn(s, f);
      var srcEls = sharedIn(s);
      var srcRects = srcEls.map(function (a) { return rectIn(a, f); });
      if (bEl) { bEl.style.transform = keepT; bEl.style.borderRadius = keepR; }
      var r0 = radiusOf(s, sr.w);
      var end = { x: sr.x, y: sr.y, w: sr.w, h: sr.h, r: r0, s: sr.w / f.W };
      srcEls.forEach(function (a, i) {
        var d = dests[zoomOf(a)];
        if (!d) return;
        var pr = { A: d.R, B: srcRects[i], a: flyClone(d.el), b: flyClone(a), hide: d.el, text: a.getAttribute('data-zoom-mode') === 'text' };
        layerRef.current.appendChild(pr.a.el); layerRef.current.appendChild(pr.b.el);
        d.el.style.visibility = 'hidden';
        st.pairs.push(pr);
      });
      st.ghost = s.hasAttribute('data-zoom') ? null : makeGhost(s, end.s);
      if (st.ghost) st.ghost.style.opacity = '0';
      var GEO = 540;
      function step(ms) {
        var q = EASE_ZOOM(ms / GEO);
        apply(lerpBox(g0, end, q));
        setK(k0 * (1 - smooth((ms - 150) / 330)));
        setBehind(b0 * (1 - q));
        if (st.ghost) st.ghost.style.opacity = smooth((ms - 200) / 230).toFixed(3);
        restNow.forEach(function (el) { el.style.opacity = (1 - easeOut3(ms / 140)).toFixed(3); });
        st.pairs.forEach(function (pr) { placePair(pr, q, 1 - smooth((ms - 120) / 120), smooth((ms - 40) / 110)); });
      }
      step(0);
      tween(GEO, step, finishClose);
    }
    function finishClose() {
      var st = S.current;
      clearFlight();
      if (st.src) st.src.style.visibility = '';
      st.src = null; st.g = null;
      releaseBehind();
      if (bgRef.current) setK(0);
      if (pageRef.current) pageRef.current.style.opacity = '';
      if (winRef.current) winRef.current.style.visibility = 'hidden';
      var fo = st.focus; st.focus = null;
      scrolledRef.current = false; scs[1](false);
      go(latest.current.open ? 'opening' : 'closed');
      if (fo && fo.isConnected && fo.focus) { try { fo.focus({ preventScroll: true }); } catch (e) { } }
      if (latest.current.onClosed) latest.current.onClosed();
    }
    function requestClose() {
      if (phaseRef.current !== 'open' && phaseRef.current !== 'opening') return;
      startClose();
      if (latest.current.onClose) latest.current.onClose();
    }
    function springBack() {
      var st = S.current, g0 = st.g, k0 = st.k, b0 = st.b;
      tween(440, function (ms) {
        var q = EASE_LUXE(ms / 440);
        apply(lerpBox(g0, full(), q)); setK(lerp(k0, 1, q)); setBehind(lerp(b0, 1, q));
      }, function () { apply(full()); unclip(); setK(1); setBehind(1); });
    }
    function local(e, f) { return { x: (e.clientX - f.left) / f.k, y: (e.clientY - f.top) / f.k }; }
    function dragProgress(d) { var f = S.current.f; return d.edge ? clamp01(d.dx / (f.W * 0.85)) : clamp01(d.dy / (f.H * 0.55)); }
    function dragBox(d, pr) {
      var f = S.current.f, s = 1 - 0.3 * pr;
      var x = (f.W - f.W * s) / 2 + d.dx * (d.edge ? 0.86 : 0.5);
      var y = (f.H - f.H * s) * 0.3 + (d.edge ? d.dy * 0.35 : (d.dy > 0 ? d.dy * 0.88 : d.dy * 0.12));
      return { x: x, y: y, w: f.W * s, h: f.H * s, r: Math.min(42, pr * 260), s: s };
    }
    function onDown(e) {
      if (phaseRef.current !== 'open' || (e.button != null && e.button !== 0)) return;
      var tg = e.target;
      if (tg && tg.closest && tg.closest('button, a, input, textarea, select, .ng-chart, [data-zoom-nodrag]')) return;
      var st = S.current, f = st.f = zoomFrame(winRef.current), pt = local(e, f);
      var scroller = tg && tg.closest ? tg.closest('[data-zoom-scroll]') : null;
      st.drag = { id: e.pointerId, x0: pt.x, y0: pt.y, edge: pt.x < 28, top: scroller ? scroller.scrollTop : 0, on: false, dx: 0, dy: 0, samples: [[performance.now(), pt.x, pt.y]], el: e.currentTarget };
    }
    function onMove(e) {
      var st = S.current, d = st.drag;
      if (!d || e.pointerId !== d.id) return;
      var pt = local(e, st.f), dx = pt.x - d.x0, dy = pt.y - d.y0;
      if (!d.on) {
        if (Math.abs(dx) < 7 && Math.abs(dy) < 7) return;
        var ok = d.edge ? dx > Math.abs(dy) : (dy > Math.abs(dx) * 1.1 && d.top <= 0);
        if (!ok) { st.drag = null; return; }
        d.on = true; d.x0 = pt.x; d.y0 = pt.y; dx = 0; dy = 0;
        cancelAnimationFrame(st.raf);
        try { d.el.setPointerCapture(d.id); } catch (err) { }
        winRef.current.classList.add('is-dragging');
        try { var sel = window.getSelection(); if (sel) sel.removeAllRanges(); } catch (err) { }
      }
      d.dx = dx; d.dy = dy;
      var now = performance.now();
      d.samples.push([now, pt.x, pt.y]);
      while (d.samples.length > 2 && now - d.samples[0][0] > 90) d.samples.shift();
      var pr = dragProgress(d);
      apply(dragBox(d, pr)); setBehind(1 - 0.65 * pr);
      if (e.cancelable) e.preventDefault();
    }
    function onUp(e) {
      var st = S.current, d = st.drag;
      if (!d || e.pointerId !== d.id) return;
      st.drag = null;
      if (winRef.current) winRef.current.classList.remove('is-dragging');
      if (!d.on) return;
      var a = d.samples[0], b = d.samples[d.samples.length - 1], dt = Math.max(1, b[0] - a[0]);
      var v = d.edge ? (b[1] - a[1]) / dt : (b[2] - a[2]) / dt;
      if (dragProgress(d) > 0.2 || v > 0.45) requestClose();
      else springBack();
    }

    useEffect(function () {
      if (p.open && phaseRef.current === 'closed') go('opening');
      else if (!p.open && (phaseRef.current === 'opening' || phaseRef.current === 'open')) startClose();
    }, [p.open]);
    useLayoutEffect(function () {
      if (phase !== 'opening') return undefined;
      var st = S.current;
      if (winRef.current) winRef.current.style.visibility = 'hidden';
      cancelAnimationFrame(st.raf);
      st.raf = requestAnimationFrame(function () { st.raf = 0; startOpen(); });
      return undefined;
    }, [phase]);
    useEffect(function () { if (latest.current.onPhase) latest.current.onPhase(phase); }, [phase]);
    useEffect(function () {
      if (phase !== 'open') return undefined;
      function onKey(e) { if (e.key === 'Escape') requestClose(); }
      document.addEventListener('keydown', onKey);
      return function () { document.removeEventListener('keydown', onKey); };
    }, [phase]);
    useEffect(function () {
      return function () {
        var st = S.current;
        cancelAnimationFrame(st.raf);
        clearFlight();
        if (st.src) st.src.style.visibility = '';
        releaseBehind();
      };
    }, []);

    if (phase === 'closed') return null;
    return h('div', { ref: winRef, className: cx('ng-zoom', p.className), role: 'dialog', 'aria-modal': 'true', 'aria-label': p.label, style: { visibility: 'hidden' } },
      h('div', { ref: bgRef, className: 'ng-zoom-bg' }),
      h('div', { ref: clipRef, className: 'ng-zoom-clip', onPointerDown: onDown, onPointerMove: onMove, onPointerUp: onUp, onPointerCancel: onUp },
        h('div', { ref: pageRef, className: 'ng-zoom-page' },
          h('div', { ref: ghostRef, className: 'ng-zoom-ghost', 'aria-hidden': 'true' }),
          p.title ? h('div', { className: 'ng-zoom-edge', 'aria-hidden': 'true', style: { opacity: scrolled ? 1 : 0 } }) : null,
          p.title ? h('span', { className: 'headline ng-zoom-title', 'aria-hidden': 'true', style: { opacity: scrolled ? 1 : 0, transform: scrolled ? 'translateY(0)' : 'translateY(6px)' } }, p.title) : null,
          h('button', { ref: backRef, type: 'button', className: 'ng-glass ng-spring ng-glass-btn ng-zoom-back ng-zoom-in', 'aria-label': p.backLabel || 'Zurück', onClick: requestClose },
            h(Icon, { name: 'back', size: 22, strokeWidth: 2.1 })),
          h('div', { className: cx('ng-zoom-body', p.scroll && 'ng-zoom-body-scroll'), style: p.bodyStyle, onScrollCapture: onBodyScroll }, p.children))),
      h('div', { ref: layerRef, className: 'ng-zoom-layer', 'aria-hidden': 'true' }));
  }

  /* ---------- Score-Bausteine (Erholung und künftige Bereichsseiten) ---------- */
  var RECOVERY_ZONES = [
    { from: 0, to: 34, label: 'Niedrig', range: '0–33', tone: 'low' },
    { from: 34, to: 67, label: 'Mittel', range: '34–66', tone: 'mid' },
    { from: 67, to: 100, label: 'Hoch', range: 'ab 67', tone: 'high' }
  ];
  var ZONE_COLORS = { low: 'var(--zone-low)', mid: 'var(--zone-mid)', high: 'var(--zone-high)' };
  function zoneOf(v, zones) {
    zones = zones || RECOVERY_ZONES;
    for (var i = zones.length - 1; i >= 0; i--) if (v >= zones[i].from) return zones[i];
    return zones[0];
  }
  function fmt1(v) { return formatNumber(v, 1); }
  function signed1(v) { return (v > 0 ? '+' : (v < 0 ? '−' : '±')) + formatNumber(Math.abs(v), 1); }

  /* ---------- ZoneScale ---------- */
  function ZoneScale(p) {
    var zones = p.zones || RECOVERY_ZONES;
    var max = p.max || 100, value = p.value == null ? 0 : p.value;
    var normal = p.normal == null ? 70 : p.normal;
    var r = useReady(p.delay == null ? 300 : p.delay);
    var ready = !!p.instant || r;
    var active = zoneOf(value, zones);
    function pc(v) { return (clamp01(v / max) * 100).toFixed(2) + '%'; }
    return h('div', {
      className: cx('ng-zones', p.instant && 'ng-zones-static', p.className), style: p.style, role: 'img',
      'aria-label': (p.label || 'Einordnung') + ': ' + value + ', ' + active.label + '. Normal ist ' + normal + '.'
    },
      h('div', { className: 'ng-zones-track' },
        zones.map(function (z, i) {
          return h('span', {
            key: i, className: 'ng-zone',
            style: {
              left: 'calc(' + pc(z.from) + ' + ' + (i ? 2 : 0) + 'px)', width: 'calc(' + pc(z.to - z.from) + ' - ' + (i ? 2 : 0) + 'px)',
              background: ZONE_COLORS[z.tone] || z.color, opacity: z === active ? 1 : 0.32,
              transform: 'scaleX(' + (ready ? 1 : 0) + ')', transitionDelay: (i * 90) + 'ms'
            }
          });
        }),
        h('span', { className: 'ng-zones-normal', style: { left: pc(normal), opacity: ready ? 1 : 0 } },
          h('span', { className: 'ng-zones-normal-lbl' }, (p.normalLabel || 'Normal') + ' ' + normal)),
        h('span', { className: 'ng-zones-run', style: { transform: 'translateX(' + (ready ? clamp01(value / max) * 100 : 0).toFixed(2) + '%)' } },
          h('span', { className: 'ng-zones-dot', style: { scale: ready ? '1' : '0' } }))),
      h('div', { className: 'ng-zones-labels', 'aria-hidden': 'true' },
        zones.map(function (z, i) {
          return h('span', { key: i, className: cx('ng-zones-lbl', z === active && 'is-on'), style: { left: pc(z.from) } },
            h('span', { className: 'meta' }, z.label), h('span', { className: 'ng-zones-range' }, z.range));
        })));
  }

  /* ---------- DeviationGauge ---------- */
  function DeviationGauge(p) {
    var mode = p.mode || 'z';
    var t = tone(p.tone || 'gold');
    var r = useReady(p.delay == null ? 240 : p.delay);
    var ready = !!p.instant || r;
    var pos, from, notch = 50;
    if (mode === 'score') { pos = clamp01((p.value || 0) / 100) * 100; from = 0; notch = p.normal == null ? 70 : p.normal; }
    else if (mode === 'threshold') { var mx = p.max || 3; pos = clamp01((p.value || 0) / mx) * 100; from = 0; notch = clamp01(p.threshold / mx) * 100; }
    else { var span = p.span || 2.5; pos = clamp01(((p.value || 0) + span) / (2 * span)) * 100; from = 50; }
    var lo = Math.min(from, pos), hi = Math.max(from, pos);
    var fills = [];
    if (mode === 'threshold') {
      var cut = Math.min(pos, notch);
      fills.push(h('span', { key: 'a', className: 'ng-gauge-fill', style: { left: '0%', width: cut + '%', background: 'var(--fill-strong)', transform: 'scaleX(' + (ready ? 1 : 0) + ')' } }));
      if (pos > notch) fills.push(h('span', { key: 'b', className: 'ng-gauge-fill ng-gauge-hatch', style: { left: notch + '%', width: (pos - notch) + '%', transform: 'scaleX(' + (ready ? 1 : 0) + ')', transitionDelay: '260ms' } }));
    } else {
      fills.push(h('span', { key: 'a', className: 'ng-gauge-fill', style: { left: lo + '%', width: (hi - lo) + '%', background: p.color || t.solid, transformOrigin: (pos >= from ? '0%' : '100%') + ' 50%', transform: 'scaleX(' + (ready ? 1 : 0) + ')' } }));
    }
    return h('span', { className: cx('ng-gauge', p.instant && 'ng-gauge-static', p.className), style: p.style, role: 'img', 'aria-label': p.label, 'data-zoom': p.zoom },
      h('span', { className: 'ng-gauge-groove' }, fills),
      h('span', { className: cx('ng-gauge-notch', mode === 'threshold' && 'ng-gauge-notch-alert'), style: { left: notch + '%' } }),
      h('span', { className: 'ng-gauge-run', style: { transform: 'translateX(' + (ready ? pos : from).toFixed(2) + '%)' } },
        h('span', { className: 'ng-gauge-dot', style: { background: mode === 'threshold' && pos > notch ? 'var(--alert)' : 'var(--ink)' } })));
  }

  /* ---------- ScoreComposition ---------- */
  function ScoreComposition(p) {
    var parts = (p.parts || []).filter(function (x) { return !x.missing; });
    var deds = p.deductions || [];
    var max = p.max || 100, normal = p.normal == null ? 70 : p.normal;
    var base = parts.reduce(function (a, x) { return a + x.points; }, 0);
    var dedSum = deds.reduce(function (a, x) { return a + x.points; }, 0);
    var total = p.total != null ? p.total : Math.round(base + dedSum);
    var d0 = p.delay == null ? 300 : p.delay;
    var grow = useReady(d0), mark = useReady(d0 + parts.length * 170 + 260), bite = useReady(d0 + parts.length * 170 + 760);
    if (p.instant) { grow = mark = bite = true; }
    var biting = bite && deds.length > 0;
    var dedFocus = deds.some(function (x) { return x.key === p.focus; });
    function pc(v) { return (clamp01(v / max) * 100).toFixed(3) + '%'; }
    var acc = 0;
    var segs = parts.map(function (x, i) {
      var left = acc; acc += x.points;
      var dim = p.focus && p.focus !== x.key;
      return h('span', {
        key: x.key || i, className: 'ng-comp-seg',
        style: {
          left: 'calc(' + pc(left) + ' + ' + (i ? 1.5 : 0) + 'px)', width: 'calc(' + pc(x.points) + ' - ' + (i ? 1.5 : 0) + 'px)',
          background: x.color || tone(x.tone).solid, opacity: dim ? 0.28 : 1,
          transform: 'scaleX(' + (grow ? 1 : 0) + ')', transitionDelay: (grow && !mark ? i * 170 : 0) + 'ms, 0ms'
        }
      });
    });
    var markAt = biting ? base + dedSum : base;
    return h('div', { className: cx('ng-comp', p.className), style: p.style, role: 'img',
      'aria-label': parts.map(function (x) { return x.label + ' ' + fmt1(x.points); }).join(', ') + (deds.length ? ', Abzüge ' + fmt1(dedSum) : '') + ', ergibt ' + total },
      h('div', { className: 'ng-comp-track' },
        segs,
        deds.length ? h('span', { className: 'ng-comp-bite', style: { left: pc(base + dedSum), width: pc(-dedSum), opacity: biting ? (p.focus && !dedFocus ? 0.35 : 1) : 0, transform: 'scaleX(' + (biting ? 1 : 0) + ')' } }) : null,
        h('span', { className: 'ng-comp-normal', style: { left: pc(normal) } })),
      h('span', { className: 'ng-comp-run', style: { transform: 'translateX(' + (clamp01(markAt / max) * 100).toFixed(3) + '%)', opacity: mark ? 1 : 0 } },
        h('span', { className: 'ng-comp-mark' }),
        h('span', { className: 'ng-comp-marklbl ng-num' }, biting || !deds.length ? total : Math.round(base))),
      h('div', { className: 'ng-comp-scale', 'aria-hidden': 'true' },
        p.quiet ? null : h('span', { style: { left: '0%' } }, '0'),
        h('span', { style: { left: pc(normal), translate: '-50% 0' } }, (p.normalLabel || 'Normal') + ' ' + normal),
        p.quiet ? null : h('span', { style: { left: '100%', translate: '-100% 0' } }, String(max))));
  }

  /* ---------- ScoreBreakdown ---------- */
  function BreakdownRow(p) {
    var x = p.part, open = !!p.open, ded = !!p.deduction, quiet = !!p.quiet;
    var rowRef = useRef(null);
    var w = Math.max(160, useWidth(rowRef, 346) - 28);
    var mounted = useState(open);
    useEffect(function () {
      if (open) { mounted[1](true); return undefined; }
      var id = setTimeout(function () { mounted[1](false); }, 600);
      return function () { clearTimeout(id); };
    }, [open]);
    var pid = useId('ngbr');
    var t = tone(ded ? 'alert' : x.tone);
    var missing = !!x.missing;
    var right, rightColor;
    if (ded) { right = quiet ? '−' + formatNumber(Math.abs(x.points), x.points % 1 ? 1 : 0) : signed1(x.points); rightColor = 'var(--alert-light)'; }
    else if (missing) { right = quiet ? 'keine Daten' : '–'; rightColor = 'var(--ink-muted)'; }
    else if (quiet) { right = x.verdict || ''; rightColor = x.verdictTone ? tone(x.verdictTone).text : 'var(--ink-soft)'; }
    else { right = signed1(x.points); rightColor = 'var(--ink)'; }
    var gauge = null;
    if (!missing) {
      if (ded) gauge = h(DeviationGauge, { mode: 'threshold', value: x.over, threshold: x.threshold, max: x.scaleMax || x.threshold * 2, delay: p.delay, label: x.label + ': ' + x.sub });
      else if (x.z != null) gauge = h(DeviationGauge, { mode: 'z', value: x.z, tone: x.tone, color: x.color, delay: p.delay, label: x.label + ', ' + (x.verdict || '') });
      else gauge = h(DeviationGauge, { mode: 'score', value: x.value != null ? x.value : x.score, normal: x.normal, tone: x.tone, color: x.color, delay: p.delay, label: x.label + ', ' + (x.verdict || '') });
    }
    var facts = ded ? x.sub : (missing ? null : ('Teilwert ' + Math.round(x.score) + ' · zählt ' + Math.round(x.weight * 100) + ' % · ' + fmt1(x.points) + ' Punkte'));
    var showPanel = (open || mounted[0]) && (x.detail || facts || (x.series && x.series.length > 1));
    return h('div', { ref: rowRef, className: cx('ng-vital-row ng-brow', open && 'is-open', ded && 'is-deduction', missing && 'is-missing', quiet && 'is-quiet'), role: 'listitem' },
      h('button', { type: 'button', className: 'ng-vital-head', onClick: p.onToggle, 'aria-expanded': open ? 'true' : 'false', 'aria-controls': pid, disabled: missing },
        h('span', { className: 'ng-vital-line' },
          h('span', { className: 'ng-vital-name' },
            h('span', { className: 'ng-brow-dot', style: { background: ded ? t.solid : (x.color || t.solid) } }, ded ? h('span', { className: 'ng-halo', style: { background: 'var(--alert)' } }) : null),
            h('span', { className: 'ng-vital-label' }, x.label),
            !quiet && !ded && !missing && x.weight != null ? h('span', { className: 'ng-brow-weight' }, Math.round(x.weight * 100) + ' %') : null),
          h('span', { className: quiet && !ded ? 'ng-brow-verdict' : 'vital-value ng-num', style: { color: rightColor } }, right)),
        quiet ? null : h('span', { className: 'ng-row-between ng-brow-sub' },
          h('span', { className: 'meta ng-muted ng-ellipsis' }, x.sub),
          !ded && !missing && x.score != null ? h('span', { className: 'meta ng-muted ng-num' }, 'Teilwert ' + Math.round(x.score)) : null),
        gauge),
      h('div', { id: pid, className: 'ng-fold', style: { gridTemplateRows: open ? '1fr' : '0fr' } },
        h('div', { className: 'ng-fold-inner' },
          showPanel ? h('div', { className: 'ng-vital-panel', style: { opacity: open ? 1 : 0 } },
            x.detail ? h('p', { className: 'ng-brow-detail' }, x.detail) : null,
            quiet && facts ? h('span', { className: 'meta ng-muted ng-num' }, facts) : null,
            x.series && x.series.length > 1 ? h('div', { className: 'ng-col', style: { gap: 10 } },
              h('div', { className: 'ng-row-between' },
                h('span', { className: 'meta ng-soft' }, x.period || 'Letzte 30 Nächte'),
                x.bandLabel ? h('span', { className: 'meta ng-muted' }, x.bandLabel) : null),
              h(TrendChart, {
                values: x.series, labels: x.labels, unit: x.unit || '', decimals: x.decimals, format: x.format, tone: ded ? (x.tone || 'alert') : x.tone,
                band: x.band, average: x.average, width: w, height: Math.round(w * CHART_ASPECT), delay: 140, drawMs: 1150
              })) : null) : null)));
  }
  function ScoreBreakdown(p) {
    var parts = p.parts || [], deds = p.deductions || [];
    var quiet = p.quiet !== false;
    var st = useState(p.defaultOpen == null ? null : p.defaultOpen);
    var openKey = st[0];
    var present = parts.filter(function (x) { return !x.missing; });
    var wsum = present.reduce(function (a, x) { return a + (x.weight || 0); }, 0) || 1;
    var rows = parts.map(function (x) {
      if (x.missing) return assign({}, x, { points: 0, sub: x.sub || 'Keine Daten heute · Gewicht verteilt' });
      var ew = (x.weight || 0) / wsum;
      return assign({}, x, { weight: ew, points: Math.round(x.score * ew * 10) / 10 });
    });
    var base = rows.reduce(function (a, x) { return a + (x.missing ? 0 : x.points); }, 0);
    var dedSum = deds.reduce(function (a, x) { return a + x.points; }, 0);
    var total = p.total != null ? p.total : (present.length ? Math.round(base + dedSum) : 50);
    function toggle(k) { st[1](openKey === k ? null : k); }
    var base0 = p.delay == null ? 300 : p.delay;
    var eq = rows.filter(function (x) { return !x.missing; }).map(function (x, i) { return (i ? '+ ' : '') + fmt1(x.points); }).join(' ')
      + deds.map(function (x) { return ' − ' + fmt1(-x.points); }).join('');
    return h('section', { className: cx('ng-material ng-vitals ng-breakdown', quiet && 'is-quiet', p.className), style: p.style, 'aria-label': p.title || 'Zusammensetzung' },
      h('div', { className: 'ng-vitals-head' },
        h('div', { className: 'ng-vitals-titles' },
          h('h2', { className: 'section-title ng-vitals-title' }, p.title || 'Was den Wert ausmacht'),
          p.caption ? h('span', { className: 'meta ng-muted' }, p.caption) : null)),
      p.summary ? h('div', { className: 'ng-breakdown-summary' }, h(AiOrb, { size: 20 }), h('span', { className: 'ng-body' }, p.summary)) : null,
      h('div', { className: 'ng-breakdown-bar' },
        h(ScoreComposition, { parts: rows, deductions: deds, total: total, normal: p.normal, normalLabel: p.normalLabel, quiet: quiet, delay: base0, focus: openKey })),
      h('div', { className: 'ng-vitals-list', role: 'list' },
        rows.map(function (x, i) {
          return h(BreakdownRow, { key: x.key || i, part: x, quiet: quiet, open: openKey === x.key, onToggle: function () { toggle(x.key); }, delay: base0 + 200 + i * 90 });
        }),
        deds.map(function (x, i) {
          return h(BreakdownRow, { key: 'd' + (x.key || i), part: x, quiet: quiet, deduction: true, open: openKey === x.key, onToggle: function () { toggle(x.key); }, delay: base0 + 500 });
        })),
      p.checks && p.checks.length ? h('div', { className: 'ng-breakdown-checks' },
        h(Icon, { name: 'check', size: 16, strokeWidth: 2.2, style: { color: 'var(--jade-light)', flex: 'none' } }),
        h('span', { className: 'meta ng-muted' }, (p.checksLabel || 'Ohne Abzug') + ': ' + p.checks.map(function (c) { return quiet ? c.label : c.label + ' ' + c.value; }).join(quiet ? ', ' : ' · '))) : null,
      quiet ? null : h('div', { className: 'ng-breakdown-sum' },
        h('div', { className: 'ng-col', style: { gap: 2 } },
          h('span', { className: 'callout' }, p.totalLabel || 'Ergebnis'),
          h('span', { className: 'meta ng-muted ng-num' }, present.length ? eq : 'Keine Daten · neutral')),
        h('span', { className: 'metric ng-num', style: { color: tone(p.tone || 'jade').text } }, total)));
  }

  /* ---------- ScoreHistory ---------- */
  function ScoreHistory(p) {
    var values = p.values || [], labels = p.labels || [];
    var zones = p.zones || RECOVERY_ZONES, normal = p.normal == null ? 70 : p.normal, H = p.height || 128;
    var ref = useRef(null);
    var W = useWidth(ref, 322);
    var r = useReady(p.delay == null ? 300 : p.delay);
    var ready = !!p.instant || r;
    var sc = useState(-1); var scrub = sc[0];
    var active = useRef(false), timer = useRef(0);
    useEffect(function () { return function () { clearTimeout(timer.current); }; }, []);
    var n = values.length;
    var avg = n ? Math.round(values.reduce(function (a, v) { return a + v; }, 0) / n) : 0;
    var counts = zones.map(function (z) { return values.filter(function (v) { return zoneOf(v, zones) === z; }).length; });
    function idxFrom(e) {
      var rr = e.currentTarget.getBoundingClientRect();
      return Math.max(0, Math.min(n - 1, Math.floor((e.clientX - rr.left) / rr.width * n)));
    }
    function y(v) { return H - clamp01(v / 100) * H; }
    var shown = scrub >= 0 ? scrub : n - 1;
    var topZone = zones[zones.length - 1];
    var caption = p.caption || (p.quiet
      ? counts[zones.length - 1] + ' von ' + n + ' ' + (p.unitLabel || 'Tagen') + ' ' + topZone.label.toLowerCase()
      : zones.slice().reverse().map(function (z, i) { var c = counts[zones.length - 1 - i]; return c ? c + ' ' + z.label.toLowerCase() : null; }).filter(Boolean).join(' · '));
    return h('section', { className: cx('ng-material ng-history', p.className), style: p.style, 'aria-label': p.title || 'Verlauf' },
      h('div', { className: 'ng-history-head' },
        h('div', { className: 'ng-vitals-titles' },
          h('h2', { className: 'section-title ng-vitals-title' }, p.title || 'Letzte 30 Tage'),
          h('span', { className: 'meta ng-muted' }, caption)),
        h('div', { className: 'ng-history-now', style: { opacity: p.quiet && scrub < 0 ? 0 : 1 } },
          h('span', { className: 'meta ng-soft' }, scrub >= 0 ? (labels[scrub] || '') : (p.avgLabel || 'Ø 30 Tage')),
          h('span', { className: 'vital-value ng-num' }, scrub >= 0 ? values[scrub] : avg))),
      h('div', {
        ref: ref, className: 'ng-hist', style: { height: H }, role: 'img',
        'aria-label': 'Verlauf: ' + values.map(function (v, i) { return (labels[i] || '') + ' ' + v; }).join(', '),
        onPointerDown: function (e) { try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { } active.current = true; clearTimeout(timer.current); sc[1](idxFrom(e)); },
        onPointerMove: function (e) { if (active.current) sc[1](idxFrom(e)); },
        onPointerUp: function () { active.current = false; timer.current = setTimeout(function () { sc[1](-1); }, 1100); },
        onPointerCancel: function () { active.current = false; sc[1](-1); }
      },
        h('span', { className: 'ng-hist-normal', style: { top: y(normal) + 'px' } }, h('span', { className: 'ng-hist-normal-lbl' }, (p.normalLabel || 'Normal') + ' ' + normal)),
        h('div', { className: 'ng-hist-bars' },
          values.map(function (v, i) {
            var z = zoneOf(v, zones);
            var on = i === shown;
            return h('span', {
              key: i, className: cx('ng-hist-bar', on && 'is-on'),
              style: {
                height: (clamp01(v / 100) * H).toFixed(1) + 'px', background: ZONE_COLORS[z.tone] || z.color,
                opacity: scrub >= 0 ? (on ? 1 : 0.32) : (i === n - 1 ? 1 : 0.62),
                transform: 'scaleY(' + (ready ? 1 : 0) + ')', transitionDelay: ready && !p.instant ? (i * 14) + 'ms, 0ms' : '0ms'
              }
            });
          }))),
      h('div', { className: 'ng-hist-x', 'aria-hidden': 'true' },
        h('span', null, labels[0] || ''), h('span', null, labels[Math.floor((n - 1) / 2)] || ''), h('span', null, labels[n - 1] || '')));
  }

  /* ---------- ScoreCurve ---------- */
  function monotone(pts) {
    var n = pts.length, d = [], m = [];
    for (var i = 0; i < n - 1; i++) d.push((pts[i + 1][1] - pts[i][1]) / (pts[i + 1][0] - pts[i][0]));
    m.push(d[0]);
    for (i = 1; i < n - 1; i++) m.push(d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2);
    m.push(d[n - 2]);
    return function (x) {
      var k = 0;
      while (k < n - 2 && x > pts[k + 1][0]) k++;
      var x0 = pts[k][0], x1 = pts[k + 1][0], hh = x1 - x0, t = clamp01((x - x0) / hh);
      var t2 = t * t, t3 = t2 * t;
      return (2 * t3 - 3 * t2 + 1) * pts[k][1] + (t3 - 2 * t2 + t) * hh * m[k] + (-2 * t3 + 3 * t2) * pts[k + 1][1] + (t3 - t2) * hh * m[k + 1];
    };
  }
  function ScoreCurve(p) {
    var anchors = p.anchors || [[-2.5, 16], [-2, 24], [-1, 46], [0, 70], [1, 86], [2, 94], [2.5, 96]];
    var span = p.span || 2.5, H = p.height || 172, normal = p.normal == null ? 70 : p.normal;
    var ref = useRef(null);
    var W = useWidth(ref, 322);
    var r = useReady(p.delay == null ? 300 : p.delay);
    var ready = !!p.instant || r;
    var gid = useId('ngcurve');
    var padT = 18, padB = 26;
    var f = useMemo(function () { return monotone(anchors); }, [anchors.join('|')]);
    function X(z) { return (z + span) / (2 * span) * W; }
    function Y(v) { return padT + (1 - v / 100) * (H - padT - padB); }
    var d = '', len = 0, prev = null;
    for (var i = 0; i <= 80; i++) {
      var z = -span + 2 * span * i / 80, pt = [X(z), Y(f(z))];
      d += (i ? ' L' : 'M') + pt[0].toFixed(1) + ' ' + pt[1].toFixed(1);
      if (prev) len += Math.hypot(pt[0] - prev[0], pt[1] - prev[1]);
      prev = pt;
    }
    len = Math.ceil(len) + 2;
    var marks = (p.markers || []);
    return h('div', { ref: ref, className: cx('ng-curve', p.className), style: assign({ height: H }, p.style), role: 'img',
      'aria-label': p.label || ('Kurve: üblich ergibt ' + normal + ', eine Streuung besser 86, eine schlechter 46, zwei schlechter 24.') },
      h('svg', { width: W, height: H, viewBox: '0 0 ' + W + ' ' + H, 'aria-hidden': 'true', className: 'ng-chart-svg' },
        h('defs', null, h('linearGradient', { id: gid, x1: 0, y1: 0, x2: 1, y2: 0 },
          h('stop', { offset: 0, style: { stopColor: 'var(--zone-low)', stopOpacity: 0.9 } }),
          h('stop', { offset: 0.5, style: { stopColor: 'var(--ink-soft)', stopOpacity: 1 } }),
          h('stop', { offset: 1, style: { stopColor: 'var(--zone-high)', stopOpacity: 1 } }))),
        h('line', { x1: 0, x2: W, y1: Y(normal), y2: Y(normal), className: 'ng-chart-avg' }),
        h('line', { x1: X(0), x2: X(0), y1: padT - 6, y2: H - padB, className: 'ng-curve-axis' }),
        h('path', { d: d, fill: 'none', stroke: 'url(#' + gid + ')', className: 'ng-chart-line', style: { strokeDasharray: len, strokeDashoffset: ready ? 0 : len } }),
        anchors.filter(function (a) { return Math.abs(a[0]) <= 2 && a[0] === Math.round(a[0]); }).map(function (a, i) {
          var taken = marks.some(function (m) { return Math.abs(m.z - a[0]) < 0.2; });
          var below = a[0] <= 0;
          return h('g', { key: i, style: { opacity: ready ? 1 : 0, transition: 'opacity 500ms ease ' + (900 + i * 90) + 'ms' } },
            h('circle', { cx: X(a[0]), cy: Y(a[1]), r: 2.6, className: 'ng-curve-anchor' }),
            taken ? null : h('text', { x: X(a[0]) + (below ? 7 : -7), y: Y(a[1]) + (below ? 14 : -8), textAnchor: below ? 'start' : 'end', className: 'ng-curve-num' }, a[1]));
        })),
      marks.map(function (m, i) {
        var t = tone(m.tone);
        var vy = m.score != null ? m.score : f(m.z);
        return h('span', { key: i, className: 'ng-curve-mark', style: { transform: 'translate(' + X(Math.max(-span, Math.min(span, m.z))).toFixed(1) + 'px,' + Y(vy).toFixed(1) + 'px)', opacity: ready ? 1 : 0, transitionDelay: (1300 + i * 140) + 'ms' } },
          h('span', { className: 'ng-halo', style: { background: t.text } }),
          h('span', { className: 'ng-curve-core', style: { background: t.solid } }),
          h('span', { className: cx('ng-curve-lbl meta', 'ng-curve-lbl-' + (m.place || (i % 2 ? 'se' : 'nw'))), style: { color: t.text } }, m.label));
      }),
      h('div', { className: 'ng-curve-x', 'aria-hidden': 'true' },
        h('span', null, p.worseLabel || 'schlechter'), h('span', null, p.usualLabel || 'wie üblich'), h('span', null, p.betterLabel || 'besser')));
  }

  /* ---------- InfoList ---------- */
  function InfoList(p) {
    var items = p.items || [];
    return h('section', { className: cx('ng-material ng-info', p.className), style: p.style, 'aria-label': p.title || 'Informationen' },
      p.title ? h('h2', { className: 'section-title ng-info-title' }, p.title) : null,
      h('dl', { className: 'ng-info-list' },
        items.map(function (it, i) {
          return h('div', { key: i, className: 'ng-info-row' },
            h('dt', { className: 'meta ng-muted' }, it.label),
            h('dd', { className: 'callout' }, it.value));
        })),
      p.note ? h('p', { className: 'meta ng-muted ng-info-note' }, p.note) : null);
  }

  /* ---------- Schlaf ---------- */
  var SLEEP_ZONES = [
    { from: 0, to: 60, label: 'Schwach', range: 'unter 60', tone: 'low' },
    { from: 60, to: 80, label: 'Okay', range: '60–79', tone: 'mid' },
    { from: 80, to: 100, label: 'Gut', range: 'ab 80', tone: 'high' }
  ];
  var STAGE_COLOR = { tief: 'var(--stage-deep)', kern: 'var(--stage-core)', rem: 'var(--stage-rem)', wach: 'var(--stage-awake)' };
  var STAGE_NAME = { tief: 'Tiefschlaf', kern: 'Kernschlaf', rem: 'REM-Schlaf', wach: 'Wach' };
  var LANES = ['wach', 'rem', 'kern', 'tief'];
  var LANE_LABEL = { wach: 'Wach', rem: 'REM', kern: 'Kern', tief: 'Tief' };
  function clockMin(s) { var a = String(s).split(':'); return (+a[0]) * 60 + (+a[1] || 0); }
  function fmtClock(m) { m = ((Math.round(m) % 1440) + 1440) % 1440; return Math.floor(m / 60) + ':' + ('0' + (m % 60)).slice(-2); }
  function fmtDur(m) { m = Math.round(m); return Math.floor(m / 60) + ':' + ('0' + (m % 60)).slice(-2); }
  function nightTotal(segs) { return segs.reduce(function (a, s) { return a + s[1]; }, 0); }
  function stageAt(segs, off) {
    var t = 0;
    for (var i = 0; i < segs.length; i++) { if (off < t + segs[i][1]) return segs[i][0]; t += segs[i][1]; }
    return segs.length ? segs[segs.length - 1][0] : null;
  }

  /* ---------- NightCurve ---------- */
  var DEPTH = { wach: 0, rem: 1, kern: 2, tief: 3 };
  function NightCurve(p) {
    var segs = p.segments || [];
    var bed = clockMin(p.bed || '23:00');
    var ref = useRef(null);
    var W = useWidth(ref, 358);
    var H = p.height || 250, LBL = 38, TOP = 14, BOT = 30;
    var plotW = Math.max(120, W - LBL), step = (H - TOP - BOT) / 3;
    var total = nightTotal(segs) || 1;
    var gid = useId('ngnight');
    var r = useReady(p.delay == null ? 300 : p.delay);
    var ready = !!p.instant || r;
    var sc = useState(-1); var scrub = sc[0];
    var active = useRef(false), timer = useRef(0);
    useEffect(function () { return function () { clearTimeout(timer.current); }; }, []);
    function X(m) { return LBL + m / total * plotW; }
    function Y(st) { return TOP + DEPTH[st] * step; }
    var geo = useMemo(function () {
      var d = '', t = 0, len = 0;
      segs.forEach(function (s, i) {
        var x1 = X(t + s[1]), y = Y(s[0]), next = segs[i + 1];
        if (i === 0) d = 'M' + X(0).toFixed(1) + ' ' + y.toFixed(1);
        if (!next || next[0] === s[0]) { d += ' L' + x1.toFixed(1) + ' ' + y.toFixed(1); }
        else {
          var y2 = Y(next[0]), dir = y2 > y ? 1 : -1;
          var rr = Math.min(8, s[1] / total * plotW / 2, next[1] / total * plotW / 2, Math.abs(y2 - y) / 2);
          d += ' L' + (x1 - rr).toFixed(1) + ' ' + y.toFixed(1) + ' Q' + x1.toFixed(1) + ' ' + y.toFixed(1) + ' ' + x1.toFixed(1) + ' ' + (y + dir * rr).toFixed(1)
            + ' L' + x1.toFixed(1) + ' ' + (y2 - dir * rr).toFixed(1) + ' Q' + x1.toFixed(1) + ' ' + y2.toFixed(1) + ' ' + (x1 + rr).toFixed(1) + ' ' + y2.toFixed(1);
          len += Math.abs(y2 - y);
        }
        t += s[1];
      });
      len += plotW;
      var area = d + ' L' + X(total).toFixed(1) + ' ' + (TOP - 14) + ' L' + X(0).toFixed(1) + ' ' + (TOP - 14) + ' Z';
      return { line: d, area: area, len: Math.ceil(len * 1.05) };
    }, [segs.map(function (s) { return s.join(':'); }).join(','), W, H]);
    function offFrom(e) {
      var rr = e.currentTarget.getBoundingClientRect(), k = rr.width / (e.currentTarget.offsetWidth || 1) || 1;
      return Math.max(0, Math.min(total - 1, ((e.clientX - rr.left) / k - LBL) / plotW * total));
    }
    var hot = scrub >= 0 ? stageAt(segs, scrub) : null;
    var lanes = ['wach', 'rem', 'kern', 'tief'];
    return h('div', {
      ref: ref, className: cx('ng-night-curve', p.className), style: assign({ height: H }, p.style), role: 'img', 'data-zoom': p.zoom,
      'aria-label': 'Schlafverlauf von ' + fmtClock(bed) + ' bis ' + fmtClock(bed + total) + ': ' + segs.map(function (s) { return LANE_LABEL[s[0]] + ' ' + s[1] + ' Minuten'; }).join(', '),
      onPointerDown: function (e) { try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { } active.current = true; clearTimeout(timer.current); sc[1](offFrom(e)); },
      onPointerMove: function (e) { if (active.current) sc[1](offFrom(e)); },
      onPointerUp: function () { active.current = false; timer.current = setTimeout(function () { sc[1](-1); }, 1200); },
      onPointerCancel: function () { active.current = false; sc[1](-1); }
    },
      lanes.map(function (ln) {
        return h('span', { key: ln, className: cx('ng-night-lane', hot === ln && 'is-on'), style: { top: Y(ln) + 'px' } }, LANE_LABEL[ln]);
      }),
      h('svg', { width: W, height: H, viewBox: '0 0 ' + W + ' ' + H, 'aria-hidden': 'true', className: 'ng-night-svg' },
        h('defs', null,
          h('linearGradient', { id: gid + 'f', x1: 0, y1: TOP, x2: 0, y2: H - BOT, gradientUnits: 'userSpaceOnUse' },
            h('stop', { offset: 0, style: { stopColor: 'var(--moon)', stopOpacity: 0 } }),
            h('stop', { offset: 0.34, style: { stopColor: 'var(--stage-rem)', stopOpacity: 0.05 } }),
            h('stop', { offset: 0.67, style: { stopColor: 'var(--stage-core)', stopOpacity: 0.16 } }),
            h('stop', { offset: 1, style: { stopColor: 'var(--stage-deep)', stopOpacity: 0.55 } })),
          h('linearGradient', { id: gid + 's', x1: 0, y1: TOP, x2: 0, y2: H - BOT, gradientUnits: 'userSpaceOnUse' },
            h('stop', { offset: 0, style: { stopColor: 'var(--stage-awake)' } }),
            h('stop', { offset: 0.3, style: { stopColor: 'var(--stage-rem)' } }),
            h('stop', { offset: 0.67, style: { stopColor: 'var(--stage-core)' } }),
            h('stop', { offset: 1, style: { stopColor: '#7d9bf0' } }))),
        lanes.map(function (ln) { return h('line', { key: ln, x1: LBL, x2: W, y1: Y(ln), y2: Y(ln), className: 'ng-night-guide' }); }),
        h('path', { d: geo.area, fill: 'url(#' + gid + 'f)', className: 'ng-night-area', style: { opacity: ready ? 1 : 0 } }),
        h('path', { d: geo.line, fill: 'none', stroke: 'url(#' + gid + 's)', className: 'ng-night-line', style: { strokeDasharray: geo.len, strokeDashoffset: ready ? 0 : geo.len } })),
      h('span', { className: 'ng-night-time', style: { left: LBL + 'px' } }, fmtClock(bed)),
      h('span', { className: 'ng-night-time', style: { right: '0px' } }, fmtClock(bed + total)),
      h('span', { className: 'ng-night-hair', style: { transform: 'translateX(' + (scrub >= 0 ? X(scrub) : LBL).toFixed(1) + 'px)', opacity: scrub >= 0 ? 1 : 0, height: (H - BOT + 6) + 'px' } }),
      h('span', {
        className: 'ng-chart-tip meta ng-night-tip',
        style: { transform: 'translateX(' + Math.max(0, Math.min(W - 150, (scrub >= 0 ? X(scrub) : LBL) - 75)).toFixed(1) + 'px)', opacity: scrub >= 0 ? 1 : 0 }
      }, scrub >= 0 ? fmtClock(bed + scrub) + ' · ' + STAGE_NAME[hot] : ''));
  }

  /* ---------- Disclosure ---------- */
  function Disclosure(p) {
    var st = useState(!!p.defaultOpen); var open = st[0];
    var seen = useRef(!!p.defaultOpen);
    if (open) seen.current = true;
    var pid = useId('ngdisc');
    return h('section', { className: cx('ng-material ng-disc', open && 'is-open', p.className), style: p.style, 'aria-label': p.title },
      h('button', { type: 'button', className: 'ng-disc-head', 'aria-expanded': open ? 'true' : 'false', 'aria-controls': pid, onClick: function () { st[1](!open); } },
        h('span', { className: 'headline' }, p.title),
        h(Icon, { name: 'chevron-down', size: 18, className: 'ng-chev', style: { transform: open ? 'rotate(180deg)' : 'none' } })),
      h('div', { id: pid, className: 'ng-fold', style: { gridTemplateRows: open ? '1fr' : '0fr' } },
        h('div', { className: 'ng-fold-inner' }, seen.current ? h('div', { className: 'ng-disc-body', style: { opacity: open ? 1 : 0 } }, p.children) : null)));
  }

  /* ---------- SleepWindows ---------- */
  function SleepWindows(p) {
    var nights = p.nights || [];
    var ref = useRef(null);
    var W = useWidth(ref, 322);
    var LBL = 36, rowH = p.rowHeight || 12, barH = 6, AX = 20;
    var from = clockMin(p.from || '22:00'), span = (p.hours || 11) * 60;
    var plotW = Math.max(100, W - LBL), n = nights.length || 1, H = n * rowH;
    var r = useReady(p.delay == null ? 300 : p.delay);
    var ready = !!p.instant || r;
    var sc = useState(-1); var scrub = sc[0];
    var timer = useRef(0);
    useEffect(function () { return function () { clearTimeout(timer.current); }; }, []);
    function off(tm) { return (clockMin(tm) - from + 1440) % 1440; }
    function X(m) { return LBL + clamp01(m / span) * plotW; }
    var prev = nights.slice(0, -1);
    var avgBed = prev.length ? prev.reduce(function (a, x) { return a + off(x.bed); }, 0) / prev.length : 0;
    var avgWake = prev.length ? prev.reduce(function (a, x) { return a + off(x.wake); }, 0) / prev.length : 0;
    var last = nights[nights.length - 1];
    var shown = scrub >= 0 ? nights[scrub] : last;
    var diff = last ? Math.round(off(last.bed) - avgBed) : 0;
    var axis = [];
    for (var m = 0; m <= span; m += 120) axis.push(m);
    function pick(e) {
      var rr = e.currentTarget.getBoundingClientRect(), k = rr.height / (e.currentTarget.offsetHeight || 1) || 1;
      return Math.max(0, Math.min(n - 1, Math.floor((e.clientY - rr.top) / k / rowH)));
    }
    return h('section', { className: cx('ng-material ng-history ng-windows', p.className), style: p.style, 'aria-label': p.title || 'Schlaffenster' },
      h('div', { className: 'ng-history-head' },
        h('div', { className: 'ng-vitals-titles' },
          h('h2', { className: 'section-title ng-vitals-title' }, p.title || 'Schlafenszeit'),
          h('p', { className: 'ng-page-lead ng-win-lead' }, p.sentence || ('Meist gehst du um ' + fmtClock(from + avgBed) + ' ins Bett.' + (diff >= 10 ? ' Heute ' + diff + ' Minuten später.' : diff <= -10 ? ' Heute ' + (-diff) + ' Minuten früher.' : ' Heute pünktlich.')))),
        h('div', { className: 'ng-history-now', style: { opacity: scrub >= 0 ? 1 : 0 } },
          h('span', { className: 'meta ng-soft' }, (shown && shown.label) || ''),
          shown ? h('span', { className: 'callout ng-num' }, shown.bed + '–' + shown.wake) : null)),
      h('div', {
        ref: ref, className: 'ng-win', style: { height: H + AX }, role: 'img',
        'aria-label': nights.map(function (x) { return (x.label || '') + ' ' + x.bed + ' bis ' + x.wake; }).join(', '),
        onPointerDown: function (e) { try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { } clearTimeout(timer.current); sc[1](pick(e)); },
        onPointerMove: function (e) { if (e.buttons || e.pointerType === 'touch') sc[1](pick(e)); },
        onPointerUp: function () { timer.current = setTimeout(function () { sc[1](-1); }, 1200); }
      },
        axis.map(function (m, i) {
          return h('span', { key: 'a' + i, className: 'ng-win-axis', style: { left: X(m) + 'px', height: H + 'px' } }, h('span', null, String(Math.floor((from + m) / 60) % 24)));
        }),
        h('span', { className: 'ng-win-avg', style: { left: X(avgBed) + 'px', height: H + 'px' } }),
        h('span', { className: 'ng-win-avg', style: { left: X(avgWake) + 'px', height: H + 'px' } }),
        nights.map(function (x, i) {
          var a = off(x.bed), b = off(x.wake), isLast = i === n - 1, on = scrub >= 0 ? i === scrub : isLast;
          return h(React.Fragment, { key: i },
            isLast || on ? h('span', { className: cx('ng-win-day', on && 'is-on'), style: { top: (i * rowH) + 'px', height: rowH + 'px' } }, x.label) : null,
            h('span', {
              className: cx('ng-win-bar', on && 'is-on'),
              style: {
                left: X(a) + 'px', width: Math.max(4, X(b) - X(a)) + 'px', top: (i * rowH + (rowH - barH) / 2) + 'px', height: barH + 'px',
                background: on ? 'var(--moon)' : 'rgba(157, 180, 232, .3)', transform: 'scaleX(' + (ready ? 1 : 0) + ')',
                transitionDelay: ready && !p.instant ? (i * 35) + 'ms, 0ms' : '0ms'
              }
            }));
        })));
  }

  /* ---------- Belastung: Rechnung wie StrainScoreCalculator ---------- */
  var ZONE_POINTS = [0.5, 1, 2, 3.5, 5];
  var HR_ZONES = [
    { label: 'Zone 1', name: 'Regeneration', from: 0.5, to: 0.6 },
    { label: 'Zone 2', name: 'Grundlage', from: 0.6, to: 0.7 },
    { label: 'Zone 3', name: 'Aerob', from: 0.7, to: 0.8 },
    { label: 'Zone 4', name: 'Schwelle', from: 0.8, to: 0.9 },
    { label: 'Zone 5', name: 'Maximal', from: 0.9, to: 1 }
  ];
  var HR_ZONE_COLORS = ['rgba(224, 138, 90, .3)', 'rgba(224, 138, 90, .5)', 'rgba(224, 138, 90, .74)', 'var(--copper)', 'var(--copper-light)'];
  function strainFromLoad(load) { return 21 * (1 - Math.exp(-0.0065 * Math.max(0, load || 0))); }
  function zonesLoad(minutes) { return (minutes || []).reduce(function (a, m, i) { return a + (m || 0) * ZONE_POINTS[i]; }, 0); }
  function loadTarget(recovery) {
    if (recovery == null) return [8, 12];
    return recovery >= 67 ? [12, 15] : (recovery >= 34 ? [8, 12] : [0, 8]);
  }
  function minutesText(m) { return m >= 60 ? fmtDur(m) + ' h' : Math.round(m) + ' min'; }

  /* ---------- LoadDay: die Belastung über den Tag ---------- */
  function LoadDay(p) {
    var segs = (p.segments || []).map(function (s) { return [clockMin(s[0]), clockMin(s[1]), s[2]]; }).sort(function (a, b) { return a[0] - b[0]; });
    var now = p.now ? clockMin(p.now) : 1440;
    var target = p.target || [12, 15], MAX = p.max || 21;
    var ref = useRef(null);
    var W = useWidth(ref, 358);
    var H = p.height || 240, TOP = 30, BOT = 24;
    var gid = useId('ngday');
    var r = useReady(p.delay == null ? 300 : p.delay);
    var ready = !!p.instant || r;
    var sc = useState(-1); var scrub = sc[0];
    var active = useRef(false), timer = useRef(0);
    useEffect(function () { return function () { clearTimeout(timer.current); }; }, []);
    function X(m) { return m / 1440 * W; }
    function Y(s) { return TOP + (1 - s / MAX) * (H - TOP - BOT); }
    function loadAt(t) {
      var L = 0;
      segs.forEach(function (s) { if (t > s[0]) L += (Math.min(t, s[1]) - s[0]) * ZONE_POINTS[s[2] - 1]; });
      return L;
    }
    var geo = useMemo(function () {
      var pts = [[0, 0]];
      segs.forEach(function (s) {
        if (s[0] >= now) return;
        var end = Math.min(s[1], now);
        for (var t = s[0]; t < end; t += 2) pts.push([t, strainFromLoad(loadAt(t))]);
        pts.push([end, strainFromLoad(loadAt(end))]);
      });
      pts.push([now, strainFromLoad(loadAt(now))]);
      var d = pts.map(function (q, i) { return (i ? 'L' : 'M') + X(q[0]).toFixed(1) + ' ' + Y(q[1]).toFixed(1); }).join(' ');
      var len = pts.reduce(function (a, q, i) { if (!i) return 0; var o = pts[i - 1]; return a + Math.hypot(X(q[0]) - X(o[0]), Y(q[1]) - Y(o[1])); }, 0);
      var area = d + ' L' + X(now).toFixed(1) + ' ' + Y(0).toFixed(1) + ' L0 ' + Y(0).toFixed(1) + ' Z';
      var hi = (p.workouts || []).map(function (w) {
        var a = clockMin(w.from), b = Math.min(clockMin(w.to), now), q = [];
        for (var t = a; t < b; t += 1) q.push([t, strainFromLoad(loadAt(t))]);
        q.push([b, strainFromLoad(loadAt(b))]);
        return { d: q.map(function (z, i) { return (i ? 'L' : 'M') + X(z[0]).toFixed(1) + ' ' + Y(z[1]).toFixed(1); }).join(' '), x: X((a + b) / 2), y: Y(q[q.length - 1][1]), label: w.label };
      });
      return { line: d, area: area, len: Math.ceil(len * 1.04) + 10, hi: hi, end: pts[pts.length - 1] };
    }, [JSON.stringify(p.segments), JSON.stringify(p.workouts), now, W, H]);
    function offFrom(e) {
      var rr = e.currentTarget.getBoundingClientRect(), k = rr.width / (e.currentTarget.offsetWidth || 1) || 1;
      return Math.max(0, Math.min(now, (e.clientX - rr.left) / k / W * 1440));
    }
    var sVal = scrub >= 0 ? strainFromLoad(loadAt(scrub)) : 0;
    var ticks = [0, 6, 12, 18, 24];
    return h('div', {
      ref: ref, className: cx('ng-day-curve', p.className), style: assign({ height: H }, p.style), role: 'img', 'data-zoom': p.zoom,
      'aria-label': 'Belastung über den Tag bis ' + fmtClock(now) + ': ' + fmt1(geo.end[1]) + ', Ziel ' + target[0] + ' bis ' + target[1],
      onPointerDown: function (e) { try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { } active.current = true; clearTimeout(timer.current); sc[1](offFrom(e)); },
      onPointerMove: function (e) { if (active.current) sc[1](offFrom(e)); },
      onPointerUp: function () { active.current = false; timer.current = setTimeout(function () { sc[1](-1); }, 1200); },
      onPointerCancel: function () { active.current = false; sc[1](-1); }
    },
      h('svg', { width: W, height: H, viewBox: '0 0 ' + W + ' ' + H, 'aria-hidden': 'true', className: 'ng-day-svg' },
        h('defs', null,
          h('linearGradient', { id: gid + 'f', x1: 0, y1: Y(MAX * 0.6), x2: 0, y2: Y(0), gradientUnits: 'userSpaceOnUse' },
            h('stop', { offset: 0, style: { stopColor: 'var(--copper)', stopOpacity: 0.34 } }),
            h('stop', { offset: 1, style: { stopColor: 'var(--copper)', stopOpacity: 0 } }))),
        ticks.map(function (t) { return h('line', { key: t, x1: X(t * 60), x2: X(t * 60), y1: TOP - 6, y2: Y(0), className: 'ng-day-guide' }); }),
        h('rect', { x: 0, width: W, y: Y(target[1]), height: Y(target[0]) - Y(target[1]), className: 'ng-day-band' }),
        h('line', { x1: 0, x2: W, y1: Y(target[1]), y2: Y(target[1]), className: 'ng-day-band-edge' }),
        h('line', { x1: 0, x2: W, y1: Y(target[0]), y2: Y(target[0]), className: 'ng-day-band-edge' }),
        h('line', { x1: 18, x2: W, y1: Y(MAX), y2: Y(MAX), className: 'ng-lcurve-max' }),
        h('line', { x1: 0, x2: W, y1: Y(0), y2: Y(0), className: 'ng-day-base' }),
        h('path', { d: geo.area, fill: 'url(#' + gid + 'f)', className: 'ng-day-area', style: { opacity: ready ? 1 : 0 } }),
        now < 1440 ? h('line', { x1: X(geo.end[0]), x2: W, y1: Y(geo.end[1]), y2: Y(geo.end[1]), className: 'ng-day-rest', style: { opacity: ready ? 1 : 0 } }) : null,
        h('path', { d: geo.line, fill: 'none', className: 'ng-day-line', style: { strokeDasharray: geo.len, strokeDashoffset: ready ? 0 : geo.len } }),
        geo.hi.map(function (w, i) { return h('path', { key: i, d: w.d, fill: 'none', className: 'ng-day-work', style: { opacity: ready ? 1 : 0 } }); })),
      h('span', { className: 'ng-day-band-lbl meta', style: { top: (Y(target[1]) + 4) + 'px' } }, 'Ziel'),
      h('span', { className: 'ng-lcurve-y meta', style: { top: Y(MAX) + 'px' } }, String(MAX)),
      geo.hi.map(function (w, i) {
        return h('span', { key: i, className: 'ng-day-work-lbl meta', style: { left: w.x + 'px', top: (w.y - 30) + 'px', opacity: ready ? 1 : 0 } }, w.label);
      }),
      h('span', { className: 'ng-day-now', style: { left: X(geo.end[0]) + 'px', top: Y(geo.end[1]) + 'px', opacity: ready ? 1 : 0 } },
        h('span', { className: 'ng-halo', style: { background: 'var(--copper)' } })),
      ticks.map(function (t) {
        return h('span', { key: t, className: 'ng-day-tick', style: { left: X(t * 60) + 'px', translate: t === 0 ? '0 0' : (t === 24 ? '-100% 0' : '-50% 0') } }, String(t));
      }),
      h('span', { className: 'ng-night-hair', style: { transform: 'translateX(' + (scrub >= 0 ? X(scrub) : 0).toFixed(1) + 'px)', top: (TOP - 6) + 'px', opacity: scrub >= 0 ? 1 : 0, height: (Y(0) - TOP + 6) + 'px' } }),
      h('span', {
        className: 'ng-chart-tip meta ng-day-tip',
        style: { transform: 'translateX(' + Math.max(0, Math.min(W - 110, (scrub >= 0 ? X(scrub) : 0) - 55)).toFixed(1) + 'px)', opacity: scrub >= 0 ? 1 : 0 }
      }, scrub >= 0 ? fmtClock(scrub) + ' · ' + fmt1(sVal) : ''));
  }

  /* ---------- LoadZones: Zeit in den Pulszonen ---------- */
  function LoadZones(p) {
    var mins = p.minutes || [0, 0, 0, 0, 0];
    var maxHr = p.maxHr || 187;
    var total = zonesLoad(mins);
    var top = Math.max.apply(null, mins.concat([1]));
    var st = useState(null); var openKey = st[0];
    var r = useReady(p.delay == null ? 300 : p.delay);
    return h('section', { className: cx('ng-material ng-vitals ng-zones', p.className), style: p.style, 'aria-label': p.title || 'Zeit in den Pulszonen' },
      h('div', { className: 'ng-vitals-head' },
        h('div', { className: 'ng-vitals-titles' },
          h('h2', { className: 'section-title ng-vitals-title' }, p.title || 'Zeit in den Pulszonen'),
          p.lead ? h('p', { className: 'ng-page-lead ng-win-lead' }, p.lead) : null)),
      h('div', { className: 'ng-vitals-list', role: 'list' }, HR_ZONES.map(function (z, i) {
        var m = mins[i] || 0, open = openKey === i, pts = m * ZONE_POINTS[i];
        var from = Math.round(maxHr * z.from), to = Math.round(maxHr * z.to);
        return h('div', { key: i, className: cx('ng-vital-row ng-zrow', open && 'is-open', !m && 'is-empty'), role: 'listitem' },
          h('button', { type: 'button', className: 'ng-vital-head', 'aria-expanded': open ? 'true' : 'false', onClick: function () { st[1](open ? null : i); } },
            h('span', { className: 'ng-vital-line' },
              h('span', { className: 'ng-vital-name' },
                h('span', { className: 'ng-vital-label' }, z.label),
                h('span', { className: 'meta ng-muted' }, z.name)),
              h('span', { className: 'ng-zrow-min ng-num' }, m ? Math.round(m) : '0', h('span', { className: 'meta ng-muted' }, ' min'))),
            h('span', { className: 'ng-zrow-track' },
              h('span', { className: 'ng-zrow-fill', style: { background: HR_ZONE_COLORS[i], transform: 'scaleX(' + (r ? m / top : 0).toFixed(3) + ')', transitionDelay: (i * 70) + 'ms', boxShadow: i === 4 && m ? '0 0 12px rgba(240, 165, 124, .6)' : 'none' } }))),
          h('div', { className: 'ng-fold', style: { gridTemplateRows: open ? '1fr' : '0fr' } },
            h('div', { className: 'ng-fold-inner' },
              h('p', { className: 'ng-zrow-detail', style: { opacity: open ? 1 : 0 } },
                from + '–' + to + ' bpm, ' + Math.round(z.from * 100) + '–' + Math.round(z.to * 100) + ' % deines Maximalpulses. Jede Minute zählt ' + formatNumber(ZONE_POINTS[i], ZONE_POINTS[i] % 1 ? 1 : 0) + (ZONE_POINTS[i] === 1 ? ' Punkt' : ' Punkte') + (m ? ', heute ' + formatNumber(pts, pts % 1 ? 1 : 0) + ' von ' + formatNumber(total, total % 1 ? 1 : 0) + '.' : '.')))));
      })),
      p.estimated || p.onAdjust ? h('div', { className: 'ng-zones-hint' },
        h('span', { className: 'meta ng-muted' }, 'Die Zonen kommen aus deinem Maximalpuls von ' + maxHr + (p.estimated ? ', geschätzt aus deinem Alter.' : '.')),
        h('button', { type: 'button', className: 'ng-textbtn callout', onClick: p.onAdjust },
          p.adjustLabel || 'Maximalpuls anpassen', h(Icon, { name: 'chevron', size: 14, strokeWidth: 2.4 }))) : null);
  }

  /* ---------- LoadSplit: Training und Alltag ---------- */
  function LoadSplit(p) {
    var dayLoad = zonesLoad(p.minutes);
    var works = (p.workouts || []).map(function (w) {
      var L = zonesLoad(w.zones);
      return assign({}, w, { load: L, strain: w.strain != null ? w.strain : strainFromLoad(L), dur: clockMin(w.to) - clockMin(w.from) });
    });
    var trainLoad = works.reduce(function (a, w) { return a + w.load; }, 0);
    var share = dayLoad ? Math.min(1, trainLoad / dayLoad) : 0;
    var pct = Math.round(share * 100);
    var r = useReady(p.delay == null ? 300 : p.delay);
    return h('section', { className: cx('ng-material ng-split', p.className), style: p.style, 'aria-label': p.title || 'Training und Alltag' },
      h('div', { className: 'ng-vitals-titles' },
        h('h2', { className: 'section-title ng-vitals-title' }, p.title || 'Training und Alltag'),
        p.lead ? h('p', { className: 'ng-page-lead ng-win-lead' }, p.lead) : null),
      h('div', { className: 'ng-split-bar', role: 'img', 'aria-label': 'Training ' + pct + ' Prozent, Alltag ' + (100 - pct) + ' Prozent der Tageslast' },
        h('span', { className: 'ng-split-train', style: { width: (r ? share * 100 : 0) + '%' } }),
        h('span', { className: 'ng-split-rest', style: { width: (r ? (1 - share) * 100 : 0) + '%' } })),
      h('div', { className: 'ng-split-legend' },
        h('span', { className: 'ng-split-key' }, h('span', { className: 'ng-dot', style: { background: 'var(--copper)' } }), 'Training', h('span', { className: 'ng-num ng-split-pct' }, pct + ' %')),
        h('span', { className: 'ng-split-key' }, h('span', { className: 'ng-dot', style: { background: 'var(--fill-strong)' } }), 'Alltag', h('span', { className: 'ng-num ng-split-pct' }, (100 - pct) + ' %'))),
      works.length ? h('div', { className: 'ng-split-list', role: 'list' }, works.map(function (w, i) {
        var tot = (w.zones || []).reduce(function (a, m) { return a + (m || 0); }, 0) || 1;
        return h('div', { key: i, className: 'ng-split-row', role: 'listitem' },
          h('div', { className: 'ng-split-row-text' },
            h('span', { className: 'ng-vital-label' }, w.label),
            h('span', { className: 'meta ng-muted' }, w.from + ' · ' + minutesText(w.dur)),
            h('span', { className: 'ng-split-mix', 'aria-hidden': 'true' }, (w.zones || []).map(function (m, k) {
              return m ? h('span', { key: k, style: { flexGrow: m / tot, background: HR_ZONE_COLORS[k] } }) : null;
            }))),
          h('span', { className: 'vital-value ng-num', style: { color: 'var(--copper-light)' } }, fmt1(w.strain)));
      })) : null);
  }

  /* ---------- LoadHistory: 30 Tage mit Zielkorridor ---------- */
  function LoadHistory(p) {
    var values = p.values || [], labels = p.labels || [], targets = p.targets || [];
    var MAX = p.max || 21, H = p.height || 128;
    var ref = useRef(null);
    var W = useWidth(ref, 322);
    var r = useReady(p.delay == null ? 300 : p.delay);
    var ready = !!p.instant || r;
    var sc = useState(-1); var scrub = sc[0];
    var active = useRef(false), timer = useRef(0);
    useEffect(function () { return function () { clearTimeout(timer.current); }; }, []);
    var n = values.length || 1;
    function tg(i) { return targets[i] || p.target || [12, 15]; }
    function state(i) { var t = tg(i), v = values[i]; return v > t[1] ? 'over' : (v < t[0] ? 'below' : 'in'); }
    var inCount = values.filter(function (v, i) { return state(i) === 'in'; }).length;
    function y(v) { return H - clamp01(v / MAX) * H; }
    var slot = W / n;
    function idxFrom(e) {
      var rr = e.currentTarget.getBoundingClientRect();
      return Math.max(0, Math.min(n - 1, Math.floor((e.clientX - rr.left) / rr.width * n)));
    }
    var COL = { in: 'var(--copper)', below: 'var(--fill-strong)', over: 'var(--copper-light)' };
    var shownT = scrub >= 0 ? tg(scrub) : null;
    return h('section', { className: cx('ng-material ng-history', p.className), style: p.style, 'aria-label': p.title || 'Letzte 30 Tage' },
      h('div', { className: 'ng-history-head' },
        h('div', { className: 'ng-vitals-titles' },
          h('h2', { className: 'section-title ng-vitals-title' }, p.title || 'Letzte 30 Tage'),
          h('span', { className: 'meta ng-muted' }, p.caption || ('An ' + inCount + ' von ' + values.length + ' ' + (p.unitLabel || 'Tagen') + ' im Ziel'))),
        h('div', { className: 'ng-history-now', style: { opacity: scrub >= 0 ? 1 : 0 } },
          h('span', { className: 'meta ng-soft' }, scrub >= 0 ? (labels[scrub] || '') + ' · Ziel ' + shownT[0] + '–' + shownT[1] : ''),
          h('span', { className: 'vital-value ng-num' }, scrub >= 0 ? fmt1(values[scrub]) : ''))),
      h('div', {
        ref: ref, className: 'ng-hist', style: { height: H }, role: 'img',
        'aria-label': 'Belastung: ' + values.map(function (v, i) { return (labels[i] || '') + ' ' + fmt1(v); }).join(', '),
        onPointerDown: function (e) { try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { } active.current = true; clearTimeout(timer.current); sc[1](idxFrom(e)); },
        onPointerMove: function (e) { if (active.current) sc[1](idxFrom(e)); },
        onPointerUp: function () { active.current = false; timer.current = setTimeout(function () { sc[1](-1); }, 1100); },
        onPointerCancel: function () { active.current = false; sc[1](-1); }
      },
        h('svg', { width: W, height: H, className: 'ng-hist-band', 'aria-hidden': 'true' },
          values.map(function (v, i) {
            var t = tg(i), x = i * slot;
            return h('g', { key: i },
              h('rect', { x: x, width: slot + 0.5, y: y(t[1]), height: y(t[0]) - y(t[1]), className: 'ng-day-band' }),
              h('line', { x1: x, x2: x + slot, y1: y(t[1]), y2: y(t[1]), className: 'ng-day-band-edge' }),
              t[0] > 0 ? h('line', { x1: x, x2: x + slot, y1: y(t[0]), y2: y(t[0]), className: 'ng-day-band-edge' }) : null);
          })),
        h('div', { className: 'ng-hist-bars ng-load-bars' },
          values.map(function (v, i) {
            var on = i === scrub, last = i === n - 1;
            return h('span', {
              key: i, className: cx('ng-hist-bar', on && 'is-on', last && p.partial && 'is-partial'),
              style: {
                height: (clamp01(v / MAX) * H).toFixed(1) + 'px', background: COL[state(i)],
                opacity: scrub >= 0 ? (on ? 1 : 0.3) : (last ? 1 : 0.7),
                transform: 'scaleY(' + (ready ? 1 : 0) + ')', transitionDelay: ready && !p.instant ? (i * 14) + 'ms, 0ms' : '0ms'
              }
            });
          }))),
      h('div', { className: 'ng-hist-x', 'aria-hidden': 'true' },
        h('span', null, labels[0] || ''), h('span', null, labels[Math.floor((n - 1) / 2)] || ''), h('span', null, labels[n - 1] || '')));
  }

  /* ---------- LoadCurve: Tageslast → Belastung ---------- */
  function LoadCurve(p) {
    var LMAX = p.maxLoad || 450, MAX = 21, target = p.target || [12, 15];
    var ref = useRef(null);
    var W = useWidth(ref, 300);
    var H = p.height || 190, LEFT = 22, TOP = 34, BOT = 26;
    var r = useReady(p.delay == null ? 200 : p.delay);
    var ready = !!p.instant || r;
    var sc = useState(-1); var scrub = sc[0];
    var active = useRef(false), timer = useRef(0);
    useEffect(function () { return function () { clearTimeout(timer.current); }; }, []);
    var pw = Math.max(100, W - LEFT);
    function X(L) { return LEFT + L / LMAX * pw; }
    function Y(s) { return TOP + (1 - s / MAX) * (H - TOP - BOT); }
    var d = '', len = 0, prev = null;
    for (var L = 0; L <= LMAX; L += 5) {
      var x = X(L), yy = Y(strainFromLoad(L));
      d += (L ? ' L' : 'M') + x.toFixed(1) + ' ' + yy.toFixed(1);
      if (prev) len += Math.hypot(x - prev[0], yy - prev[1]);
      prev = [x, yy];
    }
    len = Math.ceil(len) + 10;
    var today = p.load || 0, ts = strainFromLoad(today);
    function offFrom(e) {
      var rr = e.currentTarget.getBoundingClientRect(), k = rr.width / (e.currentTarget.offsetWidth || 1) || 1;
      return Math.max(0, Math.min(LMAX, ((e.clientX - rr.left) / k - LEFT) / pw * LMAX));
    }
    var sl = scrub >= 0 ? Math.round(scrub / 5) * 5 : 0;
    return h('div', {
      ref: ref, className: 'ng-lcurve', style: { height: H }, role: 'img',
      'aria-label': 'Tageslast wird zu Belastung: 50 ergibt 5,8, 150 ergibt 13,1, 300 ergibt 18. Heute ' + Math.round(today) + ', also ' + fmt1(ts) + '.',
      onPointerDown: function (e) { try { e.currentTarget.setPointerCapture(e.pointerId); } catch (err) { } active.current = true; clearTimeout(timer.current); sc[1](offFrom(e)); },
      onPointerMove: function (e) { if (active.current) sc[1](offFrom(e)); },
      onPointerUp: function () { active.current = false; timer.current = setTimeout(function () { sc[1](-1); }, 1200); },
      onPointerCancel: function () { active.current = false; sc[1](-1); }
    },
      h('svg', { width: W, height: H, 'aria-hidden': 'true', className: 'ng-day-svg' },
        h('rect', { x: LEFT, width: pw, y: Y(target[1]), height: Y(target[0]) - Y(target[1]), className: 'ng-day-band' }),
        h('line', { x1: LEFT, x2: W, y1: Y(target[1]), y2: Y(target[1]), className: 'ng-day-band-edge' }),
        h('line', { x1: LEFT, x2: W, y1: Y(target[0]), y2: Y(target[0]), className: 'ng-day-band-edge' }),
        h('line', { x1: LEFT, x2: W, y1: Y(MAX), y2: Y(MAX), className: 'ng-lcurve-max' }),
        h('line', { x1: LEFT, x2: W, y1: Y(0), y2: Y(0), className: 'ng-day-base' }),
        h('path', { d: d, fill: 'none', className: 'ng-day-line', style: { strokeDasharray: len, strokeDashoffset: ready ? 0 : len } }),
        scrub >= 0 ? h('line', { x1: X(sl), x2: X(sl), y1: Y(strainFromLoad(sl)), y2: Y(0), className: 'ng-lcurve-drop' }) : null),
      h('span', { className: 'ng-lcurve-y meta', style: { top: Y(MAX) + 'px' } }, '21'),
      h('span', { className: 'ng-lcurve-y meta', style: { top: Y(0) + 'px' } }, '0'),
      h('span', { className: 'ng-day-band-lbl meta', style: { top: (Y(target[1]) + 4) + 'px' } }, 'Ziel'),
      h('span', { className: 'ng-lcurve-dot', style: { left: X(scrub >= 0 ? sl : today) + 'px', top: Y(scrub >= 0 ? strainFromLoad(sl) : ts) + 'px', opacity: ready ? 1 : 0 } }),
      h('span', { className: 'ng-lcurve-mark meta', style: { left: (X(today) + 10) + 'px', top: (Y(ts) + 6) + 'px', opacity: ready && scrub < 0 ? 1 : 0 } }, 'Heute ' + fmt1(ts)),
      h('span', { className: 'ng-lcurve-x meta', style: { left: LEFT + 'px' } }, '0'),
      h('span', { className: 'ng-lcurve-x meta', style: { left: X(LMAX / 3) + 'px', translate: '-50% 0' } }, String(LMAX / 3)),
      h('span', { className: 'ng-lcurve-x meta', style: { left: X(LMAX * 2 / 3) + 'px', translate: '-50% 0' } }, String(LMAX * 2 / 3)),
      h('span', { className: 'ng-lcurve-x meta', style: { right: '0px' } }, LMAX + ' Tageslast'),
      h('span', {
        className: 'ng-chart-tip meta', style: { top: '-6px', transform: 'translateX(' + Math.max(0, Math.min(W - 150, X(sl) - 75)).toFixed(1) + 'px)', opacity: scrub >= 0 ? 1 : 0 }
      }, scrub >= 0 ? 'Tageslast ' + sl + ' → ' + fmt1(strainFromLoad(sl)) : ''));
  }

  /* ---------- LoadPage ---------- */
  function LoadPage(p) {
    var d = p.data || {};
    var base = p.delay == null ? 700 : p.delay;
    var target = d.target || loadTarget(d.recovery);
    var dayLoad = zonesLoad(d.zones);
    var value = d.value != null ? d.value : strainFromLoad(dayLoad);
    var over = value > target[1];
    var slotRef = useRef(null);
    var sh = useState(0);
    useLayoutEffect(function () {
      var el = slotRef.current;
      if (!el) return undefined;
      function measure() { if (el.clientHeight) sh[1](el.clientHeight); }
      measure();
      if (typeof ResizeObserver === 'undefined') return undefined;
      var ro = new ResizeObserver(measure);
      ro.observe(el);
      return function () { ro.disconnect(); };
    }, []);
    var curveH = p.curveHeight || Math.min(320, sh[0] || 260);
    var recLabel = d.recovery == null ? null : (d.recovery >= 67 ? 'hoch' : (d.recovery >= 34 ? 'mittel' : 'niedrig'));
    return h('div', { className: cx('ng-page', p.className), style: p.style, 'data-zoom-scroll': '' },
      h('div', { className: 'ng-page-col' },
        h('div', { className: 'ng-page-first' },
          h('header', { className: 'ng-page-head' },
            d.kicker ? h('span', { className: 'meta ng-soft ng-zoom-in' }, d.kicker) : null,
            h('h1', { className: 'title-large ng-page-title', 'data-zoom': 'title', 'data-zoom-mode': 'text' }, d.title || 'Belastung')),
          h('div', { className: 'ng-sleep-hero' },
            h('span', { className: 'numeral-xl ng-num ng-load-value', 'data-zoom': 'value', 'data-zoom-mode': 'text' }, fmt1(value)),
            d.lead ? h('p', { className: 'ng-page-lead ng-zoom-in' }, d.lead) : null,
            h('span', { className: 'ng-score-pill callout ng-zoom-in' },
              h('span', { className: 'ng-target-swatch', 'aria-hidden': 'true' }),
              h('span', { 'data-zoom': 'caption', 'data-zoom-mode': 'text' }, 'Ziel ' + target[0] + '–' + target[1]),
              over ? h('span', { style: { color: 'var(--copper-light)' } }, ' · über Ziel')
                : (recLabel ? h('span', { className: 'ng-muted' }, ' · Erholung ' + recLabel) : null))),
          h('div', { ref: slotRef, className: 'ng-load-slot' },
            h(LoadDay, { className: 'ng-zoom-in', segments: d.segments, workouts: d.workouts, now: d.now, target: target, height: curveH, delay: base }))),
        h(LoadZones, { className: 'ng-zoom-in', minutes: d.zones, maxHr: d.maxHr, estimated: d.maxHrEstimated, lead: d.zonesLead, onAdjust: p.onAdjustMaxHr, delay: base + 300 }),
        d.workouts && d.workouts.length ? h(LoadSplit, { className: 'ng-zoom-in', minutes: d.zones, workouts: d.workouts, lead: d.splitLead, delay: base + 400 }) : null,
        d.history ? h(LoadHistory, { className: 'ng-zoom-in', values: d.history, targets: d.historyTargets, labels: d.historyLabels, partial: d.partialToday, delay: base + 500 }) : null,
        d.rules ? h(Disclosure, { className: 'ng-zoom-in', title: d.explainTitle || 'So wird die Belastung berechnet' },
          d.explainLead ? h('p', { className: 'ng-body ng-explain-lead' }, d.explainLead) : null,
          h(LoadCurve, { load: dayLoad, target: target, delay: 100 }),
          h('ul', { className: 'ng-explain-rules ng-explain-rules-copper' }, d.rules.map(function (r, i) {
            return h('li', { key: i }, h('span', { className: 'ng-explain-bullet', 'aria-hidden': 'true' }), h('span', null, r));
          }))) : null,
        d.foot ? h('p', { className: 'ng-page-foot meta ng-zoom-in' }, d.foot) : null));
  }

  /* ========== Shell: Tab-Bühne, AyriAI-Knopf und -Chat ========== */

  /* Tab-Bühne: hält jeden Bereich in einer eigenen Ebene. Beim Wechsel gleitet der alte Bereich
     leicht gegen die Richtung und blendet aus (300 ms), der neue kommt aus der Richtung des Tabs
     (560 ms, ease-luxe), seine Blöcke steigen nacheinander auf (je 55 ms). Der Ring des neuen
     Bereichs leuchtet neu auf (enter zählt mit). Bewegung reduzieren: sofort, ohne Gleiten. */
  function TabStage(p) {
    var v = p.value, S = useState({ cur: v, out: null, dir: 1, seq: 0, ep: {} }), s = S[0], T = useRef(0);
    if (s.cur !== v) {
      var ep = assign({}, s.ep); ep[v] = (ep[v] || 0) + 1;
      s = { cur: v, out: s.cur, dir: v > s.cur ? 1 : -1, seq: s.seq + 1, ep: ep };
      S[1](s);
    }
    useEffect(function () {
      if (s.out == null) return undefined;
      var my = s.seq;
      clearTimeout(T.current);
      T.current = setTimeout(function () { S[1](function (o) { return o.seq === my ? assign({}, o, { out: null }) : o; }); }, 380);
      return undefined;
    }, [s.seq]);
    useEffect(function () { return function () { clearTimeout(T.current); }; }, []);
    return h('div', { className: cx('ng-tabstage', p.className), style: { '--dir': s.dir } },
      (p.panes || []).map(function (render, i) {
        var active = i === s.cur, leaving = i === s.out;
        /* Die Ebene selbst bleibt sichtbar: Leisten eines Bereichs (z. B. ein laufendes Training) gelten in allen Tabs.
           Ausgeblendet wird nur die Inhaltsebene (visible), animiert wird sie über .ng-trarea bzw. .ng-tabcontent. */
        return h('div', { key: i, className: cx('ng-tabpane', active && 'is-in', active && s.seq > 0 && 'is-entering', leaving && 'is-out') },
          render({ visible: active || leaving, active: active, enter: s.ep[i] || 0 }));
      }));
  }

  /* AyriAI-Knopf oben rechts: Orb, bei Neuem ein goldener Punkt (springt einmal auf) */
  function AyriButton(p) {
    return h('span', { className: 'ng-ayribtn', 'aria-hidden': 'true' },
      h(AiOrb, { size: p.size || 28 }),
      p.unread ? h('span', { className: 'ng-ayribtn-dot' }) : null);
  }

  /* AyriAI im Stil von Siri: kein Blatt, sondern eine Ebene über allem. Ein Lichtrand läuft um den ganzen Schirm,
     die Seite dahinter wird dunkel und unscharf. Unten liegt das Eingabefeld aus Glas mit eigenem Lichtrand,
     darüber die Antworten als Karten. Zustände: ruhig · hört zu · denkt nach · antwortet – der Lichtrand zeigt sie.
     Die Einschätzung des Tages ist die erste Karte (mit „Neu“). */
  function AyriChat(p) {
    var M = useState(p.messages || []), msgs = M[0], txt = useState(''), Ph = useState('idle'), phase = Ph[0];
    var mounted = useState(!!p.open), closing = useState(false), list = useRef(null), input = useRef(null), T = useRef(0);
    useEffect(function () {
      if (p.open) { mounted[1](true); closing[1](false); }
      else if (mounted[0]) { closing[1](true); clearTimeout(T.current); Ph[1]('idle'); var t = setTimeout(function () { mounted[1](false); }, 420); return function () { clearTimeout(t); }; }
      return undefined;
    }, [p.open]);
    useEffect(function () { return function () { clearTimeout(T.current); }; }, []);
    useEffect(function () { var el = list.current; if (el) el.scrollTop = el.scrollHeight; }, [msgs.length, phase, mounted[0]]);
    useEffect(function () {
      if (!p.open) return undefined;
      function key(e) { if (e.key === 'Escape' && p.onClose) p.onClose(); }
      window.addEventListener('keydown', key); return function () { window.removeEventListener('keydown', key); };
    }, [p.open]);
    if (!mounted[0]) return null;
    function ask(q) {
      var v = String(q || '').trim(); if (!v || phase === 'thinking') return;
      clearTimeout(T.current);
      M[1](function (m) { return m.map(function (x) { return x.fresh ? assign({}, x, { fresh: false }) : x; }).concat([{ from: 'me', text: v }]); });
      txt[1](''); Ph[1]('thinking'); vibrate(6);
      T.current = setTimeout(function () {
        var a = p.reply ? p.reply(v) : 'Im Prototyp antworte ich mit einem Beispiel. In der App kommt hier meine Antwort auf deine Frage.';
        M[1](function (m) { return m.concat([{ from: 'ai', text: a, fresh: true }]); }); Ph[1]('answering'); vibrate([6, 30, 6]);
        T.current = setTimeout(function () { Ph[1]('idle'); }, Math.min(4200, 600 + String(a).split(' ').length * 34));
      }, p.thinkMs == null ? 1700 : p.thinkMs);
    }
    function listen() {
      if (phase === 'listening') { clearTimeout(T.current); Ph[1]('idle'); return; }
      if (phase === 'thinking') return;
      vibrate(8); Ph[1]('listening');
      T.current = setTimeout(function () { ask(p.heard || (p.suggestions || [])[0] || 'Wie war meine Nacht?'); }, 2400);
    }
    /* Fragen und Antworten paarweise: eine Frage steht groß über ihrer Antwort */
    var turns = [], cur = null;
    msgs.forEach(function (m) { if (m.from === 'me') { cur = { q: m.text, a: [] }; turns.push(cur); } else { if (!cur) { cur = { q: null, a: [] }; turns.push(cur); } cur.a.push(m); cur = null; } });
    var hasText = !!txt[0].trim(), showSugg = (p.suggestions || []).length && phase === 'idle' && !hasText;
    return h('div', { className: cx('ng-ayri', 'is-' + phase, closing[0] && 'is-closing', p.className), role: 'dialog', 'aria-modal': 'true', 'aria-label': 'AyriAI' },
      h('div', { className: 'ng-ayri-scrim', onClick: p.onClose }),
      h('div', { className: 'ng-ayri-glow', 'aria-hidden': 'true' }, h('span', null, h('i')), h('b'), h('em')),
      h('div', { className: 'ng-ayri-top' },
        h(Eyebrow, { tone: 'gold' }, 'AYRIAI'),
        h(GlassButton, { label: 'AyriAI schließen', icon: 'close', size: 44, onPress: p.onClose })),
      h('div', { ref: list, className: 'ng-ayri-log ng-chat', onClick: function (e) { if (e.target === e.currentTarget && p.onClose) p.onClose(); }, role: 'log', 'aria-live': 'polite', 'aria-label': 'Verlauf mit AyriAI' },
        turns.map(function (t, i) {
          return h('div', { key: i, className: 'ng-ayri-turn' },
            t.q ? h('p', { className: 'ng-ayri-ask' }, t.q) : null,
            t.a.map(function (m, k) {
              var words = String(m.text || '').split(' ');
              return h('section', { key: k, className: cx('ng-material ng-ayri-card', m.isNew && 'is-new') },
                h('div', { className: 'ng-ayri-cardhead' }, h(AiOrb, { size: 22 }),
                  h('span', { className: 'meta' }, m.kicker || 'AyriAI'), m.isNew ? h('span', { className: 'ng-chat-new' }, 'Neu') : null),
                m.title ? h('p', { className: 'ng-chat-title' }, m.title) : null,
                h('p', { className: 'body ng-body' }, m.fresh ? words.map(function (w, j) { return h('span', { key: j, className: 'ng-ayri-word', style: { animationDelay: (j * 34) + 'ms' } }, w + ' '); }) : m.text));
            }),
            t.q && !t.a.length ? h('section', { className: 'ng-material ng-ayri-card is-thinking', 'aria-label': 'AyriAI denkt nach' },
              h(AiOrb, { size: 22, className: 'ng-chat-orb is-busy' }), h('span', { className: 'callout ng-soft' }, 'AyriAI denkt nach'), h('span', { className: 'ng-ayri-dots' }, h('i'), h('i'), h('i'))) : null);
        })),
      h('div', { className: cx('ng-ayri-sugg ng-chat-sugg', !showSugg && 'is-off'), 'aria-hidden': showSugg ? undefined : 'true' },
        (p.suggestions || []).map(function (q) { return h('button', { key: q, type: 'button', className: 'ng-glass ng-spring ng-ayri-chip callout', tabIndex: showSugg ? 0 : -1, onClick: function () { ask(q); } }, q); })),
      h('form', { className: 'ng-glass ng-ayri-composer', onSubmit: function (e) { e.preventDefault(); ask(txt[0]); } },
        h('span', { className: 'ng-ayri-ring', 'aria-hidden': 'true' }, h('i')),
        h(AiOrb, { size: 28, className: phase === 'thinking' ? 'ng-chat-orb is-busy' : '' }),
        phase === 'listening'
          ? h('span', { className: 'ng-ayri-hear', role: 'status' }, h('span', { className: 'ng-ayri-wave', 'aria-hidden': 'true' }, h('i'), h('i'), h('i'), h('i'), h('i'), h('i'), h('i')), h('span', { className: 'body ng-soft' }, 'Ich höre zu'))
          : h('input', { ref: input, className: 'ng-ayri-input', value: txt[0], placeholder: 'Frag AyriAI', 'aria-label': 'Nachricht an AyriAI', enterKeyHint: 'send', onChange: function (e) { txt[1](e.target.value); } }),
        hasText && phase !== 'listening'
          ? h('button', { type: 'submit', className: 'ng-ayri-send ng-chat-send', disabled: phase === 'thinking', 'aria-label': 'Senden' }, h(Icon, { name: 'arrow', size: 18, strokeWidth: 2.4 }))
          : h('button', { type: 'button', className: cx('ng-ayri-mic', phase === 'listening' && 'is-on'), onClick: listen, 'aria-label': phase === 'listening' ? 'Zuhören beenden' : 'Sprechen', 'aria-pressed': phase === 'listening' ? 'true' : 'false' }, h(Icon, { name: 'mic', size: 20 }))));
  }

  /* ========== Auftakt: Start der App ========== */

  /* Der Auftakt spielt, bis alle Daten da sind (meist 5–10 s). Er zeigt keine Werte, keine Ringe und keinen Fortschritt:
     Ein Lichtband zieht mit Schwung durch den Schirm, nie zweimal auf demselben Weg. Dazu erscheinen große Sätze, jeder einmal:
     erst der Gruß, dann je geladener Quelle ein Satz in Worten („Deine Nacht war ruhig.“). Mit jedem Satz holt das Band Schwung
     und wechselt den Ton. Lücken füllen Sätze aus lokalen Daten. Am Ende fegt das Band einmal quer über den Schirm und gibt
     die Startseite frei. */
  var LAUNCH_RGB = { gold: [231, 201, 143], jade: [166, 227, 198], copper: [240, 165, 124], moon: [185, 203, 242], leaf: [211, 228, 166], dawn: [248, 210, 181], alert: [245, 161, 155] };
  function LaunchSequence(p) {
    var S = useState({ phase: 'intro', beat: null, prev: null, n: 0 }), s = S[0];
    var live = useRef(null), canvas = useRef(null), fx = useRef({ boost: 3.4, tone: 'gold', out: false });
    live.current = p;

    /* Regie: wann welcher Satz kommt und wann übergeben wird */
    useEffect(function () {
      var reduce = prefersReduced();
      var T0 = reduce ? 200 : 700;
      var st = { phase: 'intro', beat: null, prev: null, n: 0 };
      var seen = {}, t0 = performance.now(), beatAt = 0, revealAt = 0, iv = 0;
      function push() { S[1]({ phase: st.phase, beat: st.beat, prev: st.prev, n: st.n }); }
      function next(list) { for (var i = 0; i < (list || []).length; i++) if (!seen[list[i].key]) return list[i]; return null; }
      function show(b, now, quiet) {
        seen[b.key] = 1;
        st.prev = st.beat; st.beat = b; st.n += 1; beatAt = now;
        fx.current.tone = b.tone || 'gold';
        if (!quiet) { fx.current.boost = Math.max(fx.current.boost, 2.6); vibrate(6); }
        if (live.current.onTone) live.current.onTone(b.tone || 'gold');
        push();
      }
      function tick() {
        var now = performance.now() - t0, L = live.current, since = now - beatAt;
        if (st.phase === 'intro') {
          if (now >= T0) { st.phase = 'read'; show({ key: '__gruss', text: L.greeting || 'Guten Morgen.', accent: L.name, tone: 'gold' }, now, true); }
          return;
        }
        if (st.phase === 'read') {
          if (L.ready && since >= (st.n <= 1 ? 1500 : 900)) {
            st.phase = 'reveal'; revealAt = now; fx.current.boost = 7; fx.current.out = true; vibrate([8, 40, 14]);
            if (L.onTone) L.onTone(null);
            if (L.onReveal) L.onReveal();
            push(); return;
          }
          var f = next(L.facts), m = f ? null : next(L.moments);
          if (f && since >= 1500) show(f, now);
          else if (m && since >= 2100) show(m, now);
          return;
        }
        if (st.phase === 'reveal' && now - revealAt >= 1000) {
          st.phase = 'done'; clearInterval(iv); push();
          if (live.current.onDone) live.current.onDone();
        }
      }
      iv = setInterval(tick, 50);
      return function () { clearInterval(iv); };
    }, []);

    /* Lichtband: ein Kopf wandert auf einer Bahn aus vier Schwingungen, die sich nicht wiederholt; dahinter ein Band,
       das sich wie Seide dreht (Breite schwankt) und zum Ende hin ausläuft. Schwung = kurzzeitig höheres Tempo. */
    useEffect(function () {
      var cv = canvas.current; if (!cv) return undefined;
      var ctx = cv.getContext('2d'); if (!ctx) return undefined;
      var reduce = prefersReduced(), W = 1, H = 1, raf = 0, last = 0, u = -1.95, pts = [], col = LAUNCH_RGB.gold.slice(), alive = true;
      function size() {
        var r = Math.min(window.devicePixelRatio || 1, 2);
        W = Math.max(1, cv.clientWidth); H = Math.max(1, cv.clientHeight);
        cv.width = Math.round(W * r); cv.height = Math.round(H * r); ctx.setTransform(r, 0, 0, r, 0, 0);
      }
      function head(v) {
        return {
          x: W * (0.5 + 0.62 * Math.sin(v + 0.3) + 0.12 * Math.sin(v * 2.31 + 1.7)),
          y: H * (0.56 + 0.25 * Math.sin(v * 1.37 + 2.1) + 0.08 * Math.sin(v * 3.17 + 0.4)),
          u: v
        };
      }
      function step(dt) {
        var f = fx.current;
        f.boost *= Math.exp(-dt * 1.9);
        var n = Math.max(1, Math.ceil(dt * 240)), dv = dt * (1.05 + f.boost) / n;
        for (var i = 0; i < n; i++) { u += dv; pts.push(head(u)); }
        /* Bandlänge nach Weg, nicht nach Zeit: schnell = lang gezogen */
        var len = 0, k = pts.length - 1;
        for (; k > 0; k--) { len += Math.hypot(pts[k].x - pts[k - 1].x, pts[k].y - pts[k - 1].y); if (len > 900) break; }
        if (k > 0) pts.splice(0, k);
        var t = LAUNCH_RGB[f.tone] || LAUNCH_RGB.gold, q = Math.min(1, dt * 2.4);
        for (var c = 0; c < 3; c++) col[c] += (t[c] - col[c]) * q;
      }
      function draw() {
        ctx.clearRect(0, 0, W, H);
        var n = pts.length; if (n < 4) return;
        var L = [], R = [];
        for (var i = 0; i < n; i++) {
          var a = pts[Math.max(0, i - 1)], b = pts[Math.min(n - 1, i + 1)], dx = b.x - a.x, dy = b.y - a.y, d = Math.hypot(dx, dy) || 1;
          var fr = i / (n - 1), taper = Math.pow(Math.sin(Math.PI * Math.pow(fr, 1.6)), 0.7);
          var w = 17 * taper * (0.22 + 0.78 * Math.abs(Math.sin(pts[i].u * 2.3 + 0.6)));
          L.push([pts[i].x - dy / d * w, pts[i].y + dx / d * w]); R.push([pts[i].x + dy / d * w, pts[i].y - dx / d * w]);
        }
        var rgb = Math.round(col[0]) + ',' + Math.round(col[1]) + ',' + Math.round(col[2]);
        var g = ctx.createLinearGradient(pts[0].x, pts[0].y, pts[n - 1].x, pts[n - 1].y);
        var hot = Math.round(col[0] * 0.4 + 153) + ',' + Math.round(col[1] * 0.4 + 150) + ',' + Math.round(col[2] * 0.4 + 144);
        g.addColorStop(0, 'rgba(' + rgb + ',0)'); g.addColorStop(0.4, 'rgba(' + rgb + ',.46)'); g.addColorStop(0.82, 'rgba(' + rgb + ',.8)'); g.addColorStop(1, 'rgba(' + hot + ',.92)');
        ctx.beginPath(); ctx.moveTo(L[0][0], L[0][1]);
        for (var j = 1; j < n; j++) ctx.lineTo(L[j][0], L[j][1]);
        for (var m = n - 1; m >= 0; m--) ctx.lineTo(R[m][0], R[m][1]);
        ctx.closePath();
        ctx.globalCompositeOperation = 'lighter';
        ctx.shadowColor = 'rgba(' + rgb + ',.9)'; ctx.shadowBlur = 34; ctx.fillStyle = g; ctx.fill();
        ctx.shadowBlur = 0; ctx.globalCompositeOperation = 'source-over';
      }
      function frame(now) {
        if (!alive) return;
        var dt = Math.min(0.05, (now - (last || now)) / 1000); last = now;
        step(dt); draw();
        raf = requestAnimationFrame(frame);
      }
      size();
      if (reduce) { u = 0.4; for (var i = 0; i < 70; i++) step(1 / 60); draw(); }
      else raf = requestAnimationFrame(frame);
      window.addEventListener('resize', size);
      return function () { alive = false; cancelAnimationFrame(raf); window.removeEventListener('resize', size); };
    }, []);

    if (s.phase === 'done') return null;
    function line(b, key, out) {
      var words = String(b.text || '').split(' '), acc = b.accent ? String(b.accent).split(' ') : [];
      return h('p', { key: key, className: cx('ng-launch-line', out && 'is-out') }, words.map(function (w, i) {
        var bare = w.replace(/[.,!?…]/g, ''), on = acc.indexOf(bare) >= 0;
        return h('span', { key: i, className: cx('ng-launch-w', on && 'is-accent'), style: { animationDelay: (i * 70) + 'ms', color: on ? tone(b.tone || 'gold').text : undefined } }, w);
      }));
    }
    return h('div', { className: cx('ng-launch', 'is-' + s.phase, p.className), style: p.style },
      h('canvas', { ref: canvas, className: 'ng-launch-ribbon', 'aria-hidden': 'true' }),
      h('div', { className: 'ng-launch-sweep', 'aria-hidden': 'true' }),
      h('div', { className: 'ng-launch-lines', role: 'status', 'aria-live': 'polite' },
        s.prev ? line(s.prev, 'b' + (s.n - 1), true) : null,
        s.beat ? line(s.beat, 'b' + s.n, false) : null),
      h('span', { className: 'ng-launch-mark', 'aria-hidden': 'true' }, p.wordmark || 'VELA'));
  }

  /* ========== Abläufe: gemeinsame Bausteine und Morgen-Tour ========== */

  /* Großer Satz wie im Auftakt: Wörter kommen nacheinander mit Schwung, ein Wort leuchtet im Ton */
  function SayLine(p) {
    var words = String(p.text || '').split(' '), acc = p.accent ? String(p.accent).split(' ') : [];
    return h(p.as || 'h2', { className: cx('ng-say', p.out && 'is-out', p.className), style: p.style }, words.map(function (w, i) {
      var on = acc.indexOf(w.replace(/[.,!?…]/g, '')) >= 0;
      return h('span', { key: i, className: cx('ng-say-w', on && 'is-accent'), style: { animationDelay: ((p.delay || 0) + i * 60) + 'ms', color: on ? tone(p.tone || 'gold').text : undefined } }, w);
    }));
  }

  /* Gefühls-Skala: eine Zeile aus 3–5 Wörtern, eine Glas-Linse gleitet auf die Wahl, links davon füllt sich der Ton.
     Antippen oder mit dem Finger darüberziehen. value = Index (0 …) oder null. */
  function FeelScale(p) {
    var opts = p.options || [], n = opts.length, v = p.value, has = v != null && v >= 0, ref = useRef(null), drag = useRef(false);
    function pick(i) { if (i < 0 || i >= n || i === v) return; vibrate(5); if (p.onChange) p.onChange(i); }
    function at(e) { var el = ref.current; if (!el) return -1; var b = el.getBoundingClientRect(); return Math.max(0, Math.min(n - 1, Math.floor((e.clientX - b.left) / b.width * n))); }
    return h('div', {
      ref: ref, className: cx('ng-feel', has && 'is-set', p.className), role: 'radiogroup', 'aria-label': p.label,
      style: assign({ '--n': n, '--i': has ? v : 0, '--feel': tone(p.tone || 'gold').solid }, p.style),
      onPointerDown: function (e) { drag.current = true; try { e.currentTarget.setPointerCapture(e.pointerId); } catch (x) { } pick(at(e)); },
      onPointerMove: function (e) { if (drag.current) pick(at(e)); },
      onPointerUp: function () { drag.current = false; }, onPointerCancel: function () { drag.current = false; }
    },
      h('span', { className: 'ng-feel-fill', 'aria-hidden': 'true' }),
      h('span', { className: 'ng-glass ng-feel-lens', 'aria-hidden': 'true' }),
      opts.map(function (o, i) {
        return h('button', {
          key: o, type: 'button', role: 'radio', 'aria-checked': has && i === v ? 'true' : 'false', className: cx('ng-feel-opt', has && i === v && 'is-on', has && i < v && 'is-below'),
          onClick: function (e) { if (e.detail === 0) pick(i); }
        }, o);
      }));
  }

  /* Frage-Karte eines Ablaufs: kleine Zeile, Frage, Skala, darunter optionale Chips */
  function TourQuestion(p) {
    return h('section', { className: cx('ng-material ng-tour-card ng-tour-q', p.className), 'aria-label': p.title },
      h(Eyebrow, { tone: p.tone }, String(p.kicker || 'Und gefühlt?').toUpperCase()),
      h('h3', { className: 'headline ng-tour-qtitle' }, p.title),
      p.options ? h(FeelScale, { options: p.options, value: p.value, onChange: p.onChange, tone: p.tone, label: p.title }) : null,
      p.children);
  }
  function TourChips(p) {
    var sel = p.value || [];
    return h('div', { className: 'ng-tour-chips' },
      p.title ? h('span', { className: 'meta ng-muted ng-tour-chiptitle' }, p.title) : null,
      h('div', { className: 'ng-tchips is-wrap', role: 'group', 'aria-label': p.title || p.label },
        (p.options || []).map(function (o) {
          var on = sel.indexOf(o) >= 0;
          return h('button', { key: o, type: 'button', className: cx('ng-tchip callout', on && 'is-on'), 'aria-pressed': on ? 'true' : 'false', onClick: function () { vibrate(4); p.onToggle(o); } }, o);
        })));
  }
  function tourToggle(list, tag, exclusive) {
    var l = (list || []).slice(), i = l.indexOf(tag);
    if (i >= 0) { l.splice(i, 1); return l; }
    if (exclusive && tag === exclusive) return [tag];
    if (exclusive) l = l.filter(function (x) { return x !== exclusive; });
    l.push(tag); return l;
  }

  var TOUR_WORDS = {
    sleep: ['Mies', 'Unruhig', 'Okay', 'Gut', 'Tief'], fit: ['Erschöpft', 'Müde', 'Okay', 'Gut', 'Top'], mood: ['Gereizt', 'Gedrückt', 'Neutral', 'Gut', 'Super'],
    tension: ['Gar nicht', 'Etwas', 'Deutlich', 'Stark'], sleepNotes: ['Nachts aufgewacht', 'Schwer eingeschlafen', 'Zu früh wach'], sore: ['Keiner', 'Beine', 'Oberkörper', 'Rücken'],
    yesterday: [
      { title: 'Konsum', tags: ['Alkohol', 'Koffein nach 14 Uhr', 'Spät gegessen', 'Nikotin'] },
      { title: 'Abend', tags: ['Bildschirm im Bett', 'Sauna', 'Dehnen', 'Lesen'] },
      { title: 'Zustand', tags: ['Stressiger Tag', 'Angeschlagen', 'Reise', 'Nickerchen'] }
    ]
  };

  /* Morgen-Tour: sechs Blicke auf den Morgen, jeder mit einem großen Satz. Nichts läuft von selbst weiter.
     Nacht (moon) · Körper (jade) · Kopf (dawn) · Gestern (gold) · Heute (copper) · AyriAI (gold).
     Antworten werden bei jeder Änderung gemeldet (onAnswers); Schließen verliert nichts. */
  function MorningTour(p) {
    var d = p.data || {}, quiet = !!p.skipQuestions;
    var chapters = ['nacht', 'koerper'].concat(quiet ? [] : ['kopf', 'gestern'], ['heute', 'ayri']);
    var TONE = { nacht: 'moon', koerper: 'jade', kopf: 'dawn', gestern: 'gold', heute: 'copper', ayri: 'gold' };
    var St = useState({ i: 0, dir: 1, seq: 0 }), st = St[0];
    var A = useState(p.answers || {}), a = A[0];
    var Ai = useState('idle'), ai = Ai[0];
    var closing = useState(false), mounted = useState(!!p.open), body = useRef(null), T = useRef(0);
    var key = chapters[Math.min(st.i, chapters.length - 1)], tn = TONE[key];
    useEffect(function () {
      if (p.open) { mounted[1](true); closing[1](false); St[1]({ i: 0, dir: 1, seq: 0 }); Ai[1]('idle'); A[1](p.answers || {}); }
      else if (mounted[0]) { closing[1](true); var t = setTimeout(function () { mounted[1](false); }, 500); return function () { clearTimeout(t); }; }
      return undefined;
    }, [p.open]);
    useEffect(function () { if (p.onTone && mounted[0]) p.onTone(p.open ? tn : null); }, [tn, p.open, mounted[0]]);
    useEffect(function () { if (body.current) body.current.scrollTop = 0; }, [st.seq]);
    /* AyriAI schreibt, sobald „Heute“ erreicht ist – auf der letzten Seite ist die Einschätzung dann meist schon da */
    useEffect(function () {
      if (!p.open || ai !== 'idle' || (key !== 'heute' && key !== 'ayri')) return undefined;
      Ai[1]('busy');
      T.current = setTimeout(function () { Ai[1]('done'); }, p.thinkMs == null ? 2600 : p.thinkMs);
      return undefined;
    }, [key, p.open]);
    useEffect(function () { return function () { clearTimeout(T.current); }; }, []);
    if (!mounted[0]) return null;

    function set(patch) { var nx = assign({}, a, patch); A[1](nx); if (p.onAnswers) p.onAnswers(nx); }
    function go(n) { if (n < 0 || n >= chapters.length) return; vibrate(6); St[1]({ i: n, dir: n > st.i ? 1 : -1, seq: st.seq + 1 }); }
    function finish(ask) { vibrate([8, 40, 14]); if (p.onClose) p.onClose(true, a, ask ? 'ask' : null); }
    var last = st.i === chapters.length - 1;

    function nacht() {
      var s = d.sleep;
      return [
        d.greeting ? h('span', { key: 'g', className: 'meta ng-tour-greet' }, d.greeting) : null,
        h(SayLine, { key: 's', text: s ? s.line : 'Von heute Nacht gibt es keine Daten.', accent: s ? s.accent : 'keine', tone: 'moon' }),
        s ? h('section', { key: 'c', className: 'ng-material ng-tour-card', 'aria-label': 'Schlaf' },
          h('div', { className: 'ng-tour-hero' },
            h('span', { className: 'ng-tour-num ng-num' }, s.duration, h('small', null, 'h')),
            s.badge ? h('span', { className: 'ng-pill meta' }, s.badge) : null),
          h(StageBar, { stages: s.stages, delay: 420, height: 10 }),
          h('div', { className: 'ng-tour-facts' }, (s.facts || []).map(function (f) {
            return h('div', { key: f.label }, h('span', { className: 'meta ng-muted' }, f.label), h('span', { className: 'callout ng-strong ng-num' }, f.value));
          })),
          s.hint ? h('p', { className: 'ng-tour-hint callout' }, h(Icon, { name: 'bed', size: 16 }), h('span', null, s.hint)) : null) : null,
        quiet ? null : h(TourQuestion, { key: 'q', tone: 'moon', title: 'Wie erholt bist du aufgewacht?', options: TOUR_WORDS.sleep, value: a.sleepFeel, onChange: function (v) { set({ sleepFeel: v }); } },
          h(TourChips, { label: 'Was war in der Nacht?', options: TOUR_WORDS.sleepNotes, value: a.sleepNotes, onToggle: function (t) { set({ sleepNotes: tourToggle(a.sleepNotes, t) }); } }))
      ];
    }
    function koerper() {
      var r = d.recovery;
      return [
        h(SayLine, { key: 's', text: r ? r.line : 'Für deine Erholung fehlen noch Daten.', accent: r ? r.accent : 'fehlen', tone: 'jade' }),
        r ? h('section', { key: 'c', className: 'ng-material ng-tour-card', 'aria-label': 'Erholung' },
          h('div', { className: 'ng-tour-hero' },
            h('span', { className: 'ng-tour-num ng-num' }, r.score),
            h('span', { className: 'ng-tour-herotext' }, h(Eyebrow, { tone: 'jade' }, 'ERHOLUNG'), h('span', { className: 'callout', style: { color: 'var(--jade-light)' } }, r.status))),
          h('div', { className: 'ng-tour-factors' }, (r.factors || []).map(function (f, i) { return h(FactorRow, { key: f.name, name: f.name, value: f.value, ratio: f.ratio, tone: f.tone || 'jade', delay: 420, stagger: i * 90 }); })),
          r.vitals ? h('p', { className: 'ng-tour-hint callout' }, h(Icon, { name: 'heart', size: 16 }), h('span', null, r.vitals.text, r.vitals.note ? h('span', { style: { color: 'var(--alert-light)' } }, ' · ' + r.vitals.note) : null)) : null) : null,
        quiet ? null : h(TourQuestion, { key: 'q', tone: 'jade', title: 'Wie fühlt sich dein Körper an?', options: TOUR_WORDS.fit, value: a.fit, onChange: function (v) { set({ fit: v }); } },
          h(TourChips, { title: 'Muskelkater?', options: TOUR_WORDS.sore, value: a.sore, onToggle: function (t) { set({ sore: tourToggle(a.sore, t, 'Keiner') }); } }))
      ];
    }
    function kopf() {
      return [
        h(SayLine, { key: 's', text: 'Und wie geht es dir im Kopf?', accent: 'Kopf', tone: 'dawn' }),
        h(TourQuestion, { key: 'q1', tone: 'dawn', kicker: 'Stimmung', title: 'Wie ist deine Stimmung heute?', options: TOUR_WORDS.mood, value: a.mood, onChange: function (v) { set({ mood: v }); } }),
        h(TourQuestion, { key: 'q2', tone: 'dawn', kicker: 'Anspannung', title: 'Fühlst du dich angespannt?', options: TOUR_WORDS.tension, value: a.tension, onChange: function (v) { set({ tension: v }); } })
      ];
    }
    function gestern() {
      var y = a.yesterday || [];
      return [
        h(SayLine, { key: 's', text: 'War gestern etwas anders?', accent: 'anders', tone: 'gold' }),
        h('section', { key: 'c', className: 'ng-material ng-tour-card ng-tour-q', 'aria-label': 'Gestern' },
          TOUR_WORDS.yesterday.map(function (g) {
            return h(TourChips, { key: g.title, title: g.title, options: g.tags, value: y, onToggle: function (t) { set({ yesterday: tourToggle(y, t) }); } });
          })),
        h('p', { key: 'n', className: 'meta ng-muted ng-tour-note' }, y.length ? 'AyriAI rechnet das in deine Einschätzung ein.' : 'Nichts davon? Dann einfach weiter.')
      ];
    }
    function heute() {
      var t = d.day || {};
      return [
        h(SayLine, { key: 's', text: t.line || 'Das steht heute an.', accent: t.accent || 'heute', tone: 'copper' }),
        h('section', { key: 'c', className: 'ng-material ng-tour-card', 'aria-label': 'Dein Tag' },
          t.target ? h('div', { className: 'ng-tour-hero' },
            h('span', { className: 'ng-tour-num ng-num' }, t.target),
            h('span', { className: 'ng-tour-herotext' }, h(Eyebrow, { tone: 'copper' }, 'BELASTUNG HEUTE'), h('span', { className: 'callout ng-soft' }, t.targetNote || 'dein Ziel'))) : null,
          h('ul', { className: 'ng-tour-rows' }, (t.rows || []).map(function (r) {
            return h('li', { key: r.title },
              h('span', { className: 'ng-tour-rowicon', style: { color: tone(r.tone || 'gold').text } }, h(Icon, { name: r.icon || 'clock', size: 18 })),
              h('span', { className: 'ng-tour-rowtext' }, h('span', { className: 'body ng-strong' }, r.title), h('span', { className: 'meta ng-muted ng-num' }, r.sub)));
          })))
      ];
    }
    function ayri() {
      var x = d.ai || {}, done = ai === 'done';
      var said = [];
      if (a.sleepFeel != null) said.push('Schlaf: ' + TOUR_WORDS.sleep[a.sleepFeel]);
      if (a.fit != null) said.push('Körper: ' + TOUR_WORDS.fit[a.fit]);
      if (a.mood != null) said.push('Stimmung: ' + TOUR_WORDS.mood[a.mood]);
      if (a.tension != null && a.tension > 0) said.push('Anspannung: ' + TOUR_WORDS.tension[a.tension]);
      (a.sore || []).forEach(function (t) { if (t !== 'Keiner') said.push('Muskelkater: ' + t); });
      (a.sleepNotes || []).concat(a.yesterday || []).forEach(function (t) { said.push(t); });
      return [
        h('div', { key: 'o', className: 'ng-tour-ai-head' }, h(AiOrb, { size: 40, className: done ? '' : 'ng-chat-orb is-busy' }), h(Eyebrow, { tone: 'gold' }, 'AYRIAI · DEINE EINSCHÄTZUNG')),
        done ? h(SayLine, { key: 's', text: x.title || 'Dein Tag kann kommen.', accent: x.accent, tone: 'gold' })
          : h(SayLine, { key: 'w', text: 'Ich schaue mir alles an.', accent: 'alles', tone: 'gold' }),
        done ? h('section', { key: 'c', className: 'ng-material ng-tour-card ng-tour-ai' },
          h('p', { className: 'body ng-body' }, x.text),
          h('ul', { className: 'ng-tour-rows' }, (x.points || []).map(function (r) {
            return h('li', { key: r.text }, h('span', { className: 'ng-tour-rowicon', style: { color: tone(r.tone || 'gold').text } }, h(Icon, { name: r.icon || 'check', size: 18 })), h('span', { className: 'ng-tour-rowtext' }, h('span', { className: 'body' }, r.text)));
          }))) : h('div', { key: 'p', className: 'ng-material ng-tour-card ng-tour-wait', 'aria-label': 'AyriAI schreibt' }, h('i'), h('i'), h('i')),
        done && said.length ? h('div', { key: 'a', className: 'ng-tour-said' },
          h('span', { className: 'meta ng-muted' }, 'Das ist eingeflossen'),
          h('div', { className: 'ng-tchips is-wrap' }, said.map(function (t) { return h('span', { key: t, className: 'ng-tchip callout is-quiet' }, t); }),
            h('button', { type: 'button', className: 'ng-tchip callout is-gold', onClick: function () { go(0); } }, 'Ändern'))) : null
      ];
    }
    var page = key === 'nacht' ? nacht() : key === 'koerper' ? koerper() : key === 'kopf' ? kopf() : key === 'gestern' ? gestern() : key === 'heute' ? heute() : ayri();

    return h('div', { className: cx('ng-trwin ng-tour', closing[0] && 'is-closing', p.className), role: 'dialog', 'aria-modal': 'true', 'aria-label': 'Morgen-Tour' },
      h(Plasma, { tone: tn, intensity: 0.7, interactive: false, className: 'ng-tour-plasma' }),
      h('div', { className: 'ng-tour-top' },
        st.i > 0 ? h(GlassButton, { label: 'Zurück', icon: 'back', size: 44, onPress: function () { go(st.i - 1); } }) : h('span', { className: 'ng-tour-gap' }),
        h('div', { className: 'ng-tour-segs', role: 'img', 'aria-label': 'Blick ' + (st.i + 1) + ' von ' + chapters.length },
          chapters.map(function (c, i) { return h('i', { key: c, className: cx(i < st.i && 'is-past', i === st.i && 'is-now'), style: i === st.i ? { background: tone(tn).text } : null }); })),
        h(GlassButton, { label: 'Morgen-Tour schließen', icon: 'close', size: 44, onPress: function () { if (p.onClose) p.onClose(false, a, null); } })),
      h('div', { ref: body, className: 'ng-tour-body', style: { '--dir': st.dir } },
        h('div', { key: key + st.seq, className: 'ng-tour-page' }, page)),
      h('div', { className: 'ng-tour-foot' },
        last ? h('button', { type: 'button', className: 'ng-glass ng-spring ng-tour-ask callout', disabled: ai !== 'done', onClick: function () { finish(true); } }, h(AiOrb, { size: 20 }), 'Nachfragen') : null,
        h('button', { type: 'button', className: 'ng-goldbtn is-big', disabled: last && ai !== 'done', onClick: function () { if (last) finish(false); else go(st.i + 1); } },
          last ? 'In den Tag' : 'Weiter', last ? null : h(Icon, { name: 'arrow', size: 18, strokeWidth: 2.4 }))));
  }

  /* Mitteilungs-Kapsel im Kopf eines Tabs (Platz neben dem Titel): Symbol, Titel, kurze zweite Zeile */
  function HeadNote(p) {
    return h('button', { type: 'button', className: cx('ng-glass ng-trnote ng-press', p.className), onClick: p.onPress, 'aria-label': 'Mitteilung: ' + p.title + (p.sub ? ', ' + p.sub : '') },
      h('span', { className: 'ng-trnote-icon', style: { color: tone(p.tone || 'gold').text, background: 'color-mix(in srgb, ' + tone(p.tone || 'gold').solid + ' 24%, transparent)' } }, h(Icon, { name: p.icon || 'bell', size: 15 }), p.dot === false ? null : h('span', { className: 'ng-trnote-dot', 'aria-hidden': 'true' })),
      h('span', { className: 'ng-trnote-text' },
        h('span', { className: 'ng-trnote-title' }, p.title),
        p.sub ? h('span', { className: 'ng-trnote-sub ng-num' }, p.sub) : null));
  }

  /* ========== Einstellungen ========== */

  /* Zeile einer Einstellungs-Karte: Symbol im Ton, Titel, optional zweite Zeile; rechts Wert mit Pfeil, Schalter oder eigener Inhalt */
  function SetRow(p) {
    var t = tone(p.tone || 'gold'), nav = !!p.onPress && !p.toggle && !p.children;
    var inner = [
      p.icon || p.orb ? h('span', { key: 'i', className: 'ng-pref-icon', style: p.orb ? null : { color: p.danger ? 'var(--alert-light)' : t.text, background: 'color-mix(in srgb, ' + (p.danger ? 'var(--alert)' : t.solid) + ' 20%, transparent)' } }, p.orb ? h(AiOrb, { size: 30 }) : h(Icon, { name: p.icon, size: 17 })) : null,
      h('span', { key: 't', className: 'ng-pref-text' },
        h('span', { className: 'body ng-strong', style: p.danger ? { color: 'var(--alert-light)' } : null }, p.title),
        p.sub ? h('span', { className: 'meta ng-muted' }, p.sub) : null),
      p.value != null ? h('span', { key: 'v', className: cx('callout ng-pref-value ng-num', p.good && 'is-good') }, p.value) : null,
      p.toggle ? h(Toggle, { key: 'g', label: p.title, on: !!p.toggle.on, onChange: function (on) { vibrate(5); p.toggle.onChange(on); } }) : null,
      p.children ? h('span', { key: 'c', className: 'ng-pref-ctrl' }, p.children) : null,
      nav ? h(Icon, { key: 'ch', name: 'chevron', size: 15, className: 'ng-pref-chev' }) : null
    ];
    return nav ? h('button', { type: 'button', className: cx('ng-pref-row ng-press', p.className), onClick: p.onPress }, inner)
      : h('div', { className: cx('ng-pref-row', p.className) }, inner);
  }
  /* Karte mit Zeilen, darüber optional eine kleine Überschrift, darunter optional eine Erklärung */
  function SetGroup(p) {
    return h('section', { className: cx('ng-pref-group', p.className), 'aria-label': p.title },
      p.title ? h('h3', { className: 'meta ng-pref-grouptitle' }, p.title) : null,
      h('div', { className: 'ng-material ng-pref-card' }, p.children),
      p.footnote ? h('p', { className: 'meta ng-muted ng-pref-foot' }, p.footnote) : null);
  }

  var SET_DEFAULTS = {
    workouts: 4, steps: 10000, weight: 78.5, kcal: 2650, goalsActive: 1, goalsReached: 2,
    wakeAuto: true, wake: '7:00', sleepNeed: 490,
    tourAuto: true, gratitude: false, weekend: false, pause: null,
    detect: true, screenOn: true, maxHr: 191,
    nLeave: true, nEvening: true, nWeek: false, sounds: true, haptics: true,
    calendar: true, titles: false, focus: true, gemini: true, claude: false,
    google: true, apple: true
  };
  function setNum(n) { return String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, '.'); }
  function setHm(min) { return Math.floor(min / 60) + ':' + ('0' + (min % 60)).slice(-2) + ' h'; }

  /* Einstellungen: Fenster über dem Tab. Startseite = Profil, Pause und acht Bereiche mit Kurzfassung;
     jeder Bereich ist eine eigene Seite, die von rechts hereingleitet. Jede Änderung gilt sofort (onChange). */
  function Settings(p) {
    var V = useState(assign({}, SET_DEFAULTS, p.values || {})), v = V[0];
    var Nv = useState({ page: null, dir: 1, seq: 0 }), nv = Nv[0];
    var mounted = useState(!!p.open), closing = useState(false), body = useRef(null);
    var prof = p.profile || {};
    useEffect(function () {
      if (p.open) { mounted[1](true); closing[1](false); Nv[1]({ page: p.focus || null, dir: 1, seq: 0 }); }
      else if (mounted[0]) { closing[1](true); var t = setTimeout(function () { mounted[1](false); }, 500); return function () { clearTimeout(t); }; }
      return undefined;
    }, [p.open]);
    useEffect(function () { if (body.current) body.current.scrollTop = 0; }, [nv.seq]);
    if (!mounted[0]) return null;
    function set(k, val) { var nx = assign({}, v); nx[k] = val; V[1](nx); if (p.onChange) p.onChange(k, val, nx); }
    function tg(k) { return { on: v[k], onChange: function (on) { set(k, on); } }; }
    function go(page) { vibrate(5); Nv[1]({ page: page, dir: page ? 1 : -1, seq: nv.seq + 1 }); }
    function act(k) { if (p.onAction) p.onAction(k); }
    function step(k, d, lo, hi) { return function (dir) { set(k, Math.max(lo, Math.min(hi, Math.round((v[k] + dir * d) * 10) / 10))); }; }
    function stepper(k, d, lo, hi, text) { return h(Stepper, { compact: true, label: text, value: v[k], min: lo, max: hi, onStep: step(k, d, lo, hi) }, h('span', { className: 'callout ng-strong ng-num ng-pref-stepval' }, text)); }

    var PAGES = {
      ziele: { title: 'Ziele', tone: 'copper', icon: 'flag', sum: v.workouts + '× Training · ' + setNum(v.steps) + ' Schritte' },
      schlaf: { title: 'Schlaf', tone: 'moon', icon: 'moon', sum: (v.wakeAuto ? 'Wecker automatisch' : 'Wecker ' + v.wake) + ' · Bedarf ' + setHm(v.sleepNeed) },
      tag: { title: 'Tag und Abläufe', tone: 'dawn', icon: 'sunrise', sum: v.tourAuto ? 'Morgen-Tour automatisch' : 'Morgen-Tour von Hand' },
      training: { title: 'Training', tone: 'copper', icon: 'run', sum: (v.detect ? 'Erkennung an' : 'Erkennung aus') + ' · Maximalpuls ' + v.maxHr },
      mitteilungen: { title: 'Mitteilungen', tone: 'gold', icon: 'bell', sum: [v.nLeave, v.nEvening, v.nWeek].filter(Boolean).length + ' von 3 an' + (v.sounds ? ' · Töne' : '') + (v.haptics ? ' · Haptik' : '') },
      ayri: { title: 'AyriAI und Kalender', tone: 'gold', orb: true, sum: (v.calendar ? 'Kalender verbunden' : 'Kalender getrennt') + ' · Titel ' + (v.titles ? 'sichtbar' : 'verborgen') },
      daten: { title: 'Datenquellen', tone: 'jade', icon: 'heart', sum: [v.google ? 'Google Health' : null, v.apple ? 'Apple Health' : null].filter(Boolean).join(' · ') || 'nichts verbunden' },
      hilfe: { title: 'Hilfe und Info', tone: 'moon', icon: 'info', sum: 'App-Tour · Version ' + (p.version || '3.2') }
    };
    function root() {
      return [
        h('button', { key: 'p', type: 'button', className: 'ng-material ng-press ng-pref-profile', onClick: function () { act('profil'); } },
          h('span', { className: 'ng-pref-avatar' }, prof.initials || 'AS'),
          h('span', { className: 'ng-pref-text' }, h('span', { className: 'title ng-pref-name' }, prof.name || 'Aaron'), h('span', { className: 'meta ng-muted' }, prof.sub || 'Profil und Körperdaten')),
          h(Icon, { name: 'chevron', size: 15, className: 'ng-pref-chev' })),
        h(SetGroup, { key: 'a' },
          h(SetRow, { icon: 'pause', tone: 'moon', title: v.pause ? 'Pause läuft' : 'Pause einlegen', sub: v.pause ? 'bis ' + v.pause : 'Ziele und Erinnerungen ruhen, gemessen wird weiter', onPress: function () { act('pause'); } })),
        h(SetGroup, { key: 'b' }, ['ziele', 'schlaf', 'tag', 'training'].map(function (k) { var g = PAGES[k]; return h(SetRow, { key: k, icon: g.icon, tone: g.tone, title: g.title, sub: g.sum, onPress: function () { go(k); } }); })),
        h(SetGroup, { key: 'c' }, ['mitteilungen', 'ayri', 'daten', 'hilfe'].map(function (k) { var g = PAGES[k]; return h(SetRow, { key: k, icon: g.icon, orb: g.orb, tone: g.tone, title: g.title, sub: g.sum, onPress: function () { go(k); } }); }))
      ];
    }
    function page(k) {
      if (k === 'ziele') return [
        h(SetGroup, { key: 'a', title: 'Jede Woche, jeden Tag' },
          h(SetRow, { icon: 'training', tone: 'copper', title: 'Training pro Woche' }, stepper('workouts', 1, 1, 7, v.workouts + '×')),
          h(SetRow, { icon: 'walk', tone: 'copper', title: 'Schritte am Tag' }, stepper('steps', 500, 2000, 30000, setNum(v.steps))),
          h(SetRow, { icon: 'scale', tone: 'leaf', title: 'Zielgewicht' }, stepper('weight', 0.5, 40, 160, String(v.weight.toFixed(1)).replace('.', ',') + ' kg'))),
        h(SetGroup, { key: 'b', footnote: 'Dein Kalorienziel berechnet sich aus Grundumsatz, Alltag, Training und Tempo. Ändern kannst du es unter Ernährung.' },
          h(SetRow, { icon: 'apple', tone: 'leaf', title: 'Kalorien am Tag', value: setNum(v.kcal) + ' kcal', onPress: function () { act('ernaehrung'); } })),
        h(SetGroup, { key: 'c', title: 'Trainingsziele', footnote: 'Ziele mit Datum: AyriAI plant jede Woche darauf hin.' },
          h(SetRow, { icon: 'flag', tone: 'copper', title: 'Ziele und Archiv', value: v.goalsActive + ' aktiv · ' + v.goalsReached + ' erreicht', onPress: function () { act('trainingsziele'); } }))
      ];
      if (k === 'schlaf') return [
        h(SetGroup, { key: 'a', title: 'Weckzeit', footnote: 'Wirkt auf Bettzeit, den Abend im Tab „Tag“ und den Wecker.' },
          h(SetRow, { icon: 'alarm', tone: 'moon', title: 'Automatisch', sub: 'Typische Aufwachzeit der letzten Nächte: ' + v.wake, toggle: tg('wakeAuto') }),
          v.wakeAuto ? null : h(SetRow, { icon: 'clock', tone: 'moon', title: 'Feste Weckzeit', value: v.wake, onPress: function () { act('weckzeit'); } })),
        h(SetGroup, { key: 'b', title: 'Bedarf', footnote: 'So viel Schlaf brauchst du ohne Training. Belastung und Schlafschuld kommen jede Nacht dazu.' },
          h(SetRow, { icon: 'bed', tone: 'moon', title: 'Grundbedarf' }, stepper('sleepNeed', 5, 360, 600, setHm(v.sleepNeed))))
      ];
      if (k === 'tag') return [
        h(SetGroup, { key: 'a', title: 'Morgen', footnote: 'Aus: Die App startet direkt. Die Morgen-Tour bleibt über die Mitteilung neben „Heute“ erreichbar.' },
          h(SetRow, { icon: 'sunrise', tone: 'dawn', title: 'Morgen-Tour automatisch', toggle: tg('tourAuto') })),
        h(SetGroup, { key: 'b', title: 'Abend', footnote: 'An: „Tag abschließen“ fragt zusätzlich, wofür du dankbar bist.' },
          h(SetRow, { icon: 'heart', tone: 'moon', title: 'Dankbarkeit abfragen', toggle: tg('gratitude') })),
        h(SetGroup, { key: 'c', title: 'Wochenende', footnote: 'Samstag und Sonntag ohne Wecker-Vorschlag und ohne Erinnerungen am Morgen.' },
          h(SetRow, { icon: 'sun', tone: 'gold', title: 'Wochenend-Modus', toggle: tg('weekend') }))
      ];
      if (k === 'training') return [
        h(SetGroup, { key: 'a', footnote: 'Die Erkennung fragt nach, wenn es nach Training aussieht, und trägt es auf Wunsch nach.' },
          h(SetRow, { icon: 'bolt', tone: 'copper', title: 'Trainingserkennung', toggle: tg('detect') }),
          h(SetRow, { icon: 'lock', tone: 'copper', title: 'Bildschirm an beim Training', toggle: tg('screenOn') })),
        h(SetGroup, { key: 'b', title: 'Puls', footnote: 'Aus dem Maximalpuls berechnen sich deine fünf Zonen. Geschätzt aus deinen härtesten Einheiten; ändere ihn nur, wenn du ihn gemessen hast.' },
          h(SetRow, { icon: 'heart', tone: 'copper', title: 'Maximalpuls' }, stepper('maxHr', 1, 140, 220, v.maxHr + ' bpm')))
      ];
      if (k === 'mitteilungen') return [
        h(SetGroup, { key: 'a', title: 'Erinnern' },
          h(SetRow, { icon: 'bag', tone: 'dawn', title: 'Losgehen', sub: 'rechtzeitig vor dem ersten Termin', toggle: tg('nLeave') }),
          h(SetRow, { icon: 'moon', tone: 'moon', title: 'Abend', sub: 'wenn es Zeit wird, den Tag abzuschließen', toggle: tg('nEvening') }),
          h(SetRow, { icon: 'kalender', tone: 'gold', title: 'Wochenplanung', sub: 'sonntags am Abend', toggle: tg('nWeek') })),
        h(SetGroup, { key: 'b', title: 'In der App' },
          h(SetRow, { icon: 'bell', tone: 'gold', title: 'Töne', toggle: tg('sounds') }),
          h(SetRow, { icon: 'bolt', tone: 'gold', title: 'Haptik', toggle: tg('haptics') }))
      ];
      if (k === 'ayri') return [
        h(SetGroup, { key: 'a', title: 'Kalender', footnote: 'Titel aus: AyriAI sieht nur, wann du belegt bist, nicht, was du vorhast.' },
          h(SetRow, { icon: 'kalender', tone: 'gold', title: 'Kalender', value: v.calendar ? 'Verbunden' : 'Verbinden', good: v.calendar, onPress: function () { set('calendar', !v.calendar); } }),
          h(SetRow, { icon: 'lock', tone: 'gold', title: 'Termintitel an AyriAI senden', toggle: tg('titles') }),
          h(SetRow, { icon: 'plus', tone: 'gold', title: 'Fokuszeiten eintragen', sub: 'als Termine in deinen Kalender', toggle: tg('focus') })),
        h(SetGroup, { key: 'b', title: 'Schlüssel', footnote: 'AyriAI nutzt Gemini. Antwortet Gemini nicht, springt Claude ein, falls hinterlegt. Schlüssel liegen nur im Schlüsselbund dieses Geräts.' },
          h(SetRow, { icon: 'star', tone: 'gold', title: 'Gemini', value: v.gemini ? 'Hinterlegt' : 'Hinterlegen', good: v.gemini, onPress: function () { act('gemini'); } }),
          h(SetRow, { icon: 'star-fill', tone: 'gold', title: 'Claude als Ersatz', value: v.claude ? 'Hinterlegt' : 'Optional', good: v.claude, onPress: function () { act('claude'); } }))
      ];
      if (k === 'daten') return [
        h(SetGroup, { key: 'a', footnote: 'Google Health (Fitbit- oder Wear-OS-Uhr) liefert Schlaf, Puls, Vitalwerte und Workouts. Gegessene Kalorien und Wasser kommen aus Apple Health. Gesundheitsdaten bleiben auf deinem Gerät.' },
          h(SetRow, { icon: 'heart', tone: 'jade', title: 'Google Health', value: v.google ? 'Verbunden' : 'Verbinden', good: v.google, onPress: function () { set('google', !v.google); } }),
          h(SetRow, { icon: 'apple', tone: 'jade', title: 'Apple Health', value: v.apple ? 'Verbunden' : 'In iOS erlauben', good: v.apple, onPress: function () { set('apple', !v.apple); } }))
      ];
      return [
        h(SetGroup, { key: 'a', footnote: 'Die App-Tour zeigt dir in einer Minute die wichtigsten Bereiche.' },
          h(SetRow, { icon: 'play', tone: 'gold', title: 'App-Tour ansehen', onPress: function () { act('tour'); } }),
          h(SetRow, { icon: 'info', tone: 'moon', title: 'Tipps und Erklärungen', onPress: function () { act('tipps'); } })),
        h(SetGroup, { key: 'b', title: 'Über Vela Health', footnote: 'Erholung, Schlaf, Belastung und dein Tag, mit AyriAI als Coach. An AyriAI gehen nur kompakte Kennzahlen. Markenprodukte und Barcodes: Open Food Facts (ODbL).' },
          h(SetRow, { icon: 'heute', tone: 'gold', title: 'Version', value: p.version || '3.2' }))
      ];
    }
    var pg = nv.page ? PAGES[nv.page] : null;
    return h('div', { className: cx('ng-trwin ng-tour ng-prefs', closing[0] && 'is-closing', p.className), role: 'dialog', 'aria-modal': 'true', 'aria-label': 'Einstellungen' },
      h(Plasma, { tone: pg ? pg.tone : 'gold', intensity: 0.5, speed: 0.6, interactive: false, className: 'ng-tour-plasma' }),
      h('div', { className: 'ng-tour-top ng-pref-top' },
        pg ? h(GlassButton, { label: 'Zurück zu Einstellungen', icon: 'back', size: 44, onPress: function () { go(null); } }) : h('span', { className: 'ng-tour-gap' }),
        h('span', null),
        h(GlassButton, { label: 'Einstellungen schließen', icon: 'close', size: 44, onPress: p.onClose })),
      h('div', { ref: body, className: 'ng-tour-body ng-pref-body', style: { '--dir': nv.dir } },
        h('div', { key: (nv.page || 'root') + nv.seq, className: 'ng-tour-page' },
          h('header', { className: 'ng-pref-head' },
            pg ? h(Eyebrow, { tone: pg.tone }, 'EINSTELLUNGEN') : null,
            h('h1', { className: 'title-large' }, pg ? pg.title : 'Einstellungen')),
          nv.page ? page(nv.page) : root())));
  }

  /* ========== Training: Grundlagen ========== */
  var TYPE_META = {
    strength: { label: 'Kraft', icon: 'training', group: 'Kraft' },
    run: { label: 'Laufen', icon: 'run', group: 'Cardio' },
    bike: { label: 'Radfahren', icon: 'bike', group: 'Cardio' },
    walk: { label: 'Gehen', icon: 'walk', group: 'Cardio' },
    swim: { label: 'Schwimmen', icon: 'swim', group: 'Cardio' },
    hiit: { label: 'HIIT', icon: 'bolt', group: 'Cardio' },
    mobility: { label: 'Mobility', icon: 'lotus', group: 'Mobility' },
    other: { label: 'Sonstiges', icon: 'dots', group: 'Cardio' }
  };
  var HR_ZONE_NAMES = ['Regeneration', 'Grundlage', 'Aerob', 'Schwelle', 'Maximal'];
  function fmtSec(s) {
    s = Math.max(0, Math.round(s || 0));
    var hh = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), x = s % 60;
    return (hh ? hh + ':' + ('0' + m).slice(-2) : m) + ':' + ('0' + x).slice(-2);
  }
  function fmtPace(sec) { return sec && isFinite(sec) && sec < 3600 ? fmtSec(sec) : '–:––'; }
  function hrZoneOf(bpm, maxHr) { var r = (bpm || 0) / (maxHr || 187); return r < 0.5 ? 0 : (r < 0.6 ? 1 : (r < 0.7 ? 2 : (r < 0.8 ? 3 : (r < 0.9 ? 4 : 5)))); }
  function recoveryLine(rec) {
    if (rec == null) return null;
    if (rec >= 67) return { tone: 'jade', text: 'Erholung hoch, die Intensität passt.' };
    if (rec >= 34) return { tone: 'gold', text: 'Erholung mittel, hör auf deinen Körper.' };
    return { tone: 'copper', text: 'Erholung niedrig, heute lieber locker.' };
  }
  /* Einheiten und × kleben an ihrer Zahl; Zeilen mit Mittelpunkt brechen nur zwischen den Teilen um */
  function nb(s) { return String(s == null ? '' : s).replace(/ × /g, '\u00a0×\u00a0').replace(/(\d) (km|m|min|kg|bpm|h|s|Wdh\.)(?=$|[\s·,.])/g, '$1\u00a0$2').replace(/ \/km/g, '\u00a0/km'); }
  function Dots(p) {
    var parts = (p.parts || []).filter(function (x) { return x != null && x !== ''; }), out = [];
    parts.forEach(function (x, i) { if (i) out.push(' '); out.push(h('span', { key: i, className: 'ng-dots-i' }, i ? '· ' : '', typeof x === 'string' ? nb(x) : x)); });
    return h(p.as || 'span', { className: cx('ng-dots', p.className) }, out);
  }
  /* Detailseite im Zoom: die ersten Blöcke bauen sich nach dem Ankommen gestaffelt auf (ZoomTransition liest .ng-zoom-in) */
  function markZoomIn(el) {
    if (!el) return;
    var col = el.querySelector('.ng-win-col');
    if (!col) return;
    var kids = col.children, n = 0;
    for (var i = 0; i < kids.length && n < 7; i++) {
      var k = kids[i];
      if (k.classList.contains('ng-dock') || k.getAttribute('role') === 'dialog') continue;
      k.classList.add('ng-zoom-in'); n++;
    }
  }
  /* Zahl zählt beim Ankommen hoch (nur nach einer Handlung, nie beim Scrollen) */
  function useCountUp(target, ms) {
    var num = typeof target === 'number' && isFinite(target);
    var st = useState(num && !prefersReduced() ? 0 : target);
    useEffect(function () {
      if (!num || prefersReduced()) { st[1](target); return undefined; }
      var raf = 0, t0 = 0, dur = ms || 900;
      function fr(now) { if (!t0) t0 = now; var q = Math.min(1, (now - t0) / dur); st[1](target * easeOut3(q)); if (q < 1) raf = requestAnimationFrame(fr); }
      raf = requestAnimationFrame(fr);
      return function () { cancelAnimationFrame(raf); };
    }, [target]);
    return st[0];
  }
  function vibrate(pattern) { try { if (navigator.vibrate && (!navigator.userActivation || navigator.userActivation.hasBeenActive)) navigator.vibrate(pattern); } catch (e) { } }

  function TypeIcon(p) {
    var m = TYPE_META[p.type] || TYPE_META.other;
    return h('span', { className: cx('ng-tr-type', p.className), style: p.style, 'aria-hidden': 'true' }, h(Icon, { name: m.icon, size: p.size || 20 }));
  }

  /* Segmente: eine Wahl aus wenigen, Linse gleitet wie in der Tab-Leiste */
  function Segmented(p) {
    var opts = (p.options || []).map(function (o) { return typeof o === 'string' ? { value: o, label: o } : o; });
    var idx = 0;
    opts.forEach(function (o, i) { if (o.value === p.value) idx = i; });
    var n = opts.length || 1;
    return h('div', { className: cx('ng-tseg', p.small && 'is-small', p.className), role: 'radiogroup', 'aria-label': p.label, style: assign({ gridTemplateColumns: 'repeat(' + n + ', minmax(0, 1fr))' }, p.style) },
      h('span', { className: 'ng-seg-lens', 'aria-hidden': 'true', style: { width: 'calc((100% - 6px) / ' + n + ')', transform: 'translateX(' + (idx * 100) + '%)' } }),
      opts.map(function (o, i) {
        return h('button', { key: o.value, type: 'button', role: 'radio', 'aria-checked': i === idx ? 'true' : 'false', className: cx('ng-seg-btn', i === idx && 'is-on'), onClick: function () { if (p.onChange) p.onChange(o.value); } }, o.label);
      }));
  }

  /* Chips: Auswahl aus vielen, waagerecht scrollbar */
  function ChipRow(p) {
    var opts = (p.options || []).map(function (o) { return typeof o === 'string' ? { value: o, label: o } : o; });
    return h('div', { className: cx('ng-tchips', p.wrap && 'is-wrap', p.className), role: p.multi ? 'group' : 'radiogroup', 'aria-label': p.label, style: p.style },
      opts.map(function (o) {
        var on = p.multi ? (p.value || []).indexOf(o.value) >= 0 : o.value === p.value;
        return h('button', {
          key: o.value, type: 'button', role: p.multi ? 'checkbox' : 'radio', 'aria-checked': on ? 'true' : 'false', disabled: o.disabled,
          className: cx('ng-tchip callout', on && 'is-on'), onClick: function () { if (p.onChange) p.onChange(o.value); }
        }, o.icon ? h(Icon, { name: o.icon, size: 16 }) : null, o.label);
      }));
  }

  /* Stepper: − Wert +, Halten wiederholt */
  function Stepper(p) {
    var t = useRef(0), iv = useRef(0), org = useRef(null);
    function stop() { clearTimeout(t.current); clearInterval(iv.current); }
    useEffect(function () { return stop; }, []);
    function bind(dir) {
      return {
        onPointerDown: function (e) {
          e.preventDefault();
          try { e.currentTarget.setPointerCapture(e.pointerId); } catch (x) { }
          org.current = [e.clientX, e.clientY];
          p.onStep(dir);
          stop();
          t.current = setTimeout(function () { iv.current = setInterval(function () { p.onStep(dir); }, 90); }, 420);
        },
        onPointerMove: function (e) { var o = org.current; if (o && Math.hypot(e.clientX - o[0], e.clientY - o[1]) > 36) { org.current = null; stop(); } },
        onPointerUp: function () { org.current = null; stop(); }, onPointerCancel: function () { org.current = null; stop(); },
        onKeyDown: function (e) { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); p.onStep(dir); } }
      };
    }
    return h('div', { className: cx('ng-stepper', p.compact && 'is-compact', p.className), style: p.style, role: 'group', 'aria-label': p.label },
      h('button', assign({ type: 'button', className: 'ng-round ng-spring-btn', 'aria-label': (p.label || 'Wert') + ' verringern', disabled: p.min != null && p.value <= p.min }, bind(-1)), h(Icon, { name: 'minus', size: p.compact ? 16 : 18, strokeWidth: 2.2 })),
      h('div', { className: 'ng-stepper-val', 'aria-live': 'polite' }, p.children),
      h('button', assign({ type: 'button', className: 'ng-round ng-spring-btn', 'aria-label': (p.label || 'Wert') + ' erhöhen', disabled: p.max != null && p.value >= p.max }, bind(1)), h(Icon, { name: 'plus', size: p.compact ? 16 : 18, strokeWidth: 2.2 })));
  }

  function Toggle(p) {
    return h('button', { type: 'button', role: 'switch', 'aria-checked': p.on ? 'true' : 'false', 'aria-label': p.label, className: cx('ng-toggle', p.on && 'is-on', p.className), onClick: function () { if (p.onChange) p.onChange(!p.on); }, disabled: p.disabled },
      h('span', { className: 'ng-toggle-knob' }));
  }

  /* Zeile mit Text links und Steuerung rechts */
  function OptionRow(p) {
    return h('div', { className: cx('ng-optrow', p.className) },
      h('div', { className: 'ng-optrow-text' }, h('span', { className: 'ng-vital-label' }, p.label), p.sub ? h('span', { className: 'meta ng-muted' }, p.sub) : null),
      p.children);
  }

  /* Halten zum Beenden: Ring füllt sich in 800 ms, steigende Haptik, dann rigid */
  function HoldButton(p) {
    var ms = p.ms || 800;
    var st = useState(false), holding = st[0];
    var t = useRef(0), iv = useRef(0), org = useRef(null);
    function stop() { clearTimeout(t.current); clearInterval(iv.current); st[1](false); }
    useEffect(function () { return function () { clearTimeout(t.current); clearInterval(iv.current); }; }, []);
    var size = p.size || 64, R = size / 2 + 5, C = 2 * Math.PI * R;
    return h('div', { className: cx('ng-hold', p.className), style: p.style },
      h('button', {
        type: 'button', className: cx('ng-glass ng-glass-btn ng-hold-btn', holding && 'is-holding'), style: { width: size, height: size }, 'aria-label': p.ariaLabel || (p.label || 'Halten') + ', zum Beenden gedrückt halten',
        onPointerDown: function (e) {
          e.preventDefault(); st[1](true); vibrate(10);
          /* Finger darf etwas wandern, auch wenn sich darunter etwas neu zeichnet; erst 36 px vom Start bricht ab. */
          try { e.currentTarget.setPointerCapture(e.pointerId); } catch (x) { }
          org.current = [e.clientX, e.clientY];
          var n = 0; iv.current = setInterval(function () { n++; vibrate(6 + n * 4); }, 200);
          t.current = setTimeout(function () { clearInterval(iv.current); st[1](false); vibrate(40); if (p.onHold) p.onHold(); }, ms);
        },
        onPointerMove: function (e) { var o = org.current; if (o && Math.hypot(e.clientX - o[0], e.clientY - o[1]) > 36) { org.current = null; stop(); } },
        onPointerUp: function () { org.current = null; stop(); }, onPointerCancel: function () { org.current = null; stop(); },
        onKeyDown: function (e) { if (e.key === 'Enter' && p.onHold) p.onHold(); }
      },
        h('svg', { className: 'ng-hold-ring', width: R * 2 + 6, height: R * 2 + 6, viewBox: '0 0 ' + (R * 2 + 6) + ' ' + (R * 2 + 6), 'aria-hidden': 'true' },
          h('circle', { cx: R + 3, cy: R + 3, r: R, fill: 'none', stroke: 'var(--fill-strong)', strokeWidth: 3 }),
          h('circle', { cx: R + 3, cy: R + 3, r: R, fill: 'none', stroke: 'var(--gold)', strokeWidth: 3, strokeLinecap: 'round', transform: 'rotate(-90 ' + (R + 3) + ' ' + (R + 3) + ')', style: { strokeDasharray: C, strokeDashoffset: holding ? 0 : C, transition: holding ? 'stroke-dashoffset ' + ms + 'ms cubic-bezier(.5, 0, .9, .6)' : 'stroke-dashoffset 260ms var(--ease-luxe)' } })),
        h(Icon, { name: p.icon || 'stop', size: Math.round(size * 0.36) })),
      p.label ? h('span', { className: 'ng-hold-label meta' }, holding ? 'Halten …' : p.label) : null);
  }

  /* Puls- und GPS-Status */
  var SENSOR_TEXT = {
    hr: { connected: 'Puls verbunden', connecting: 'Puls verbindet …', lost: 'Puls getrennt – verbinde neu …', none: 'Puls nicht verbunden' },
    gps: { ready: 'GPS bereit', weak: 'GPS schwach', searching: 'GPS sucht …', off: 'Standort aus' }
  };
  function SensorPill(p) {
    var ok = p.state === 'connected' || p.state === 'ready';
    var warn = p.state === 'lost' || p.state === 'weak' || p.state === 'connecting' || p.state === 'searching';
    var text = (SENSOR_TEXT[p.kind] || {})[p.state] || '';
    if (p.kind === 'hr' && p.state === 'connected' && p.value) text += ' · ' + p.value;
    if (p.kind === 'gps' && p.state === 'ready' && p.value) text += ' · ±' + p.value + ' m';
    return h(p.onPress ? 'button' : 'span', { type: p.onPress ? 'button' : undefined, className: cx('ng-sensor callout', p.className), onClick: p.onPress, style: p.style },
      h('span', { className: cx('ng-sensor-dot', ok && p.kind === 'hr' && 'is-beat', warn && 'is-warn', !ok && !warn && 'is-off') }),
      text);
  }

  /* Workout-Zeile */
  function WorkoutRow(p) {
    var w = p.workout || {};
    return h(p.onPress ? 'button' : 'div', { type: p.onPress ? 'button' : undefined, className: cx('ng-wrow', p.isNew && 'is-new', p.className), onClick: p.onPress ? function (e) { p.onPress(e, e.currentTarget); } : undefined, style: p.style },
      h(TypeIcon, { type: w.type }),
      h('span', { className: 'ng-wrow-text' },
        h('span', { className: 'ng-wrow-title' }, h('span', { 'data-zoom': w.id ? 'wt-' + w.id : undefined, 'data-zoom-mode': 'text' }, nb(w.title)), w.source === 'import' ? h('span', { className: 'ng-badge' }, 'Import') : null, w.pr ? h('span', { className: 'ng-badge is-gold' }, 'Bestwert') : null),
        h('span', { className: 'meta ng-muted ng-ellipsis' }, nb([w.when, w.meta].filter(Boolean).join(' · ')))),
      h('span', { className: 'ng-wrow-dur ng-num' }, w.duration),
      p.onPress ? h(Icon, { name: 'chevron', size: 16, className: 'ng-wrow-chev' }) : null);
  }

  /* Woche Mo–So */
  var WEEK_GLYPH = { done: 'check', missed: 'close' };
  function WeekStrip(p) {
    var days = p.days || [];
    var line = days.filter(function (d) { return d.title && d.state !== 'free'; }).map(function (d) {
      if (d.state === 'done') return d.d + ' ' + d.title + ' ✓';
      if (d.state === 'missed') return d.d + ' ' + d.title + ' verpasst';
      if (d.state === 'today') return 'heute ' + d.title;
      return d.d + ' ' + d.title;
    }).join(' · ');
    return h('div', { className: cx('ng-week', p.className), style: p.style },
      h('div', { className: 'ng-week-days', role: 'list', 'aria-label': 'Diese Woche' }, days.map(function (d, i) {
        var lab = { done: 'erledigt', missed: 'verpasst', planned: 'geplant', today: 'heute', free: 'frei' }[d.state] || '';
        return h('div', { key: i, className: cx('ng-week-day', 'is-' + d.state), role: 'listitem', 'aria-label': d.d + ', ' + lab + (d.title ? ', ' + d.title : '') + (d.key ? ', Ziel-Einheit' : '') },
          h('span', { className: 'ng-week-label meta' }, d.d),
          h('span', { className: 'ng-week-dot' }, WEEK_GLYPH[d.state] ? h(Icon, { name: WEEK_GLYPH[d.state], size: 14, strokeWidth: 2.4 }) : null),
          h('span', { className: 'ng-week-key', style: { opacity: d.key ? 1 : 0 } }));
      })),
      p.summary !== false && line ? h('p', { className: 'ng-week-line meta' }, line) : null);
  }

  /* Ziel: Phasenleiste */
  function PhaseBar(p) {
    var phases = p.phases || [], total = phases.reduce(function (a, x) { return a + x.weeks; }, 0) || 1;
    var week = p.week || 0, acc = 0;
    return h('div', { className: cx('ng-tphases', p.className), role: 'img', 'aria-label': 'Woche ' + week + ' von ' + total + ': ' + phases.map(function (x) { return x.name + ' ' + x.weeks + ' Wochen'; }).join(', ') },
      phases.map(function (x, i) {
        var from = acc; acc += x.weeks;
        var fill = week <= from ? 0 : (week >= acc ? 1 : (week - from - 0.5) / x.weeks);
        var cur = week > from && week <= acc;
        return h('span', { key: i, className: cx('ng-phase', cur && 'is-current'), style: { flexGrow: x.weeks } },
          h('span', { className: 'ng-phase-fill', style: { transform: 'scaleX(' + clamp01(fill).toFixed(3) + ')' } }));
      }));
  }

  function GoalCard(p) {
    var g = p.goal;
    if (!g) {
      return h('button', { type: 'button', className: cx('ng-goal-empty ng-press', p.className), onClick: p.onCreate },
        h('span', { className: 'ng-goal-plus' }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.2 })),
        h('span', { className: 'ng-col', style: { gap: 2 } },
          h('span', { className: 'ng-vital-label' }, 'Ziel setzen'),
          h('span', { className: 'meta ng-muted' }, 'Lauf-Event oder Kraft-Ziel – AyriAI plant bis dahin')));
    }
    var cd = g.days === 0 ? 'Heute' : 'in ' + g.days + (g.days === 1 ? ' Tag' : ' Tagen');
    return h('button', { type: 'button', className: cx('ng-material ng-goal ng-press', p.className), onClick: p.onPress, style: p.style },
      h('span', { className: 'ng-row-between' },
        h('span', { className: 'meta ng-soft' }, [g.event, g.date].filter(Boolean).join(' · ')),
        h('span', { className: 'meta ng-goal-cd' }, cd)),
      h('span', { className: 'title ng-goal-title', 'data-zoom': p.zoom ? 'title' : undefined, 'data-zoom-mode': p.zoom ? 'text' : undefined }, g.title),
      h(PhaseBar, { phases: g.phases, week: g.week }),
      h('span', { className: 'ng-row-between' },
        h('span', { className: 'meta ng-muted' }, g.paused ? 'Pausiert' : 'Woche ' + g.week + ' · ' + g.phase),
        g.forecast ? h('span', { className: 'meta ng-muted' }, (g.forecastLabel || 'Prognose') + ' ', h('span', { className: 'ng-num', style: { color: 'var(--ink)', fontWeight: 600 } }, g.forecast)) : null));
  }

  function DetectedBanner(p) {
    var d = p.item;
    if (!d) return null;
    return h('button', { type: 'button', className: cx('ng-material ng-detected ng-press', p.className), onClick: p.onPress, style: p.style },
      h(TypeIcon, { type: d.type || 'strength' }),
      h('span', { className: 'ng-wrow-text' },
        h('span', { className: 'ng-wrow-title' }, 'Training erkannt · ' + d.when, h('span', { className: 'ng-badge is-gold' }, 'Neu')),
        h('span', { className: 'meta ng-muted ng-ellipsis' }, [d.time, d.minutes + ' min', d.place, d.more ? '+' + d.more + ' weitere' : null].filter(Boolean).join(' · '))),
      h(Icon, { name: 'chevron', size: 16, className: 'ng-wrow-chev' }));
  }

  /* Heute-Karte: ein Zustand, eine Aktion */
  function TodayCard(p) {
    var t = p.today || {}, state = t.state || 'free';
    if (state === 'goal' || state === 'template' || state === 'free') return h(TodayStage, p);
    var rec = recoveryLine(p.recovery);
    var recRow = rec && state !== 'sick' && state !== 'done' ? h('p', { className: 'ng-today-rec meta' }, h('span', { className: 'ng-dot', style: { background: 'var(--' + rec.tone + ')' } }), rec.text) : null;
    var other = h('div', { className: 'ng-today-more' },
      t.swap ? h('button', { type: 'button', className: 'ng-textbtn callout', onClick: p.onSwap }, h(Icon, { name: 'swap', size: 15 }), 'Tauschen') : null,
      h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: p.onOther }, 'Anderes Training'));
    var body;
    if (state === 'running') {
      body = [
        h('span', { key: 'k', className: 'ng-today-kicker meta' }, h('span', { className: cx('ng-sensor-dot', t.paused ? 'is-off' : 'is-beat') }), t.paused ? 'Pausiert' : 'Läuft gerade'),
        h('h2', { key: 't', className: 'ng-today-title' }, t.title),
        h('button', { key: 'b', type: 'button', className: 'ng-goldbtn', onClick: p.onResume }, h(Icon, { name: 'play', size: 16 }), 'Fortsetzen', h('span', { className: 'ng-num ng-goldbtn-sub' }, t.elapsed))
      ];
    } else if (state === 'sick') {
      body = [
        h('span', { key: 'k', className: 'ng-today-kicker meta' }, 'Krank gemeldet'),
        h('h2', { key: 't', className: 'ng-today-title' }, 'Erholung geht vor'),
        h('p', { key: 'p', className: 'ng-today-text' }, 'Heute kein Training geplant – gute Besserung.'),
        h('div', { key: 'm', className: 'ng-today-more' }, h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: p.onOther }, 'Trotzdem trainieren'))
      ];
    } else if (state === 'done') {
      body = [
        h('span', { key: 'k', className: 'ng-today-kicker meta' }, h('span', { className: 'ng-today-check' }, h(Icon, { name: 'check', size: 12, strokeWidth: 2.6 })), 'Heute erledigt'),
        h('h2', { key: 't', className: 'ng-today-title' }, t.title),
        t.meta ? h('p', { key: 'p', className: 'ng-today-text ng-num' }, t.meta) : null,
        h('div', { key: 'm', className: 'ng-today-more' }, h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: p.onOther }, 'Noch etwas trainieren'))
      ];
    } else if (state === 'free-empty') {
      body = [
        h('span', { key: 'k', className: 'ng-today-kicker meta' }, 'Freier Tag'),
        h('h2', { key: 't', className: 'ng-today-title' }, 'Bereit für heute'),
        h('p', { key: 'p', className: 'ng-today-text' }, 'Kraft aus einer Vorlage oder Cardio mit Live-Puls.'),
        recRow,
        h('button', { key: 'b', type: 'button', className: 'ng-goldbtn', onClick: p.onOther }, 'Training starten')
      ];
    } else {
      var kicker = state === 'goal' ? 'Heute laut Plan · Woche ' + t.week : (state === 'template' ? 'Heute laut Plan' : 'Freier Tag · zuletzt genutzt');
      body = [
        h('span', { key: 'k', className: 'ng-today-kicker meta' }, h(TypeIcon, { type: t.type, size: 15, className: 'is-mini' }), kicker,
          t.info ? h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': 'Was ist eine Schlüssel-Einheit?', onClick: p.onInfo }, h(Icon, { name: 'info', size: 16 })) : null),
        h('h2', { key: 't', className: 'ng-today-title' }, t.title),
        h('p', { key: 'm', className: 'ng-today-meta meta ng-num' }, [t.time, t.minutes ? 'ca. ' + t.minutes + ' min' : null, t.detail, t.key ? 'Schlüssel-Einheit' : null].filter(Boolean).join(' · ')),
        recRow,
        h(SlideToConfirm, { key: 's', label: 'Zum Starten schieben', ariaLabel: t.action || 'Starten', onConfirm: p.onStart, onProgress: p.onSlide }),
        t.after ? h('p', { key: 'a', className: 'ng-today-after meta' }, 'Danach · ' + t.after) : null,
        h('div', { key: 'o' }, other)
      ];
    }
    return h('section', { className: cx('ng-material ng-today', 'is-' + state, p.className), style: p.style, 'aria-label': 'Heute' }, body);
  }

  /* ========== Training: Ausdruck ==========
     Bausteine, die dem Training Gefühl geben: die Form der heutigen Einheit, die Woche als Medaillen,
     das Ziel als Weg, Momente (Bestwerte) mit einem Lichtschein. */
  var trUid = 0;
  function useUid(prefix) { var r = useRef(null); if (!r.current) { trUid += 1; r.current = (prefix || 'ng') + trUid; } return r.current; }

  /* Die Form einer Einheit: Einlaufen, Belastung, Pausen, Auslaufen als leuchtende Balken.
     charge (0–1) lässt sie beim Schieben nacheinander aufglühen. */
  function sessionSegments(t) {
    var u = (t && t.unit) || {}, segs = [];
    if (t && t.type === 'strength' && t.exercises) {
      var max = Math.max.apply(null, t.exercises.map(function (e) { return e.kg || 20; }));
      t.exercises.forEach(function (e, i) { for (var s = 0; s < (e.sets || 3); s++) segs.push({ d: 70, v: .45 + .55 * ((e.kg || 20) / max), work: true }); if (i < t.exercises.length - 1) segs.push({ d: 50, v: .12 }); });
      return segs;
    }
    if (u.reps) {
      segs.push({ d: 120, v: .34 }, { d: 50, v: .2 });
      var work = Math.round((u.dist || 0.8) * ((u.paceLo + u.paceHi) / 2 || 250));
      for (var i = 0; i < u.reps; i++) { segs.push({ d: work, v: 1, work: true }); if (i < u.reps - 1) segs.push({ d: u.rest || 120, v: .2 }); }
      segs.push({ d: 50, v: .2 }, { d: 120, v: .3 });
      return segs;
    }
    for (var k = 0; k < 12; k++) segs.push({ d: 100, v: .42 + .2 * Math.sin(k / 11 * Math.PI), work: true });
    return segs;
  }
  function SessionShape(p) {
    var segs = sessionSegments(p.today), W = p.width || 326, H = p.height || 84, gap = 3;
    var total = segs.reduce(function (a, s) { return a + s.d; }, 0), avail = W - gap * (segs.length - 1), x = 0;
    var id = useUid('ss'), works = segs.filter(function (s) { return s.work; }).length, lit = Math.round((p.charge || 0) * works), wi = 0;
    return h('svg', { className: cx('ng-shape', p.className), viewBox: '0 0 ' + W + ' ' + H, width: '100%', height: H, preserveAspectRatio: 'none', role: 'img', 'aria-label': p.label || 'Ablauf der Einheit' },
      h('defs', null,
        h('linearGradient', { id: id, x1: 0, y1: 0, x2: 0, y2: 1 }, h('stop', { offset: '0%', stopColor: 'var(--gold-light)' }), h('stop', { offset: '100%', stopColor: 'var(--copper)' })),
        h('linearGradient', { id: id + 'r', x1: 0, y1: 0, x2: 0, y2: 1 }, h('stop', { offset: '0%', stopColor: 'var(--ink-soft)', stopOpacity: .55 }), h('stop', { offset: '100%', stopColor: 'var(--ink-soft)', stopOpacity: .18 }))),
      segs.map(function (s, i) {
        var w = Math.max(2, s.d / total * avail), hh = Math.max(5, s.v * (H - 4)), on = s.work && wi++ < lit;
        var r = h('rect', { key: i, x: x.toFixed(1), y: (H - hh).toFixed(1), width: w.toFixed(1), height: hh.toFixed(1), rx: Math.min(4, w / 2), fill: 'url(#' + (s.work ? id : id + 'r') + ')', className: cx('ng-shape-bar', s.work && 'is-work', on && 'is-lit'), style: { '--i': i } });
        x += w + gap; return r;
      }));
  }

  /* Die Woche als Medaillen: erledigt geschlossen in Kupfer, heute in Gold, verpasst gestrichelt */
  function WeekMedals(p) {
    var wk = p.week || {}, days = wk.days || [], C = 2 * Math.PI * 15;
    var reached = (wk.done || 0) >= (wk.goal || 1);
    return h('div', { className: 'ng-medals' },
      p.head === false ? null : h('div', { className: 'ng-medals-head' },
        h('span', { className: 'ng-medals-n ng-num' }, wk.done || 0, h('span', { className: 'ng-medals-of' }, '/' + (wk.goal || 0))),
        h('span', { className: 'ng-medals-label' }, h('span', { className: 'ng-vital-label' }, reached ? 'Wochenziel erreicht' : 'Einheiten'), h('span', { className: 'meta ng-muted' }, wk.paused ? 'Ziel pausiert' : (reached ? 'alles darüber ist Bonus' : 'noch ' + ((wk.goal || 0) - (wk.done || 0)) + ' offen'))),
        wk.streak ? h('span', { className: 'ng-streak callout ng-num' }, h(Icon, { name: 'bolt', size: 14, strokeWidth: 2.2 }), wk.streak + ' Wochen in Folge') : null),
      h('div', { className: 'ng-medals-row', role: 'list', 'aria-label': 'Diese Woche' }, days.map(function (d, i) {
        var lab = { done: 'erledigt', missed: 'verpasst', planned: 'geplant', today: 'heute', free: 'frei' }[d.state] || '';
        return h('div', { key: i, role: 'listitem', className: cx('ng-medal', 'is-' + d.state, d.key && 'is-key'), 'aria-label': d.d + ', ' + lab + (d.title ? ', ' + d.title : '') + (d.key ? ', Schlüssel-Einheit' : ''), style: { '--i': i } },
          h('span', { className: 'meta ng-medal-d' }, d.d),
          h('span', { className: 'ng-medal-ring' },
            h('svg', { className: 'ng-medal-svg', viewBox: '0 0 36 36', width: 36, height: 36, 'aria-hidden': 'true' },
              h('circle', { cx: 18, cy: 18, r: 15, className: 'ng-medal-track' }),
              d.state === 'done' || d.state === 'today' ? h('circle', { cx: 18, cy: 18, r: 15, className: 'ng-medal-arc', style: { strokeDasharray: C, strokeDashoffset: d.state === 'today' ? C * 0.75 : 0 }, transform: 'rotate(-90 18 18)' }) : null),
            d.state === 'done' ? h(Icon, { name: 'check', size: 14, strokeWidth: 2.6 }) : (d.state === 'missed' ? h(Icon, { name: 'close', size: 12, strokeWidth: 2.2 }) : (d.state === 'today' ? h('i', { className: 'ng-medal-now' }) : null))),
          h('span', { className: 'ng-medal-key' }));
      })));
  }

  /* Das Ziel als Weg: von der Startzeit zur Zielzeit, Meilensteine, du bist hier */
  function GoalJourney(p) {
    var g = p.goal || {}, ms = p.milestones || [], W = p.width || 326, H = p.height || 112, id = useUid('gj');
    var weeks = g.weeks || 9, t = Math.max(0.02, Math.min(1, (g.week || 0) / weeks - (p.accept ? 1 : 0.5 / weeks)));
    if (p.accept) t = 0.02;
    var P0 = [12, H - 22], P1 = [W * 0.38, H - 18], P2 = [W * 0.6, 26], P3 = [W - 18, 22];
    function pt(u) { var a = 1 - u; return [a * a * a * P0[0] + 3 * a * a * u * P1[0] + 3 * a * u * u * P2[0] + u * u * u * P3[0], a * a * a * P0[1] + 3 * a * a * u * P1[1] + 3 * a * u * u * P2[1] + u * u * u * P3[1]]; }
    var d = 'M' + P0 + ' C' + P1 + ' ' + P2 + ' ' + P3, me = pt(t), ready = useReady(200);
    return h('div', { className: cx('ng-journey', p.className) },
      h('svg', { viewBox: '0 0 ' + W + ' ' + H, width: '100%', height: H, role: 'img', 'aria-label': 'Weg zum Ziel: Woche ' + g.week + ' von ' + weeks + ', Prognose ' + g.forecast + ', Ziel ' + g.target },
        h('defs', null, h('linearGradient', { id: id, x1: 0, y1: 0, x2: 1, y2: 0 }, h('stop', { offset: '0%', stopColor: 'var(--copper)' }), h('stop', { offset: '100%', stopColor: 'var(--gold-light)' }))),
        h('path', { d: d, className: 'ng-journey-rest', pathLength: 1 }),
        h('path', { d: d, className: 'ng-journey-done', pathLength: 1, stroke: 'url(#' + id + ')', style: { strokeDasharray: '1 1', strokeDashoffset: ready ? 1 - t : 1 } }),
        ms.map(function (m, i) {
          var q = pt(Math.min(1, m.week / weeks)), last = m.race || m.week >= weeks;
          return h('g', { key: i, className: cx('ng-journey-ms', m.done && 'is-done', last && 'is-race'), transform: 'translate(' + q[0].toFixed(1) + ' ' + q[1].toFixed(1) + ')' },
            h('circle', { r: last ? 9 : 6 }),
            m.done ? h('path', { d: 'M-2.6 0.2l1.8 1.8 3.4-3.6', className: 'ng-journey-tick' }) : null,
            last ? h('path', { d: 'M-2.5 4V-4.5M-2.5-4.5h5l-1.4 2 1.4 2h-5', className: 'ng-journey-flag' }) : null);
        }),
        h('g', { className: 'ng-journey-me', transform: 'translate(' + me[0].toFixed(1) + ' ' + me[1].toFixed(1) + ')', style: { opacity: ready ? 1 : 0 } },
          h('circle', { r: 14, className: 'ng-journey-halo' }), h('circle', { r: 6.5, className: 'ng-journey-dot' }),
          h('text', { y: -16, textAnchor: 'middle', className: 'ng-journey-wk' }, p.accept ? 'Start' : 'W' + g.week))),
      h('div', { className: 'ng-journey-ends meta ng-muted ng-num' }, h('span', null, g.start ? 'Start ' + g.start : 'Start'), h('span', null, 'Ziel ' + (g.target || ''))));
  }

  /* Ein Moment, der bleiben darf: Bestwert, Ziel erreicht. Ein Lichtschein beim Erscheinen */
  function MomentCard(p) {
    var m = p.moment; if (!m) return null;
    var Tag = p.onPress ? 'button' : 'div';
    return h(Tag, { type: p.onPress ? 'button' : undefined, className: cx('ng-moment', p.onPress && 'ng-press', p.className), onClick: p.onPress ? function (e) { p.onPress(e.currentTarget); } : undefined },
      h('span', { className: 'ng-moment-medal', 'aria-hidden': 'true' }, h(Icon, { name: m.icon || 'trophy', size: 22, strokeWidth: 2 })),
      h('span', { className: 'ng-moment-text' },
        h('span', { className: 'meta ng-moment-kicker' }, m.kicker),
        h('span', { className: 'ng-moment-title' }, m.title, m.value ? h('span', { className: 'ng-moment-val ng-num' }, nb(m.value)) : null),
        m.sub ? h('span', { className: 'meta ng-muted ng-num' }, nb(m.sub)) : null),
      p.onPress ? h(Icon, { name: 'chevron', size: 16, className: 'ng-wrow-chev' }) : null);
  }

  /* Heute als Bühne: Name, Zahl, die Form der Einheit, Bereitschaft, Schieber */
  function splitTitle(t) { var m = /^(.*?)\s+(\d.*)$/.exec(t || ''); return m ? [m[1], m[2]] : [t || '', null]; }
  /* ---------- Ring wie auf „Heute“: 270°-Skala aus 60 Strichen, Bezel, Marke, dazu Punkte auf dem Ring ----------
     fill 0–1 lässt die Striche aufleuchten (beim Öffnen nacheinander), tickTone(q) färbt je Strich,
     points [{ at, state, title }] sitzen auf dem Bezel, labels [{ at, text, r }] stehen innen. */
  function TabDial(p) {
    var size = p.size || 280, s = size / 280, q = Math.max(0, Math.min(1, p.fill || 0)), N = 60, lit = Math.round(q * N);
    var t = tone(p.tone || 'gold'), r1 = useReady(120), r2 = useReady(1900), ready = !!p.instant || r1, settled = !!p.instant || r2;
    var ticks = [];
    for (var i = 0; i <= N; i++) {
      var major = i % 5 === 0, th = (major ? 15 : 9) * s, tw = (major ? 2.8 : 1.9) * s, ang = -135 + 270 * i / N, on = ready && i <= lit && q > 0;
      var col = p.tickTone ? 'var(--' + p.tickTone(i / N) + ')' : t.solid;
      ticks.push(h('span', { key: i, className: 'ng-tick', style: {
        width: tw, height: th, marginLeft: -tw / 2, marginTop: -th / 2, left: size / 2, top: size / 2,
        background: on ? col : (major ? 'var(--tick-major-off)' : 'var(--tick-off)'),
        opacity: on ? (0.42 + 0.58 * (i / Math.max(1, lit))).toFixed(2) : 1,
        transform: 'rotate(' + ang.toFixed(2) + 'deg) translateY(-' + (118 * s - th / 2).toFixed(2) + 'px)',
        transitionDelay: settled ? '0ms' : (420 + i * 17) + 'ms' } }));
    }
    var markAng = -135 + 270 * q, mt = tone(p.markTone || p.tone || 'gold');
    var Tag = p.onPress ? 'button' : 'div';
    return h(Tag, { type: p.onPress ? 'button' : undefined, onClick: p.onPress, className: cx('ng-dial ng-tdial', p.onPress && 'ng-press', p.instant && 'ng-dial-static', p.className), style: { width: size, height: size }, role: p.onPress ? undefined : 'img', 'aria-label': p.ariaLabel },
      h('svg', { className: 'ng-dial-bezel', width: size, height: size, viewBox: '0 0 280 280', 'aria-hidden': 'true' },
        h('circle', { cx: 140, cy: 140, r: 133, fill: 'none', stroke: 'rgba(201,164,90,.42)', strokeWidth: 1.6, strokeLinecap: 'round', strokeDasharray: '0.6 6.4' })),
      ticks,
      (p.labels || []).map(function (l, k) {
        var a = (-135 + 270 * l.at) * Math.PI / 180, r = (l.r || 97) * s;
        return h('span', { key: 'l' + k, className: cx('ng-diallab meta', l.className), 'aria-hidden': 'true', style: { left: size / 2 + r * Math.sin(a), top: size / 2 - r * Math.cos(a) } }, l.text);
      }),
      (p.points || []).map(function (pt, k) {
        var a = -135 + 270 * Math.max(0, Math.min(1, pt.at));
        return h('span', { key: 'p' + k, className: cx('ng-dialpt', 'is-' + (pt.state || 'up'), pt.key && 'is-key', pt.tone && 'is-' + pt.tone), title: pt.title, 'aria-hidden': 'true',
          style: { left: size / 2, top: size / 2, opacity: ready ? 1 : 0, transform: 'rotate(' + a.toFixed(2) + 'deg) translateY(-' + (133 * s).toFixed(1) + 'px)', transitionDelay: settled ? '0ms' : (420 + pt.at * N * 17) + 'ms' } });
      }),
      p.mark === false ? null : h('span', { className: 'ng-dial-mark', 'aria-hidden': 'true', style: { left: size / 2, top: size / 2, opacity: ready ? 1 : 0, transform: 'rotate(' + markAng.toFixed(2) + 'deg) translateY(-' + (129 * s).toFixed(1) + 'px)', transitionDelay: settled ? '0ms' : (420 + lit * 17) + 'ms' } },
        h('span', { className: 'ng-halo', style: { background: mt.solid } }), h('span', { className: 'ng-dial-mark-core', style: { background: mt.text, boxShadow: '0 0 12px ' + mt.solid } })),
      p.overlay || null,
      h('span', { className: 'ng-dial-center ng-tdial-center', 'aria-hidden': 'true' },
        p.label ? h(Eyebrow, { tone: p.labelTone || p.tone || 'gold', className: 'ng-dial-label' }, String(p.label).toUpperCase()) : null,
        h('span', { className: 'numeral-xl ng-num ng-dial-value ng-tdial-value', style: { fontSize: Math.round((p.numSize || 112) * s) + 'px' } }, p.value, p.unit ? h('span', { className: 'ng-tdial-unit' }, p.unit) : null),
        p.sub ? h('span', { className: 'callout ng-tdial-sub', style: { color: p.subTone ? tone(p.subTone).text : 'var(--ink-soft)' } }, p.sub) : null));
  }

  /* Heute zugeklappt in „Diese Woche“: Kopf mit Name und Zahl, aufgeklappt die Bühne (Form, Werte, Schieber) */
  function TodayFold(p) {
    var t = p.today || {}, u = t.unit || {}, rec = recoveryLine(p.recovery), ch = useState(0), op = useState(!!p.defaultOpen), id = useUid('ngtf');
    var parts = splitTitle(t.title), lo = u.paceLo, hi = u.paceHi, open = op[0];
    var stats = [['Start', t.time || 'jetzt'], ['Dauer', t.minutes || '–', 'min']];
    if (lo && hi) stats.push(['Pace /km', fmtSec(lo) + '–' + fmtSec(hi)]);
    else if (t.exercises) stats.push(['Übungen', t.exercises.length]);
    else if (t.detail) stats.push(['Plan', t.detail]);
    var summary = [t.time, t.minutes ? t.minutes + ' min' : null, lo && hi ? fmtSec(lo) + '–' + fmtSec(hi) + ' /km' : (t.exercises ? t.exercises.length + ' Übungen' : t.detail)].filter(Boolean).join(' · ');
    var kicker = t.state === 'goal' ? 'Heute · Woche ' + t.week : (t.state === 'template' ? 'Heute laut Plan' : 'Vorschlag für heute');
    var root = useRef(null);
    function toggle() {
      op[1](!open); if (open) ch[1](0); if (p.onToggle) p.onToggle(!open);
      if (!open) setTimeout(function () { var el = root.current; if (!el || !el.scrollIntoView) return; var still = window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches; el.scrollIntoView({ block: 'nearest', behavior: still ? 'auto' : 'smooth' }); }, 420);
    }
    return h('div', { ref: root, className: cx('ng-tfold', open && 'is-open', p.className), style: { '--charge': ch[0] } },
      h('button', { type: 'button', className: 'ng-tfold-head', 'aria-expanded': open, 'aria-controls': id, onClick: toggle },
        h('span', { className: 'ng-tfold-top' },
          h('span', { className: 'ng-trstage-kicker meta' }, h(TypeIcon, { type: t.type, size: 15, className: 'is-mini' }), kicker),
          t.key ? h('span', { className: 'ng-tchip callout is-gold ng-tfold-key' }, 'Schlüssel-Einheit') : null,
          h('span', { className: 'ng-tfold-chev', 'aria-hidden': 'true' }, h(Icon, { name: 'chevron', size: 16 }))),
        h('span', { className: 'ng-tfold-title' },
          parts[1] ? [h('span', { key: 'n', className: 'ng-trstage-name' }, parts[0]), h('span', { key: 'm', className: 'ng-tfold-num ng-num' }, nb(parts[1]))] : h('span', { className: 'ng-tfold-num' }, parts[0])),
        h('span', { className: 'ng-tfold-sum meta ng-muted ng-num' }, summary)),
      h('div', { id: id, className: 'ng-tfold-body', role: 'region', 'aria-label': 'Heute: ' + (t.title || 'Training'), inert: open ? undefined : '' },
        h('div', { className: 'ng-tfold-inner' },
          h(SessionShape, { today: t, charge: ch[0], height: 76, label: 'Ablauf: ' + (u.extra || t.detail || t.title) }),
          h(KeyStats, { className: 'ng-trstage-stats', items: stats }),
          rec ? h('p', { className: 'ng-today-rec meta' }, h('span', { className: 'ng-dot', style: { background: 'var(--' + rec.tone + ')' } }), rec.text) : null,
          h(SlideToConfirm, { label: 'Zum Starten schieben', ariaLabel: t.action || 'Starten', onConfirm: p.onStart, onProgress: function (v) { ch[1](v); if (p.onSlide) p.onSlide(v); } }),
          h('div', { className: 'ng-trstage-foot' },
            t.after ? h('span', { className: 'meta ng-muted' }, 'Danach ' + t.after) : h('span'),
            h('span', { className: 'ng-trstage-acts' },
              t.info ? h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': 'Was ist eine Schlüssel-Einheit?', onClick: p.onInfo }, h(Icon, { name: 'info', size: 16 })) : null,
              t.swap ? h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: p.onSwap }, 'Tauschen') : null,
              h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: p.onOther }, 'Anderes Training'))))));
  }

  /* „Diese Woche“ ganz oben als Ring: sieben Tage auf 270°, geplante Einheiten als Punkte, heute die Marke;
     darunter Serie und Planen, dann Heute zum Aufklappen */
  function WeekDial(p) {
    var wk = p.week || {}, days = wk.days || [], ti = 0;
    days.forEach(function (x, i) { if (x.state === 'today') ti = i; });
    var reached = (wk.done || 0) >= (wk.goal || 1), open = Math.max(0, (wk.goal || 0) - (wk.done || 0));
    var pts = [], labs = [];
    days.forEach(function (x, i) {
      var at = (i + .5) / 7;
      labs.push({ at: at, r: 152, text: x.d, className: cx('is-out', i === ti && 'is-today', i < ti && 'is-past') });
      if (x.state === 'free' || x.state === 'today' || !x.title) return;
      pts.push({ at: at, state: x.state === 'done' ? 'done' : (x.state === 'missed' ? 'missed' : (x.state === 'today' ? 'today' : 'up')), key: x.key, title: x.d + ': ' + (x.title || '') });
    });
    return h(TabDial, { tone: 'copper', fill: (ti + .5) / 7, points: pts, labels: labs, label: 'Diese Woche', value: String(wk.done || 0), unit: '/' + (wk.goal || 0), numSize: 112,
      sub: wk.paused ? 'Ziel pausiert' : (reached ? 'Wochenziel erreicht' : 'noch ' + open + ' offen'), subTone: reached ? 'jade' : null, markTone: 'gold',
      ariaLabel: 'Diese Woche: ' + (wk.done || 0) + ' von ' + (wk.goal || 0) + ' Einheiten. ' + days.map(function (x) { return x.d + ' ' + ({ done: 'erledigt', missed: 'verpasst', today: 'heute', planned: 'geplant', free: 'frei' }[x.state] || '') + (x.title ? ' ' + x.title : ''); }).join(', ') });
  }
  function WeekCard(p) {
    var t = p.today || {}, st = t.state || 'free', fold = st === 'goal' || st === 'template' || st === 'free', wk = p.week || {};
    return h('section', { className: 'ng-weekring', 'aria-label': 'Diese Woche' },
      h('div', { className: 'ng-weekring-dial' }, h(WeekDial, { week: wk })),
      h('div', { className: 'ng-weekring-row' },
        wk.streak ? h('span', { className: 'ng-dialpill callout' }, h(Icon, { name: 'bolt', size: 14, strokeWidth: 2.2 }), nb(wk.streak + ' Wochen in Folge')) : null,
        p.onPlanWeek ? h('button', { type: 'button', className: 'ng-dialpill is-btn callout', onClick: p.onPlanWeek }, 'Woche planen') : null),
      fold ? h('div', { className: 'ng-material ng-trcard ng-tfold-card' }, h(TodayFold, { today: t, recovery: p.recovery, defaultOpen: p.defaultOpen, onStart: p.onStart, onSlide: p.onSlide, onOther: p.onOther, onSwap: p.onSwap, onInfo: p.onInfo })) : null);
  }

  /* Mitteilung oben links (Platz neben dem Schnellzugriff): gehört nicht zur Übersicht */
  function DetectedNote(p) {
    var d = p.item;
    if (!d) return null;
    return h('button', { type: 'button', className: cx('ng-glass ng-trnote ng-press', p.className), onClick: p.onPress, 'aria-label': 'Mitteilung: Training erkannt ' + d.when + ', ' + d.minutes + ' Minuten. Öffnen zum Übernehmen' },
      h('span', { className: 'ng-trnote-icon' }, h(TypeIcon, { type: d.type || 'strength', size: 15, className: 'is-mini' }), h('span', { className: 'ng-trnote-dot', 'aria-hidden': 'true' })),
      h('span', { className: 'ng-trnote-text' },
        h('span', { className: 'ng-trnote-title' }, 'Training erkannt'),
        h('span', { className: 'ng-trnote-sub ng-num' }, [d.when, d.minutes + ' min', d.more ? '+' + d.more : null].filter(Boolean).join(' · '))));
  }

  function TodayStage(p) {
    var t = p.today || {}, u = t.unit || {}, rec = recoveryLine(p.recovery), ch = useState(0);
    var parts = splitTitle(t.title), lo = u.paceLo, hi = u.paceHi;
    var stats = [['Start', t.time || 'jetzt'], ['Dauer', t.minutes || '–', 'min']];
    if (lo && hi) stats.push(['Pace /km', fmtSec(lo) + '–' + fmtSec(hi)]);
    else if (t.exercises) stats.push(['Übungen', t.exercises.length]);
    else if (t.detail) stats.push(['Plan', t.detail]);
    var kicker = t.state === 'goal' ? 'Heute · Woche ' + t.week : (t.state === 'template' ? 'Heute laut Plan' : 'Vorschlag für heute');
    return h('section', { className: cx('ng-material ng-trstage', p.className), 'aria-label': 'Heute', style: { '--charge': ch[0] } },
      h('div', { className: 'ng-trstage-top' },
        h('span', { className: 'ng-trstage-kicker meta' }, h(TypeIcon, { type: t.type, size: 15, className: 'is-mini' }), kicker),
        t.key ? h('span', { className: 'ng-tchip callout is-gold ng-trstage-key' }, 'Schlüssel-Einheit') : null,
        t.info ? h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': 'Was ist eine Schlüssel-Einheit?', onClick: p.onInfo }, h(Icon, { name: 'info', size: 16 })) : null),
      h('h2', { className: 'ng-trstage-title' }, parts[1] ? [h('span', { key: 'n', className: 'ng-trstage-name' }, parts[0]), h('span', { key: 'm', className: 'ng-trstage-num ng-num' }, nb(parts[1]))] : h('span', { className: 'ng-trstage-num' }, parts[0])),
      h(SessionShape, { today: t, charge: ch[0], height: 76, label: 'Ablauf: ' + (u.extra || t.detail || t.title) }),
      h(KeyStats, { className: 'ng-trstage-stats', items: stats }),
      rec ? h('p', { className: 'ng-today-rec meta' }, h('span', { className: 'ng-dot', style: { background: 'var(--' + rec.tone + ')' } }), rec.text) : null,
      h(SlideToConfirm, { label: 'Zum Starten schieben', ariaLabel: t.action || 'Starten', onConfirm: p.onStart, onProgress: function (v) { ch[1](v); if (p.onSlide) p.onSlide(v); } }),
      h('div', { className: 'ng-trstage-foot' },
        t.after ? h('span', { className: 'meta ng-muted' }, 'Danach ' + t.after) : h('span'),
        h('span', { className: 'ng-trstage-acts' },
          t.swap ? h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: p.onSwap }, 'Tauschen') : null,
          h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: p.onOther }, 'Anderes Training'))));
  }
  /* ========== Training: Tab ========== */
  function SectionHead(p) {
    return h('div', { className: cx('ng-trsec-head', p.className) },
      h('h2', { className: 'section-title' }, p.zoom ? h('span', { 'data-zoom': p.zoom, 'data-zoom-mode': 'text' }, p.title) : p.title),
      p.action ? h('button', { type: 'button', className: 'ng-textbtn callout', onClick: p.onAction }, p.actionIcon ? h(Icon, { name: p.actionIcon, size: 15, strokeWidth: 2.2 }) : null, p.action) : null);
  }
  function EmptyState(p) {
    return h('div', { className: cx('ng-empty', p.className) },
      p.icon ? h('span', { className: 'ng-empty-icon' }, h(Icon, { name: p.icon, size: 22 })) : null,
      h('span', { className: 'ng-vital-label' }, p.title),
      p.text ? h('span', { className: 'meta ng-muted' }, p.text) : null,
      p.action ? h('button', { type: 'button', className: 'ng-textbtn callout', onClick: p.onAction }, p.action) : null);
  }

  function TrainingTab(p) {
    var d = p.data || {}, wk = d.week || {}, goals = d.goals || [], recent = d.recent || [], t = d.today || {};
    var g0 = goals[0], moment = d.moment, mw = moment ? recent.filter(function (w) { return w.id === moment.workout; })[0] : null;
    var list = recent.filter(function (w) { return !mw || w.id !== mw.id; }).slice(0, mw ? 2 : 3);
    return h('div', { className: cx('ng-trtab', p.className), style: p.style },
      h('header', { className: 'ng-trtab-head' },
        h('span', { className: 'meta ng-soft ng-num' }, h(Dots, { parts: [wk.label || 'Diese Woche', g0 && !g0.paused ? g0.phase + 'sphase' : null, wk.paused ? 'Ziel pausiert' : null] })),
        h('h1', { className: 'title-large' }, 'Training'),
        d.detected ? h('div', { className: 'ng-trhead-aside' }, h(DetectedNote, { item: d.detected, onPress: p.onDetected })) : null),
      h(WeekCard, { key: 'w' + (p.enter || 0), week: wk, today: t, recovery: d.recovery, defaultOpen: p.todayOpen, onPlanWeek: p.onPlanWeek, onStart: p.onStart, onSlide: p.onSlide, onOther: p.onOther, onSwap: p.onSwap, onInfo: p.onInfo }),
      t.state === 'event' && p.renderEvent ? p.renderEvent(t) :
        (t.state === 'goal' || t.state === 'template' || t.state === 'free' || !t.state ? null :
          h(TodayCard, { today: t, recovery: d.recovery, onStart: p.onStart, onSlide: p.onSlide, onOther: p.onOther, onSwap: p.onSwap, onResume: p.onResume, onInfo: p.onInfo })),
      d.weekPrompt && p.renderPrompt ? p.renderPrompt(d.weekPrompt) : null,
      goals.length ? goals.map(function (g, i) {
        return h('button', { key: g.key || i, type: 'button', className: 'ng-material ng-trcard ng-goalcard ng-press', 'aria-label': 'Ziel ' + g.title, onClick: function (e) { if (p.onGoal) p.onGoal(g, e.currentTarget); } },
          h('span', { className: 'ng-trsec-head' }, h('span', { className: 'section-title' }, i ? 'Weiteres Ziel' : 'Dein Ziel'), h('span', { className: 'ng-tchip callout is-' + (g.status === 'Im Plan' || g.status === 'Vorne' ? 'jade' : 'copper') }, g.paused ? 'Pausiert' : (g.status || 'Im Plan'))),
          h('span', { className: 'ng-goalcard-top' },
            h('span', { className: 'ng-goalcard-days ng-num' }, g.days, h('span', { className: 'ng-goalcard-unit' }, g.days === 1 ? 'Tag' : 'Tage')),
            h('span', { className: 'ng-goalcard-what' }, h('span', { className: 'meta ng-soft' }, nb([g.event, g.date].filter(Boolean).join(' · '))), h('span', { className: 'title', 'data-zoom': 'title', 'data-zoom-mode': 'text' }, nb(g.title)))),
          g.kind === 'strength' ? h(PhaseBar, { phases: g.phases, week: g.week }) : h(GoalJourney, { goal: g, milestones: (d.plan || {}).milestones, height: 92 }),
          h('span', { className: 'ng-row-between' },
            h('span', { className: 'meta ng-muted' }, 'Woche ' + g.week + ' von ' + g.weeks + ' · ' + g.phase),
            g.forecast ? h('span', { className: 'meta ng-muted' }, (g.forecastLabel || 'Prognose') + ' ', h('span', { className: 'ng-num ng-goalcard-fc' }, g.forecast)) : null));
      }) : h(GoalCard, { goal: null, onCreate: p.onCreateGoal }),
      goals.length && goals.length < 2 ? h('button', { type: 'button', className: 'ng-textbtn callout ng-center', onClick: p.onCreateGoal }, h(Icon, { name: 'plus', size: 15, strokeWidth: 2.2 }), 'Weiteres Ziel') : null,
      h('section', { className: 'ng-material ng-trcard ng-recent', 'aria-label': 'Zuletzt' },
        h(SectionHead, { title: 'Zuletzt', zoom: 'recent', action: recent.length ? 'Alle' : null, onAction: function (e) { if (p.onAll) p.onAll(e.currentTarget.closest('section')); } }),
        mw ? h(MomentCard, { moment: moment, onPress: p.onWorkout ? function (el) { p.onWorkout(mw, el); } : null }) : null,
        list.length ? h('div', { className: 'ng-wlist' }, list.map(function (w, i) {
          return h(WorkoutRow, { key: w.id || i, workout: w, isNew: d.justSaved && d.justSaved === w.id, onPress: p.onWorkout ? function (e, el) { p.onWorkout(w, el); } : null });
        })) : (mw ? null : h(EmptyState, { title: 'Noch keine Workouts', text: 'Starte oben dein erstes Training.' })),
        h('button', { type: 'button', className: 'ng-linkrow', onClick: function (e) { if (p.onDevelopment) p.onDevelopment(e.currentTarget); } },
          h('span', { className: 'ng-vital-label', 'data-zoom': 'dev', 'data-zoom-mode': 'text' }, 'Trainingsentwicklung'), h(Icon, { name: 'chevron', size: 16 }))));
  }

  /* ========== Training starten ========== */
  function WinHead(p) {
    return h('header', { className: cx('ng-win-head', p.className) },
      p.onBack ? h(GlassButton, { label: 'Zurück', icon: 'back', size: 44, onPress: p.onBack }) : null,
      h('div', { className: 'ng-win-titles' },
        p.kicker ? h('span', { className: 'meta ng-soft' }, p.kicker) : null,
        h(p.small ? 'span' : 'h1', { className: p.small ? 'headline' : 'title-large', 'data-wz': p.wz || undefined }, p.title)),
      p.right || null,
      p.onClose ? h(GlassButton, { label: p.closeLabel || 'Schließen', icon: p.closeIcon || 'close', size: 44, onPress: p.onClose }) : null);
  }

  /* Kopf einer Trainingsseite: Zeile darüber, großer Titel (fliegt beim Zoom aus der Quelle) */
  function TrHead(p) {
    var kick = [].concat(p.kicker || []);
    return h('header', { className: cx('ng-page-head ng-trhead', p.className) },
      kick.length || p.type ? h('span', { className: 'meta ng-soft ng-num ng-trhead-kicker' }, p.type ? h(TypeIcon, { type: p.type, size: 13, className: 'is-mini' }) : null, h(Dots, { parts: kick })) : null,
      h('div', { className: 'ng-trhead-row' },
        h('h1', { className: 'title-large' }, p.zoom ? h('span', { 'data-zoom': p.zoom, 'data-zoom-mode': 'text' }, nb(p.title)) : nb(p.title)),
        p.right || null));
  }
  /* Die eine Zahl einer Seite: Abzeichen, Wert, ein Satz */
  function TrHero(p) {
    return h('div', { className: cx('ng-trhero', p.className) },
      p.badges && p.badges.length ? h('div', { className: 'ng-badges' }, p.badges.map(function (b, i) { return h('span', { key: i, className: 'ng-tchip is-gold callout' }, h(Icon, { name: b.icon || 'trophy', size: 14 }), b.text); })) : null,
      h('span', { className: 'numeral-xl ng-num ng-sum-num', 'data-zoom': p.zoom || undefined }, p.value, p.unit ? h('span', { className: 'ng-sleep-unit' }, ' ' + p.unit) : null),
      p.lead ? h('p', { className: 'ng-page-lead ng-num' }, p.lead) : null);
  }

  function StartPicker(p) {
    var d = p.data || {}, s = d.sensors || {};
    var plan = d.today && (d.today.state === 'goal' || d.today.state === 'template') ? d.today : null;
    var templates = d.templates || [], cardio = d.cardio || [];
    return h('div', { className: 'ng-win-col' },
      h(WinHead, { kicker: p.now || d.now, title: 'Training starten', onClose: p.onClose }),
      h('div', { className: 'ng-sensors' },
        h(SensorPill, { kind: 'hr', state: s.hr, value: s.bpm, onPress: p.onSensor }),
        h(SensorPill, { kind: 'gps', state: s.gps })),
      plan ? h('section', { className: 'ng-material ng-plancard', 'aria-label': 'Laut Wochenplan' },
        h('span', { className: 'ng-today-kicker meta' }, h(TypeIcon, { type: plan.type, size: 15, className: 'is-mini' }), 'Laut Wochenplan · heute', h('span', { className: 'ng-badge' }, 'AyriAI')),
        h('h2', { className: 'ng-today-title' }, plan.title),
        h(SessionShape, { today: plan, height: 52 }),
        h('p', { className: 'meta ng-muted ng-num' }, [plan.time, plan.minutes ? 'ca. ' + plan.minutes + ' min' : null, plan.detail].filter(Boolean).join(' · ')),
        plan.rule ? h('p', { className: 'ng-plancard-rule' }, plan.rule) : null,
        h('button', { type: 'button', className: 'ng-goldbtn', onClick: function (e) { if (p.onPlanStart) p.onPlanStart(e.currentTarget); } }, h(Icon, { name: 'play', size: 16 }), plan.action || 'Starten')) : null,
      h('section', { className: 'ng-trsec', 'aria-label': 'Krafttraining' },
        h(SectionHead, { title: 'Kraft', action: 'Vorlagen bearbeiten', onAction: function (e) { if (p.onEditTemplates) p.onEditTemplates(e.currentTarget.closest('section')); } }),
        h('div', { className: 'ng-tiles' },
          templates.map(function (t, i) {
            return h('button', { key: t.name + i, type: 'button', className: 'ng-material ng-tile ng-press', onClick: function (e) { if (p.onTemplate) p.onTemplate(t, e.currentTarget); } },
              h(TypeIcon, { type: 'strength', size: 18 }),
              h('span', { className: 'ng-tile-name', 'data-wz': 'title' }, t.name),
              h('span', { className: 'meta ng-muted' }, t.exercises.length + ' Übungen' + (t.last ? ' · ' + t.last : '')));
          }),
          h('button', { type: 'button', className: 'ng-tile is-free ng-press', onClick: function (e) { if (p.onFree) p.onFree(e.currentTarget); } },
            h('span', { className: 'ng-tr-type' }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.2 })),
            h('span', { className: 'ng-tile-name' }, 'Frei'),
            h('span', { className: 'meta ng-muted' }, 'Übungen unterwegs hinzufügen')))),
      h('section', { className: 'ng-trsec', 'aria-label': 'Cardio' },
        h(SectionHead, { title: 'Cardio' }),
        h('div', { className: 'ng-tiles' }, cardio.map(function (c) {
          return h('button', { key: c.type, type: 'button', className: 'ng-material ng-tile ng-press', onClick: function (e) { if (p.onCardio) p.onCardio(c.type, e.currentTarget); } },
            h(TypeIcon, { type: c.type, size: 18 }),
            h('span', { className: 'ng-tile-name', 'data-wz': 'title' }, TYPE_META[c.type].label),
            h('span', { className: 'meta ng-muted' }, c.sub));
        }))),
      d.repeat ? h('section', { className: 'ng-trsec', 'aria-label': 'Wiederholen' },
        h(SectionHead, { title: 'Wiederholen' }),
        h('button', { type: 'button', className: 'ng-material ng-wrow is-card ng-press', onClick: function (e) { if (p.onRepeat) p.onRepeat(e.currentTarget); } },
          h(TypeIcon, { type: d.repeat.type }),
          h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, d.repeat.title), h('span', { className: 'meta ng-muted ng-num' }, d.repeat.meta)),
          h(Icon, { name: 'repeat', size: 18, className: 'ng-wrow-chev' }))) : null,
      h('button', { type: 'button', className: 'ng-material ng-wrow is-card ng-press', onClick: function (e) { if (p.onLog) p.onLog(e.currentTarget); } },
        h('span', { className: 'ng-tr-type' }, h(Icon, { name: 'edit', size: 18 })),
        h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title', 'data-wz': 'title' }, 'Nachtragen'), h('span', { className: 'meta ng-muted' }, 'Training im Nachhinein eintragen')),
        h(Icon, { name: 'chevron', size: 16, className: 'ng-wrow-chev' })));
  }

  /* ========== Cardio: Einrichtung ========== */
  var CARDIO_GOALS = {
    run: ['open', 'distance', 'time', 'pace', 'zone', 'intervals'], walk: ['open', 'distance', 'time', 'zone'],
    bike: ['open', 'distance', 'time', 'zone', 'intervals'], swim: ['open', 'time', 'laps'],
    hiit: ['intervals', 'time', 'open'], mobility: ['time', 'open'], other: ['open', 'time', 'zone']
  };
  var GOAL_LABEL = { open: 'Offen', distance: 'Distanz', time: 'Zeit', pace: 'Pace', zone: 'Zone', intervals: 'Intervalle', laps: 'Bahnen' };
  var START_LABEL = { run: 'Lauf starten', bike: 'Fahrt starten', walk: 'Gehen starten', swim: 'Schwimmen starten', hiit: 'HIIT starten', mobility: 'Mobility starten', other: 'Starten' };
  var MODES = { run: ['Draußen', 'Laufband'], walk: ['Draußen', 'Laufband'], bike: ['Draußen', 'Indoor'] };
  function defaultSetup(type) {
    return { type: type, mode: 'Draußen', goal: (CARDIO_GOALS[type] || ['open'])[type === 'hiit' ? 0 : (type === 'mobility' ? 0 : 1)] || 'open', km: type === 'bike' ? 20 : 5, min: 30, pace: 330, zone: 2, work: 40, rest: 20, rounds: 8, laps: 40, pool: 25, name: '', announce: 'km', zoneHint: true, autoPause: true };
  }

  function MapPreview(p) {
    return h('div', { className: cx('ng-map', p.className), role: 'img', 'aria-label': 'Dein Standort, Genauigkeit ' + p.accuracy + ' Meter' },
      h('svg', { viewBox: '0 0 358 150', preserveAspectRatio: 'xMidYMid slice', className: 'ng-map-svg', 'aria-hidden': 'true' },
        h('path', { d: 'M-10 112C60 98 92 120 150 96S260 60 370 74', className: 'ng-map-road is-main' }),
        h('path', { d: 'M40 -10C52 40 70 70 66 160M220 -10c-8 50 4 90 -10 170M300 -10c10 40 -2 90 20 170', className: 'ng-map-road' }),
        h('path', { d: 'M-10 40c80 6 140 -10 380 14', className: 'ng-map-road' }),
        h('path', { d: 'M232 104c22-14 66-12 92 4 14 10 4 34-20 38-30 4-74-6-80-22-2-8 2-14 8-20z', className: 'ng-map-park' })),
      h('span', { className: 'ng-map-acc', style: { width: 18 + (p.accuracy || 4) * 4, height: 18 + (p.accuracy || 4) * 4 } }),
      h('span', { className: 'ng-map-dot' }),
      h('span', { className: 'ng-map-label meta' }, 'GPS · ±' + (p.accuracy || 4) + ' m'));
  }

  function GoalBanner(p) {
    var u = p.unit;
    if (!u) return null;
    return h('section', { className: 'ng-goalbanner', 'aria-label': 'Ziel-Einheit' },
      h('span', { className: 'ng-today-kicker meta' }, h(Icon, { name: 'flag', size: 15 }), 'Ziel-Einheit · ' + u.title,
        u.info ? h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': 'Erklärung', onClick: p.onInfo }, h(Icon, { name: 'info', size: 16 })) : null),
      h('p', { className: 'ng-goalbanner-main ng-num' }, u.target),
      u.extra ? h('p', { className: 'meta ng-muted' }, u.extra) : null,
      u.plan ? h('p', { className: 'meta ng-soft' }, u.plan) : null);
  }

  function CardioSetup(p) {
    var type = p.type || 'run';
    var st = useState(function () { return assign(defaultSetup(type), p.initial || {}); }), s = st[0];
    function set(k, v) { var o = assign({}, s); o[k] = v; st[1](o); }
    var goals = CARDIO_GOALS[type] || ['open', 'time'];
    var outdoor = s.mode === 'Draußen' && type !== 'swim' && type !== 'hiit' && type !== 'mobility' && type !== 'other';
    var maxHr = p.maxHr || 187, sensors = p.sensors || {};
    var value;
    if (s.goal === 'distance') {
      var stepKm = type === 'bike' ? 5 : 0.5;
      value = h('div', { className: 'ng-goalval' },
        h(Stepper, { label: 'Distanz', value: s.km, min: stepKm, onStep: function (d) { set('km', Math.max(stepKm, Math.round((s.km + d * stepKm) * 10) / 10)); } },
          h('span', { className: 'numeral-l ng-num' }, formatNumber(s.km, 1)), h('span', { className: 'ng-goalval-unit' }, ' km')),
        h('p', { className: 'meta ng-muted ng-num' }, nb('bei Ø ' + fmtPace(p.avgPace || 344) + ' /km etwa ' + Math.round(s.km * (p.avgPace || 344) / 60) + ' min')));
    } else if (s.goal === 'time') {
      value = h('div', { className: 'ng-goalval' },
        h(Stepper, { label: 'Zeit', value: s.min, min: 5, onStep: function (d) { set('min', Math.max(5, s.min + d * 5)); } },
          h('span', { className: 'numeral-l ng-num' }, s.min), h('span', { className: 'ng-goalval-unit' }, ' min')));
    } else if (s.goal === 'pace') {
      value = h('div', { className: 'ng-goalval' },
        h(Stepper, { label: 'Pace', value: s.pace, min: 180, onStep: function (d) { set('pace', Math.max(180, s.pace + d * 5)); } },
          h('span', { className: 'numeral-l ng-num' }, fmtPace(s.pace)), h('span', { className: 'ng-goalval-unit' }, ' /km')),
        h('p', { className: 'meta ng-muted' }, 'Haptik, wenn du deutlich langsamer wirst'));
    } else if (s.goal === 'zone') {
      var z = HR_ZONES[s.zone - 1];
      value = h('div', { className: 'ng-goalval' },
        h(Segmented, { label: 'Zielzone', value: s.zone, onChange: function (v) { set('zone', v); }, options: [1, 2, 3, 4, 5].map(function (n) { return { value: n, label: 'Zone ' + n }; }), small: true }),
        h('p', { className: 'meta ng-muted ng-num' }, HR_ZONE_NAMES[s.zone - 1] + ' · ' + Math.round(maxHr * z.from) + '–' + Math.round(maxHr * z.to) + ' bpm'));
    } else if (s.goal === 'intervals') {
      var tot = s.rounds * (s.work + s.rest) - s.rest;
      value = h('div', { className: 'ng-goalval is-grid' },
        h(OptionRow, { label: 'Arbeit' }, h(Stepper, { compact: true, label: 'Arbeit', value: s.work, min: 5, onStep: function (d) { set('work', Math.max(5, s.work + d * 5)); } }, h('span', { className: 'ng-num ng-stepper-num' }, s.work + ' s'))),
        h(OptionRow, { label: 'Pause' }, h(Stepper, { compact: true, label: 'Pause', value: s.rest, min: 0, onStep: function (d) { set('rest', Math.max(0, s.rest + d * 5)); } }, h('span', { className: 'ng-num ng-stepper-num' }, s.rest + ' s'))),
        h(OptionRow, { label: 'Runden' }, h(Stepper, { compact: true, label: 'Runden', value: s.rounds, min: 1, onStep: function (d) { set('rounds', Math.max(1, s.rounds + d)); } }, h('span', { className: 'ng-num ng-stepper-num' }, s.rounds))),
        h('p', { className: 'meta ng-muted ng-num' }, 'insgesamt ' + fmtSec(tot)));
    } else if (s.goal === 'laps') {
      value = h('div', { className: 'ng-goalval' },
        h(Stepper, { label: 'Bahnen', value: s.laps, min: 1, onStep: function (d) { set('laps', Math.max(1, s.laps + d * 2)); } },
          h('span', { className: 'numeral-l ng-num' }, s.laps), h('span', { className: 'ng-goalval-unit' }, ' Bahnen')),
        h('p', { className: 'meta ng-muted ng-num' }, formatNumber(s.laps * s.pool / 1000, 2) + ' km im ' + s.pool + '-m-Becken'));
    } else {
      value = h('p', { className: 'ng-goalval-open meta ng-muted' }, 'Ohne Vorgabe. Du beendest, wann du willst.');
    }
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: true, wz: 'title', title: TYPE_META[type].label, onBack: p.onBack, right: h(SensorPill, { kind: 'hr', state: sensors.hr, value: sensors.bpm, onPress: p.onSensor }) }),
      p.unit ? h(GoalBanner, { unit: p.unit, onInfo: p.onInfo }) : null,
      MODES[type] ? h(Segmented, { label: 'Ort', value: s.mode, options: MODES[type], onChange: function (v) { set('mode', v); } }) : null,
      type === 'swim' ? h(Segmented, { label: 'Becken', value: s.pool, options: [{ value: 25, label: 'Becken 25 m' }, { value: 50, label: 'Becken 50 m' }], onChange: function (v) { set('pool', v); } }) : null,
      type === 'other' ? h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Name'), h('input', { className: 'ng-input', value: s.name, placeholder: 'z. B. Klettern', onChange: function (e) { set('name', e.target.value); } })) : null,
      outdoor ? h(MapPreview, { accuracy: sensors.gpsAcc || 4 }) : (MODES[type] ? h('div', { className: 'ng-material ng-tnote' }, h(Icon, { name: 'info', size: 18 }), h('span', null, type === 'bike' ? 'Drinnen gibt es keine Route. Geschwindigkeit kommt vom Sensor oder du trägst sie am Ende ein.' : 'Distanz aus dem Schrittzähler. Am Ende kannst du sie korrigieren.')) : null),
      h('section', { className: 'ng-material ng-setgoal', 'aria-label': 'Ziel' },
        h(SectionHead, { title: 'Ziel' }),
        p.unit ? h('p', { className: 'meta ng-muted' }, 'Vorgegeben vom Plan') : h(ChipRow, { wrap: true, label: 'Zielart', value: s.goal, options: goals.map(function (g) { return { value: g, label: GOAL_LABEL[g] }; }), onChange: function (v) { set('goal', v); } }),
        p.unit ? null : value),
      h('section', { className: 'ng-material ng-opts', 'aria-label': 'Optionen' },
        h(OptionRow, { label: 'Ansagen' }, h(Segmented, { small: true, label: 'Ansagen', value: s.announce, options: [{ value: 'off', label: 'Aus' }, { value: 'km', label: 'Jeder km' }, { value: '5min', label: 'Alle 5 min' }], onChange: function (v) { set('announce', v); }, style: { width: 196 } })),
        h(OptionRow, { label: 'Zonen-Hinweis', sub: 'Haptik beim Verlassen' }, h(Toggle, { label: 'Zonen-Hinweis', on: s.zoneHint, onChange: function (v) { set('zoneHint', v); } })),
        outdoor ? h(OptionRow, { label: 'Auto-Pause', sub: 'Unter 1 km/h für 5 s' }, h(Toggle, { label: 'Auto-Pause', on: s.autoPause, onChange: function (v) { set('autoPause', v); } })) : null),
      h('div', { className: 'ng-dock' },
        h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function (e) { if (p.onStart) p.onStart(s, e.currentTarget); } }, h(Icon, { name: 'play', size: 18 }), p.unit ? (p.unit.action || START_LABEL[type]) : START_LABEL[type]),
        h('p', { className: 'meta ng-muted ng-num ng-dock-status' }, [sensors.hr === 'connected' ? 'Puls ' + sensors.bpm : SENSOR_TEXT.hr[sensors.hr], outdoor ? SENSOR_TEXT.gps[sensors.gps] : null].filter(Boolean).join(' · '))));
  }

  /* ========== Countdown ========== */
  function Countdown(p) {
    var st = useState(3), n = st[0];
    var fl = useState(false), fill = fl[0];
    var done = useRef(false);
    function finish() {
      if (done.current) return; done.current = true;
      if (prefersReduced()) { if (p.onDone) p.onDone(); return; }
      fl[1](true); setTimeout(function () { if (p.onDone) p.onDone(); }, 520);
    }
    useEffect(function () {
      if (n <= 0) { vibrate(30); finish(); return undefined; }
      vibrate(12);
      var t = setTimeout(function () { st[1](n - 1); }, 1000);
      return function () { clearTimeout(t); };
    }, [n]);
    var TICKS = 60, lit = Math.round(TICKS * Math.max(0, n) / 3);
    return h('button', { type: 'button', className: 'ng-countdown', onClick: finish, 'aria-label': 'Countdown, tippen zum Überspringen' },
      h('svg', { className: 'ng-cd-ring', viewBox: '0 0 300 300', 'aria-hidden': 'true' },
        Array.apply(null, Array(TICKS)).map(function (_, i) {
          var a = (i / TICKS) * Math.PI * 2 - Math.PI / 2, r1 = 128, r2 = i % 5 ? 138 : 142;
          return h('line', { key: i, x1: 150 + Math.cos(a) * r1, y1: 150 + Math.sin(a) * r1, x2: 150 + Math.cos(a) * r2, y2: 150 + Math.sin(a) * r2, className: cx('ng-cd-tick', i < lit && 'is-on') });
        })),
      h('span', { key: n, className: 'ng-cd-num ng-num' }, n > 0 ? n : 'Los'),
      h('span', { className: 'ng-cd-hint meta' }, 'Tippen zum Überspringen'),
      h('span', { className: 'ng-cd-fill', style: { transform: fill ? 'scale(1)' : 'scale(0)', opacity: fill ? 1 : 0 } }));
  }

  /* ========== Cardio-Live ========== */
  function ZoneMeter(p) {
    var z = p.zone || 0;
    return h('div', { className: 'ng-zmeter', role: 'img', 'aria-label': z ? 'Zone ' + z + ', ' + HR_ZONE_NAMES[z - 1] : 'unter Zone 1' },
      [1, 2, 3, 4, 5].map(function (i) { return h('span', { key: i, className: cx('ng-zmeter-seg', i === z && 'is-on'), style: { background: i === z ? HR_ZONE_COLORS[i - 1] : undefined } }); }));
  }
  function Spark(p) {
    var v = p.values || [], W = p.width || 300, H = p.height || 44;
    if (v.length < 2) return h('div', { style: { height: H } });
    var lo = Math.min.apply(null, v) - 4, hi = Math.max.apply(null, v) + 4;
    var d = v.map(function (x, i) { return (i ? 'L' : 'M') + (i / (v.length - 1) * W).toFixed(1) + ' ' + (H - (x - lo) / (hi - lo) * H).toFixed(1); }).join(' ');
    return h('svg', { width: '100%', height: H, viewBox: '0 0 ' + W + ' ' + H, preserveAspectRatio: 'none', className: 'ng-spark', 'aria-hidden': 'true' },
      h('path', { d: d, pathLength: 1, className: 'ng-spark-line', fill: 'none', stroke: p.color || 'var(--copper)', strokeWidth: 2, vectorEffect: 'non-scaling-stroke', strokeLinejoin: 'round' }));
  }
  function HeartBeat(p) {
    var beat = p.bpm ? 60 / p.bpm : 1;
    return h('span', { className: cx('ng-heart', p.className), style: { animationDuration: beat.toFixed(2) + 's', animationPlayState: p.paused ? 'paused' : 'running' } }, h(Icon, { name: 'heart-fill', size: p.size || 22 }));
  }
  function LiveTile(p) {
    return h('div', { className: 'ng-ltile' }, h('span', { className: 'meta ng-muted' }, p.label), h('span', { className: 'ng-ltile-val ng-num' }, p.value, p.unit ? h('span', { className: 'ng-ltile-unit' }, ' ' + p.unit) : null));
  }
  function ZoneTimes(p) {
    var secs = p.seconds || [0, 0, 0, 0, 0], top = Math.max.apply(null, secs.concat([1]));
    return h('div', { className: 'ng-ztimes', role: 'list' }, [4, 3, 2, 1, 0].map(function (i) {
      return h('div', { key: i, className: 'ng-ztime', role: 'listitem', style: { '--i': 4 - i } },
        h('span', { className: 'ng-ztime-lab' }, h('span', { className: 'ng-vital-label' }, 'Z' + (i + 1)), h('span', { className: 'meta ng-muted' }, HR_ZONE_NAMES[i])),
        h('span', { className: 'ng-zrow-track' }, h('span', { className: 'ng-zrow-fill', style: { background: HR_ZONE_COLORS[i], transform: 'scaleX(' + (secs[i] / top).toFixed(3) + ')' } })),
        h('span', { className: 'ng-ztime-val ng-num' }, secs[i] >= 3600 ? Math.floor(secs[i] / 3600) + ':' + ('0' + Math.floor(secs[i] % 3600 / 60)).slice(-2) + '\u00a0h' : fmtSec(secs[i])));
    }));
  }
  function RouteMap(p) {
    var pts = p.points || [];
    if (pts.length < 2) return h('div', { className: 'ng-route is-empty' }, h('span', { className: 'meta ng-muted' }, p.empty || 'Die Route erscheint, sobald du dich bewegst.'));
    var xs = pts.map(function (q) { return q[0]; }), ys = pts.map(function (q) { return q[1]; });
    var x0 = Math.min.apply(null, xs), x1 = Math.max.apply(null, xs), y0 = Math.min.apply(null, ys), y1 = Math.max.apply(null, ys);
    var W = 320, H = p.height || 200, pad = 18, k = Math.min((W - 2 * pad) / ((x1 - x0) || 1), (H - 2 * pad) / ((y1 - y0) || 1));
    function X(x) { return pad + (x - x0) * k + ((W - 2 * pad) - (x1 - x0) * k) / 2; }
    function Y(y) { return pad + (y - y0) * k + ((H - 2 * pad) - (y1 - y0) * k) / 2; }
    var segs = [];
    for (var i = 1; i < pts.length; i++) segs.push(h('line', { key: i, x1: X(pts[i - 1][0]), y1: Y(pts[i - 1][1]), x2: X(pts[i][0]), y2: Y(pts[i][1]), stroke: HR_ZONE_COLORS[Math.max(0, (pts[i][2] || 1) - 1)], strokeWidth: 4, strokeLinecap: 'round' }));
    var last = pts[pts.length - 1];
    return h('div', { className: cx('ng-route', p.live && 'is-live'), role: 'img', 'aria-label': 'Route, nach Pulszone eingefärbt' },
      h('svg', { viewBox: '0 0 ' + W + ' ' + H, width: '100%', height: H, 'aria-hidden': 'true' }, segs,
        h('circle', { cx: X(pts[0][0]), cy: Y(pts[0][1]), r: 4, fill: 'var(--ink)' }),
        p.live ? h('circle', { cx: X(last[0]), cy: Y(last[1]), r: 6, fill: 'var(--gold)', className: 'ng-route-now' }) : null));
  }
  function SplitList(p) {
    var sp = p.splits || [];
    if (!sp.length) return h('p', { className: 'meta ng-muted' }, 'Splits erscheinen nach dem ersten Kilometer.');
    var best = 0; sp.forEach(function (s, i) { if (s.sec < sp[best].sec) best = i; });
    return h('div', { className: 'ng-splits', role: 'table', 'aria-label': 'Kilometer-Splits' },
      h('div', { className: 'ng-splitrow is-h meta ng-muted', role: 'row' }, h('span', null, 'km'), h('span', null, 'Pace'), h('span', null, 'Puls'), p.elev ? h('span', null, 'Höhe') : null),
      sp.map(function (s, i) {
        return h('div', { key: i, className: 'ng-splitrow', role: 'row' },
          h('span', { className: 'ng-num' }, s.km),
          h('span', { className: 'ng-num ng-strong' }, fmtPace(s.sec), i === best && sp.length > 1 ? h('span', { className: 'ng-badge is-gold' }, 'Schnellster') : null),
          h('span', { className: 'ng-num' }, s.hr ? s.hr : '–'),
          p.elev ? h('span', { className: 'ng-num' }, (s.elev > 0 ? '+' : (s.elev < 0 ? '−' : '')) + Math.abs(s.elev || 0) + ' m') : null);
      }));
  }

  function LiveReadout(p) {
    var L = p.live, g = (L.goal || {}).type || 'open';
    if (g === 'intervals' && L.interval) {
      var iv = L.interval, work = iv.phase === 'work';
      var lab = iv.phase === 'warm' ? 'Einlaufen' : (iv.phase === 'cool' ? 'Auslaufen' : (work ? '▲ Runde ' + iv.rep + ' von ' + iv.reps + ' · ' + (iv.workLabel || 'Belastung') : '▼ Pause · ' + (iv.restLabel || 'Trab')));
      return h('div', { className: cx('ng-readout', work && 'is-work') },
        h('span', { className: 'ng-readout-label callout' }, lab),
        h('span', { className: 'ng-readout-big ng-num' }, iv.remainText || fmtSec(iv.remain)),
        h('span', { className: 'ng-readout-unit meta' }, iv.remainUnit || (work ? 'bis zur Pause' : 'bis es weitergeht')),
        h('div', { className: 'ng-reps', 'aria-hidden': 'true' }, Array.apply(null, Array(iv.reps)).map(function (_, i) {
          var dn = i < iv.rep - 1 || (i === iv.rep - 1 && !work && iv.phase !== 'warm'), cur = i === iv.rep - 1 && work;
          return h('span', { key: i, className: cx('ng-trep', dn && 'is-done', cur && 'is-cur') }, cur ? h('span', { style: { transform: 'scaleX(' + clamp01(iv.progress || 0).toFixed(3) + ')' } }) : null);
        })),
        iv.check ? h('span', { className: cx('ng-readout-check callout', !iv.check.ok && 'is-off') }, (iv.check.ok ? '✓ ' : '! ') + iv.check.text) : null);
    }
    if (g === 'zone') {
      var inZ = L.zone === L.goal.zone;
      return h('div', { className: 'ng-readout' },
        h('span', { className: 'ng-readout-label callout' }, 'Zone ' + L.goal.zone + ' · ' + HR_ZONE_NAMES[L.goal.zone - 1]),
        h('span', { className: 'ng-readout-big ng-num' }, L.hr, h('span', { className: 'ng-readout-u' }, ' bpm')),
        h('span', { className: cx('ng-readout-check callout', !inZ && 'is-off') }, inZ ? '✓ Im Zielbereich' : (L.zone < L.goal.zone ? '↑ Etwas schneller' : '↓ Etwas ruhiger')));
    }
    if (g === 'laps') {
      return h('div', { className: 'ng-readout' },
        h('span', { className: 'ng-readout-label callout' }, 'Bahnen'),
        h('button', { type: 'button', className: 'ng-lapbtn', onClick: p.onLap, 'aria-label': 'Bahn zählen' }, h('span', { className: 'ng-readout-big ng-num' }, L.laps || 0), h('span', { className: 'callout' }, '+1')),
        h('span', { className: 'ng-readout-unit meta ng-num' }, 'von ' + L.goal.value));
    }
    var dist = g === 'distance', time = g === 'time';
    var prog = dist ? L.distance / L.goal.value : (time ? L.elapsed / (L.goal.value * 60) : 0);
    return h('div', { className: 'ng-readout' },
      h('span', { className: 'ng-readout-label callout' }, dist ? 'Distanz' : (time ? 'Aktive Zeit' : (L.distance > 0 ? 'Distanz' : 'Aktive Zeit'))),
      h('span', { className: 'ng-readout-big ng-num' }, dist || (!time && L.distance > 0) ? formatNumber(L.distance, 2) : fmtSec(L.elapsed), dist || (!time && L.distance > 0) ? h('span', { className: 'ng-readout-u' }, ' km') : null),
      dist || time ? h('div', { className: 'ng-readout-prog' }, h('span', { style: { transform: 'scaleX(' + clamp01(prog).toFixed(3) + ')' } })) : null,
      dist || time ? h('span', { className: 'ng-readout-unit meta ng-num' }, prog >= 1 ? 'Ziel erreicht' : (dist ? 'von ' + formatNumber(L.goal.value, 1) + ' km' : 'von ' + L.goal.value + ' min')) : null);
  }

  function CardioLive(p) {
    var L = p.live || {};
    var pg = useState(0), page = pg[0];
    var lk = useState(false), locked = lk[0];
    var pagesRef = useRef(null);
    function onScroll(e) { var el = e.currentTarget; var i = Math.round(el.scrollLeft / (el.clientWidth || 1)); if (i !== page) pg[1](i); }
    function go(i) { var el = pagesRef.current; if (el) el.scrollTo({ left: i * el.clientWidth, behavior: 'smooth' }); }
    var meta = TYPE_META[L.type] || TYPE_META.run;
    var tiles;
    if (L.type === 'bike') tiles = [['Gesamtzeit', fmtSec(L.total)], ['Tempo', formatNumber(L.speed || 0, 1), 'km/h'], ['Ø Tempo', formatNumber(L.avgSpeed || 0, 1), 'km/h'], ['Höhe', '+' + Math.round(L.elev || 0), 'm']];
    else if (L.type === 'walk') tiles = [['Gesamtzeit', fmtSec(L.total)], ['Pace', fmtPace(L.pace), '/km'], ['Schritte', formatNumber(L.steps || 0)], ['kcal', Math.round(L.kcal || 0)]];
    else if (L.type === 'swim') tiles = [['Gesamtzeit', fmtSec(L.total)], ['Pace', fmtPace(L.pace100), '/100 m'], ['kcal', Math.round(L.kcal || 0)]];
    else if (L.type === 'hiit') tiles = [['Gesamtzeit', fmtSec(L.total)], ['Spitze Runde', L.roundPeak || '–', 'bpm'], ['Ø Puls', L.hrAvg || '–', 'bpm'], ['kcal', Math.round(L.kcal || 0)]];
    else tiles = [['Gesamtzeit', fmtSec(L.total)], ['Pace', fmtPace(L.pace), '/km'], ['Ø Pace', fmtPace(L.avgPace), '/km'], ['kcal', Math.round(L.kcal || 0)], ['Höhe', '+' + Math.round(L.elev || 0), 'm'], ['Kadenz', L.cadence || '–', 'spm']];
    var hrOk = L.hrState === 'connected';
    var statusText = [L.mode === 'Draußen' && L.gpsAcc ? 'GPS · ±' + L.gpsAcc + ' m' : null, hrOk ? 'Puls verbunden' : (L.hrState === 'lost' ? 'Puls getrennt' : 'ohne Puls')].filter(Boolean).join(' · ');
    var z = L.zone || 0;
    var heartRow = h('div', { className: 'ng-livehr' },
      h('div', { className: 'ng-livehr-top' },
        h(HeartBeat, { bpm: hrOk ? L.hr : 0, paused: !hrOk || L.paused }),
        h('span', { className: 'ng-livehr-bpm ng-num' }, hrOk ? L.hr : '–', h('span', { className: 'ng-readout-u' }, ' bpm')),
        h('span', { className: 'callout ng-soft' }, z ? 'Zone ' + z + ' · ' + HR_ZONE_NAMES[z - 1] : 'unter Zone 1'),
        h('span', { className: 'meta ng-muted ng-num ng-livehr-avg' }, 'Ø ' + (L.hrAvg || '–') + ' · max ' + (L.hrMax || '–'))),
      h(ZoneMeter, { zone: z }),
      h(Spark, { values: L.hrSeries }));
    return h('div', { className: cx('ng-live-win', locked && 'is-locked') },
      h('header', { className: 'ng-live-head' },
        h(GlassButton, { label: 'Minimieren', icon: 'chevron-down', size: 44, onPress: p.onMinimize }),
        h('div', { className: 'ng-live-titles' },
          h('span', { className: 'headline' }, meta.label + (L.mode ? ' · ' + L.mode.toLowerCase() : '')),
          h('span', { className: 'meta ng-live-status' }, h('span', { className: cx('ng-sensor-dot', hrOk ? '' : 'is-warn') }), statusText)),
        h(GlassButton, { label: 'Sperren', icon: 'lock', size: 44, onPress: function () { lk[1](true); vibrate(20); } })),
      L.notice ? h('p', { className: 'ng-live-notice callout' }, L.notice) : null,
      h('div', { className: 'ng-live-dots', role: 'tablist', 'aria-label': 'Seiten' }, ['Übersicht', 'Puls & Zonen', 'Karte'].map(function (t, i) {
        return h('button', { key: i, type: 'button', role: 'tab', 'aria-selected': page === i ? 'true' : 'false', 'aria-label': t, className: cx('ng-live-dot', page === i && 'is-on'), onClick: function () { go(i); } });
      })),
      h('div', { ref: pagesRef, className: 'ng-live-pages', onScroll: onScroll },
        h('div', { className: 'ng-live-page' },
          h(LiveReadout, { live: L, onLap: p.onLap }),
          heartRow,
          h('div', { className: cx('ng-ltiles', tiles.length > 4 && 'is-six') }, tiles.map(function (t, i) { return h(LiveTile, { key: i, label: t[0], value: t[1], unit: t[2] }); })),
          L.lastSplit ? h('p', { className: 'ng-live-split meta ng-num' }, L.lastSplit) : null),
        h('div', { className: 'ng-live-page' },
          h('div', { className: 'ng-readout' },
            h('span', { className: 'ng-readout-label callout' }, z ? 'Zone ' + z + ' · ' + HR_ZONE_NAMES[z - 1] : 'Puls'),
            h('span', { className: 'ng-readout-big ng-num' }, hrOk ? L.hr : '–', h('span', { className: 'ng-readout-u' }, ' bpm'))),
          h(ZoneMeter, { zone: z }),
          h(ZoneTimes, { seconds: L.zoneSec }),
          h(Spark, { values: L.hrSeries, height: 70 })),
        h('div', { className: 'ng-live-page' },
          h(RouteMap, { points: L.route, live: true, height: 230, empty: L.mode === 'Laufband' ? 'Laufband: Distanz aus dem Schrittzähler, ohne Route.' : (L.mode === 'Indoor' ? 'Drinnen gibt es keine Route.' : null) }),
          h(SplitList, { splits: L.splits }))),
      h('div', { className: 'ng-live-ctrl' },
        h('div', { className: 'ng-hold' },
          h(GlassButton, { label: L.type === 'swim' ? 'Bahn plus' : 'Runde', size: 60, onPress: p.onLap }, h(Icon, { name: L.type === 'swim' ? 'plus' : 'flag', size: 22 })),
          h('span', { className: 'ng-hold-label meta' }, L.type === 'swim' ? 'Bahn +' : 'Runde')),
        h('button', { type: 'button', className: 'ng-live-pause ng-glass ng-spring', onClick: L.paused ? p.onResume : p.onPause, 'aria-label': L.paused ? 'Fortsetzen' : 'Pausieren' }, h(Icon, { name: L.paused ? 'play' : 'pause', size: 32 })),
        h(HoldButton, { size: 60, label: 'Halten', ariaLabel: 'Training beenden, gedrückt halten', onHold: p.onEnd })),
      L.toast ? h('div', { key: L.toast, className: 'ng-live-toast ng-glass callout ng-num', role: 'status' }, L.toast) : null,
      L.paused ? h('div', { className: 'ng-live-paused' },
        h('span', { className: 'callout ng-soft' }, L.autoPaused ? 'Auto-Pause' : 'Pausiert'),
        h('span', { className: 'ng-readout-big ng-num' }, fmtSec(L.elapsed)),
        h('span', { className: 'meta ng-muted' }, 'aktive Zeit'),
        h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: p.onResume }, h(Icon, { name: 'play', size: 18 }), 'Fortsetzen'),
        h(HoldButton, { size: 60, label: 'Halten zum Beenden', onHold: p.onEnd })) : null,
      locked ? h('div', { className: 'ng-live-lock' },
        h('span', { className: 'headline' }, 'Gesperrt'),
        h('span', { className: 'meta ng-muted' }, 'Alles ist gesperrt, das Training läuft weiter.'),
        h(HoldButton, { size: 64, ms: 1000, icon: 'lock', label: '1 s halten zum Entsperren', onHold: function () { lk[1](false); } })) : null);
  }

  /* ========== Abschluss ========== */
  var RPE_WORDS = ['Sehr leicht', 'Leicht', 'Leicht', 'Moderat', 'Moderat', 'Fordernd', 'Hart', 'Sehr hart', 'Sehr hart', 'Maximal'];
  function RpeScale(p) {
    return h('div', { className: 'ng-rpe' },
      h('div', { className: 'ng-rpe-row', role: 'radiogroup', 'aria-label': 'Wie anstrengend, 1 bis 10' }, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10].map(function (n) {
        return h('button', { key: n, type: 'button', role: 'radio', 'aria-checked': p.value === n ? 'true' : 'false', 'aria-label': n + ', ' + RPE_WORDS[n - 1], className: cx('ng-rpe-n ng-num', p.value === n && 'is-on', p.value && n < p.value && 'is-below'), onClick: function () { p.onChange(n); } }, n);
      })),
      h('span', { className: 'meta ng-muted' }, p.value ? RPE_WORDS[p.value - 1] : 'Tippe, wie anstrengend es war'));
  }
  function KeyStats(p) {
    return h('div', { className: cx('ng-keystats', p.className) }, (p.items || []).map(function (s, i) {
      return h('div', { key: i, className: 'ng-keystat' }, h('span', { className: 'meta ng-muted' }, s[0]), h('span', { className: 'ng-keystat-val ng-num' }, s[1], s[2] ? h('span', { className: 'ng-ltile-unit' }, ' ' + s[2]) : null));
    }));
  }
  function ConfirmDialog(p) {
    if (!p.open) return null;
    return h('div', { className: 'ng-confirm-scrim', onClick: p.onCancel },
      h('div', { className: 'ng-confirm ng-glass', role: 'alertdialog', 'aria-label': p.title, onClick: function (e) { e.stopPropagation(); } },
        h('span', { className: 'headline' }, p.title),
        p.text ? h('p', { className: 'ng-confirm-text' }, p.text) : null,
        h('div', { className: 'ng-confirm-btns' },
          p.single ? null : h('button', { type: 'button', className: 'ng-confirm-btn', onClick: p.onCancel }, p.cancelLabel || 'Abbrechen'),
          h('button', { type: 'button', className: cx('ng-confirm-btn', p.destructive ? 'is-danger' : 'is-strong'), onClick: p.onConfirm }, p.confirmLabel || 'OK'))));
  }
  function AiNote(p) {
    return h('section', { className: cx('ng-material ng-ainote', p.className), 'aria-label': 'Einordnung von AyriAI', 'aria-busy': p.loading ? 'true' : undefined },
      h('div', { className: 'ng-ainote-head' }, h(AiOrb, { size: 20 }), h('span', { className: 'callout' }, p.title || 'AyriAI')),
      p.loading ? h('div', { className: 'ng-skel' }, h('span', null), h('span', null), h('span', { style: { width: '60%' } })) : h('p', { className: 'ng-body' }, p.text),
      p.note ? h('p', { className: 'meta ng-muted' }, p.note) : null);
  }

  function WorkoutSummary(p) {
    var r = p.result || {}, d = p.data || {}, wk = d.week || {};
    var rp = useState(r.rpe || 0), cnt = useState(r.counts !== false), nt = useState(r.note || '');
    var ld = useState(true); useEffect(function () { var t = setTimeout(function () { ld[1](false); }, 1100); return function () { clearTimeout(t); }; }, []);
    var dc = useState(false), sh = useState(false);
    /* Rückfrage erst, wenn der Abschluss steht */
    useEffect(function () { if (!(r.durationSec < 60)) return undefined; var t = setTimeout(function () { sh[1](true); }, prefersReduced() ? 0 : 900); return function () { clearTimeout(t); }; }, []);
    var cardio = r.type !== 'strength';
    var key = cardio ? [['Dauer', fmtSec(r.durationSec)], r.distance ? ['Ø Pace', fmtPace(r.avgPace), '/km'] : ['kcal', Math.round(r.kcal || 0)], ['Ø Puls', r.hrAvg || '–', 'bpm']]
      : [['Dauer', fmtSec(r.durationSec)], ['Sätze', r.sets], ['Wdh.', r.reps]];
    var more = [];
    if (r.hrMax) more.push(['Max Puls', r.hrMax, 'bpm']);
    if (r.kcal && r.distance) more.push(['kcal', Math.round(r.kcal)]);
    if (r.elev) more.push(['Höhe', '+' + Math.round(r.elev), 'm']);
    if (r.cadence) more.push(['Kadenz', r.cadence, 'spm']);
    if (r.activeSec && r.activeSec !== r.durationSec) more.push(['Aktive Zeit', fmtSec(r.activeSec)]);
    if (r.hrRecovery) more.push(['Erholung', '−' + r.hrRecovery, 'bpm/min']);
    if (r.type === 'strength' && r.kcal) more.push(['kcal', Math.round(r.kcal)]);
    var weekAfter = (wk.done || 0) + (cnt[0] ? 1 : 0);
    var heroNum = cardio && r.distance ? r.distance : (r.volume || null);
    var counted = useCountUp(heroNum, 950);
    var hero = heroNum != null ? [cardio && r.distance ? formatNumber(counted, 2) : formatNumber(Math.round(counted)), cardio && r.distance ? 'km' : 'kg'] : [fmtSec(r.durationSec), ''];
    return h('div', { className: 'ng-win-col has-dock ng-summary' },
      h(TrHead, { kicker: ['Abgeschlossen', r.start + '–' + r.end], title: r.title }),
      h(TrHero, { className: (r.badges || []).length ? 'is-celebrate' : '', value: hero[0], unit: hero[1], lead: r.sentence }),
      h(KeyStats, { className: 'ng-trhero-stats', items: key }),
      (r.badges || []).length ? h('div', { className: 'ng-moments' }, r.badges.map(function (b, i) { return h(MomentCard, { key: i, className: 'is-reveal', moment: { icon: b.icon, kicker: b.icon === 'flag' ? 'Ziel der Einheit' : 'Bestwert', title: b.text.replace(/^Bestwert: /, '') } }); })) : null,
      r.route && r.route.length > 1 ? h(RouteMap, { points: r.route, height: 170 }) : null,
      more.length ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Kennzahlen' }, h(SectionHead, { title: 'Kennzahlen' }), h(KeyStats, { className: 'is-grid', items: more })) : null,
      r.zonesSec && r.zonesSec.reduce(function (a, b) { return a + b; }, 0) >= 60 ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Zeit in Zonen' }, h(SectionHead, { title: 'Zeit in Zonen' }), h(ZoneTimes, { seconds: r.zonesSec })) : null,
      r.splits && r.splits.length ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Splits' }, h(SectionHead, { title: 'Splits' }), h(SplitList, { splits: r.splits, elev: true })) : null,
      r.rounds && r.rounds.length ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Puls je Runde' }, h(SectionHead, { title: 'Puls je Runde' }),
        h('div', { className: 'ng-roundbars' }, r.rounds.map(function (v, i) { return h('span', { key: i, style: { '--i': i, height: Math.max(8, (v - 100) / 90 * 100) + '%' }, title: 'Runde ' + (i + 1) + ': ' + v + ' bpm' }); }))) : null,
      p.renderStrength ? p.renderStrength(r) : null,
      h(AiNote, { loading: ld[0], title: 'Einordnung', text: r.ai || r.rule }),
      r.kcal >= 400 && r.nutrition ? h('p', { className: 'ng-material ng-tnote' }, h(Icon, { name: 'ernaehrung', size: 18 }), h('span', null, r.nutrition)) : null,
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Dein Eindruck' },
        h(SectionHead, { title: 'Dein Eindruck' }),
        h(RpeScale, { value: rp[0], onChange: rp[1] }),
        h('textarea', { className: 'ng-input ng-textarea', placeholder: 'Notiz', rows: 2, value: nt[0], onChange: function (e) { nt[1](e.target.value); }, 'aria-label': 'Notiz' })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Wochenziel' },
        h(OptionRow, { label: 'Zählt zum Wochenziel', sub: wk.paused ? 'Pause · zählt nicht gegen ein Ziel' : (cnt[0] ? 'Danach ' + weekAfter + ' von ' + wk.goal + ' Einheiten' : 'Bleibt bei ' + wk.done + ' von ' + wk.goal) },
          h(Toggle, { label: 'Zählt zum Wochenziel', on: cnt[0], onChange: cnt[1] }))),
      (r.corrections || []).length ? h(Disclosure, { title: 'Werte korrigieren' }, r.corrections.map(function (c, i) {
        return h('label', { key: i, className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, c.label), h('input', { className: 'ng-input ng-num', defaultValue: c.value, inputMode: 'decimal' }));
      })) : null,
      h('button', { type: 'button', className: 'ng-textbtn callout is-danger ng-sum-discard', onClick: function () { dc[1](true); } }, 'Training verwerfen'),
      h('div', { className: 'ng-dock' },
        h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () { if (p.onSave) p.onSave({ rpe: rp[0], counts: cnt[0], note: nt[0] }); } }, h(Icon, { name: 'check', size: 18, strokeWidth: 2.4 }), 'Training sichern')),
      h(ConfirmDialog, { open: dc[0], title: 'Training verwerfen?', text: 'Die Aufzeichnung wird gelöscht und zählt nicht.', destructive: true, confirmLabel: 'Verwerfen', onCancel: function () { dc[1](false); }, onConfirm: function () { dc[1](false); if (p.onDiscard) p.onDiscard(); } }),
      h(ConfirmDialog, { open: sh[0], title: 'Verwerfen?', text: 'Das Training war kürzer als eine Minute.', destructive: true, confirmLabel: 'Verwerfen', cancelLabel: 'Trotzdem sichern', onCancel: function () { sh[1](false); }, onConfirm: function () { sh[1](false); if (p.onDiscard) p.onDiscard(); } }));
  }

  /* ========== Kraft-Live ========== */
  function kgText(kg, bw) { return bw ? (kg ? '+' + formatNumber(kg, kg % 1 ? 1 : 0) + ' kg' : 'Körpergewicht') : formatNumber(kg, kg % 1 ? 1 : 0) + ' kg'; }
  function setsDone(ex) { return (ex.sets || []).filter(function (s) { return s.done; }).length; }
  function exSummary(ex) {
    var d = (ex.sets || []).filter(function (s) { return s.done; });
    if (!d.length) return 'geplant ' + ex.sets.length + ' × ' + (ex.sets[0] ? ex.sets[0].reps : ex.reps) + (ex.bodyweight ? '' : ' · ' + kgText(ex.sets[0] ? ex.sets[0].kg : ex.kg));
    var top = Math.max.apply(null, d.map(function (s) { return s.kg; }));
    return d.length + (d.length === 1 ? ' Satz · ' : ' Sätze · ') + (ex.bodyweight && !top ? 'Körpergewicht' : kgText(top, ex.bodyweight)) + ' · ' + d.reduce(function (a, s) { return a + s.reps; }, 0) + ' Wdh.';
  }

  function SetTable(p) {
    var ex = p.exercise, cur = p.current;
    return h('div', { className: 'ng-sets', role: 'table', 'aria-label': 'Sätze ' + ex.name },
      h('div', { className: 'ng-sets-h meta ng-muted', role: 'row' }, h('span', null, 'Satz'), h('span', null, ex.bodyweight ? 'Zusatz kg' : 'kg'), h('span', null, 'Wdh.')),
      ex.sets.map(function (s, i) {
        if (s.done) {
          return h('button', { key: i, type: 'button', className: cx('ng-set is-done', s.pr && 'is-pr'), role: 'row', onClick: function () { p.onUndo(i); }, 'aria-label': 'Satz ' + (i + 1) + ' erledigt, ' + kgText(s.kg, ex.bodyweight) + ', ' + s.reps + ' Wiederholungen. Tippen macht rückgängig' },
            h('span', { className: 'ng-set-n' }, h(Icon, { name: 'check', size: 14, strokeWidth: 2.6 })),
            h('span', { className: cx('ng-num', s.pr && p.flash === i && 'ng-pr-flash') }, ex.bodyweight && !s.kg ? '–' : formatNumber(s.kg, s.kg % 1 ? 1 : 0)),
            h('span', { className: 'ng-num' }, s.reps));
        }
        if (i === cur) {
          return h('div', { key: i, className: 'ng-set is-cur', role: 'row' },
            h('span', { className: 'ng-set-n ng-num' }, i + 1),
            h(Stepper, { compact: true, label: 'Gewicht', value: s.kg, min: 0, onStep: function (d) { p.onStep(i, 'kg', d); } }, h('span', { className: 'ng-num ng-stepper-num' }, formatNumber(s.kg, s.kg % 1 ? 1 : 0))),
            h(Stepper, { compact: true, label: 'Wiederholungen', value: s.reps, min: 1, onStep: function (d) { p.onStep(i, 'reps', d); } }, h('span', { className: 'ng-num ng-stepper-num' }, s.reps)));
        }
        return h('div', { key: i, className: 'ng-set is-next', role: 'row' },
          h('span', { className: 'ng-set-n ng-num' }, i + 1),
          h('span', { className: 'ng-num' }, ex.bodyweight && !s.kg ? '–' : formatNumber(s.kg, s.kg % 1 ? 1 : 0)),
          h('span', { className: 'ng-num' }, s.reps));
      }),
      h('button', { type: 'button', className: 'ng-textbtn callout ng-sets-add', onClick: p.onAddSet }, h(Icon, { name: 'plus', size: 15, strokeWidth: 2.2 }), 'Satz'));
  }

  function ExercisePicker(p) {
    var q = useState(''), query = q[0].trim().toLowerCase();
    var groups = (p.templates || []).map(function (t) { return { name: t.name, items: t.exercises.map(function (e) { return e.name; }).filter(function (n) { return !query || n.toLowerCase().indexOf(query) >= 0; }) }; }).filter(function (g) { return g.items.length; });
    return h('div', { className: 'ng-picksheet ng-glass', role: 'dialog', 'aria-label': 'Übung hinzufügen' },
      h('div', { className: 'ng-row-between' }, h('span', { className: 'headline' }, 'Übung hinzufügen'), h(GlassButton, { label: 'Schließen', icon: 'close', size: 36, onPress: p.onClose })),
      h('label', { className: 'ng-search' }, h(Icon, { name: 'search', size: 17 }), h('input', { className: 'ng-input is-bare', autoFocus: true, placeholder: 'Suchen oder neue Übung', value: q[0], onChange: function (e) { q[1](e.target.value); } })),
      q[0].trim() ? h('button', { type: 'button', className: 'ng-pick-free', onClick: function () { p.onPick(q[0].trim()); } }, h(Icon, { name: 'plus', size: 16 }), '„' + q[0].trim() + '“ hinzufügen') : null,
      h('div', { className: 'ng-pick-list' }, groups.map(function (g) {
        return h('div', { key: g.name, className: 'ng-pick-group' }, h('span', { className: 'meta ng-muted' }, 'Aus ' + g.name),
          g.items.map(function (n) { return h('button', { key: n, type: 'button', className: 'ng-pick-item', onClick: function () { p.onPick(n); } }, n); }));
      })));
  }

  function StrengthLive(p) {
    var S = p.session || {}, exs = S.exercises || [];
    var total = exs.reduce(function (a, e) { return a + e.sets.length; }, 0), done = exs.reduce(function (a, e) { return a + setsDone(e); }, 0);
    var ci = S.cur, ex = exs[ci];
    var curSet = ex ? ex.sets.findIndex(function (s) { return !s.done; }) : -1;
    var allDone = total > 0 && done === total;
    var pk = useState(false), mn = useState(-1);
    var lk = useState(false), locked = lk[0];
    var hrOk = S.hrState === 'connected', hr = Math.round(S.hr || 0);
    var restT = S.rest;
    var dock;
    if (restT && restT.left > 0) {
      dock = h('div', { className: 'ng-restbar ng-glass', role: 'timer', 'aria-label': 'Pause' },
        h('div', { className: 'ng-row-between' },
          h('span', { className: 'ng-rest-time ng-num' }, h('span', { className: 'meta ng-muted' }, 'Pause '), fmtSec(restT.left)),
          h('span', { className: 'meta ng-num', style: { color: restT.recovered ? 'var(--jade-light)' : 'var(--ink-soft)' } }, 'Puls ' + restT.from + ' → ' + hr + (restT.recovered ? ' · ✓ erholt' : ''))),
        h('div', { className: 'ng-rest-prog' }, h('span', { style: { transform: 'scaleX(' + clamp01(1 - restT.left / restT.total).toFixed(3) + ')' } })),
        h('div', { className: 'ng-rest-btns' },
          h('button', { type: 'button', className: 'ng-tchip callout', onClick: p.onRestAdd }, '+30 s'),
          h('button', { type: 'button', className: 'ng-tchip callout', onClick: p.onRestSkip }, 'Überspringen')));
    } else if (S.restOver) {
      dock = h('button', { type: 'button', className: 'ng-restover callout', onClick: p.onRestSkip }, h(Icon, { name: 'check', size: 16, strokeWidth: 2.4 }), 'Pause vorbei – nächster Satz');
    } else {
      dock = h('div', { className: 'ng-sdock' },
        h('button', { type: 'button', className: 'ng-goldbtn is-big ng-sdock-main', disabled: !ex || curSet < 0, onClick: p.onSetDone },
          h(Icon, { name: 'check', size: 18, strokeWidth: 2.4 }), 'Satz fertig', h('span', { className: 'ng-goldbtn-sub ng-num' }, 'Pause ' + fmtSec(S.restDefault || 90))),
        h('div', { className: 'ng-sdock-row' },
          h('button', { type: 'button', className: 'ng-tchip callout', onClick: p.onAddSet, disabled: !ex }, h(Icon, { name: 'plus', size: 15, strokeWidth: 2.2 }), 'Satz'),
          h('button', { type: 'button', className: 'ng-tchip callout', onClick: function () { pk[1](true); } }, h(Icon, { name: 'plus', size: 15, strokeWidth: 2.2 }), 'Übung'),
          h(HoldButton, { size: 44, label: null, ariaLabel: 'Training beenden, gedrückt halten', onHold: p.onEnd })));
    }
    return h('div', { className: cx('ng-live-win is-strength', locked && 'is-locked') },
      h('header', { className: 'ng-live-head' },
        h(GlassButton, { label: 'Minimieren', icon: 'chevron-down', size: 44, onPress: p.onMinimize }),
        h('div', { className: 'ng-live-titles' },
          h('span', { className: 'headline', 'data-wz': 'title' }, S.title || 'Kraft'),
          h('span', { className: 'meta ng-muted ng-num ng-live-status' }, h(HeartBeat, { bpm: hrOk ? hr : 0, size: 13, paused: !hrOk }), fmtSec(S.elapsed) + ' · ' + done + ' von ' + total + ' Sätzen')),
        h(GlassButton, { label: 'Sperren', icon: 'lock', size: 44, onPress: function () { lk[1](true); } })),
      exs.length ? h('div', { className: 'ng-exsegs', 'aria-hidden': 'true' }, exs.map(function (e, i) {
        var f = setsDone(e) / (e.sets.length || 1);
        return h('span', { key: i, className: cx('ng-exseg', f >= 1 && 'is-done', i === ci && 'is-cur') }, h('span', { style: { transform: 'scaleX(' + f.toFixed(3) + ')' } }));
      })) : null,
      h('div', { className: 'ng-slive-scroll' },
        !exs.length ? h(EmptyState, { icon: 'training', title: 'Los geht’s', text: 'Füge deine erste Übung hinzu.', action: 'Übung hinzufügen', onAction: function () { pk[1](true); } }) :
          allDone ? h(EmptyState, { icon: 'check', title: 'Geschafft', text: 'Alle Sätze erledigt. Halte unten rechts, um zu beenden.' }) :
            h('section', { className: 'ng-material ng-curex', 'aria-label': 'Aktuelle Übung' },
              h('div', { className: 'ng-row-between' },
                h('span', { className: 'meta ng-soft ng-num' }, 'Übung ' + (ci + 1) + ' von ' + exs.length + ' · Satz ' + (curSet + 1) + ' von ' + ex.sets.length),
                h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': 'Menü', onClick: function () { mn[1](mn[0] === ci ? -1 : ci); } }, h(Icon, { name: 'dots', size: 20, strokeWidth: 2.6 }))),
              h('h2', { className: 'ng-curex-name' }, ex.name),
              h('p', { className: 'meta ng-muted ng-num' }, ex.last ? 'Letztes Mal ' + ex.last : 'Noch keine Referenz'),
              h(SetTable, { exercise: ex, current: curSet, flash: S.prFlash, onUndo: function (i) { p.onUndo(ci, i); }, onStep: function (i, f, d) { p.onStep(ci, i, f, d); }, onAddSet: p.onAddSet })),
        exs.length ? h('section', { className: 'ng-material ng-hrcard', 'aria-label': 'Puls' },
          hrOk ? [
            h('div', { key: 'a', className: 'ng-livehr-top' }, h(HeartBeat, { bpm: hr }), h('span', { className: 'ng-livehr-bpm ng-num' }, hr, h('span', { className: 'ng-readout-u' }, ' bpm')),
              h('span', { className: 'callout ng-soft' }, S.zone ? 'Zone ' + S.zone + ' · ' + HR_ZONE_NAMES[S.zone - 1] : 'unter Zone 1'),
              S.peakLast ? h('span', { className: 'meta ng-muted ng-num ng-livehr-avg' }, 'Spitze letzter Satz ' + S.peakLast) : null),
            h(Spark, { key: 'b', values: S.hrSeries, height: 40 }),
            h('p', { key: 'c', className: 'meta ng-muted ng-num' }, [S.dropAvg ? 'Puls fällt in Pausen im Schnitt um ' + S.dropAvg + ' bpm' : null, 'Volumen ' + formatNumber(S.volume || 0) + ' kg', Math.round(S.kcal || 0) + ' kcal'].filter(Boolean).join(' · '))
          ] : h('button', { type: 'button', className: 'ng-linkrow', onClick: p.onSensor }, h('span', { className: 'meta' }, 'Kein Puls verbunden – tippen zum Verbinden'), h(Icon, { name: 'chevron', size: 16 }))) : null,
        exs.length ? h('section', { className: 'ng-material ng-exlist', 'aria-label': 'Übungen' },
          h(SectionHead, { title: 'Übungen' }),
          exs.map(function (e, i) {
            var f = setsDone(e) >= e.sets.length, cur = i === ci;
            return h('div', { key: e.name + i, className: cx('ng-exrow', f && 'is-done', cur && 'is-cur') },
              h('button', { type: 'button', className: 'ng-exrow-main', onClick: function () { p.onSelect(i); } },
                h('span', { className: 'ng-exrow-n ng-num' }, f ? h(Icon, { name: 'check', size: 13, strokeWidth: 2.6 }) : i + 1),
                h('span', { className: 'ng-wrow-text' },
                  h('span', { className: 'ng-wrow-title' }, e.name, e.sets.some(function (s) { return s.pr; }) ? h('span', { className: 'ng-badge is-gold' }, 'Bestwert') : null),
                  h('span', { className: 'meta ng-muted ng-num' }, exSummary(e)))),
              h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': 'Menü ' + e.name, onClick: function () { mn[1](mn[0] === i ? -1 : i); } }, h(Icon, { name: 'dots', size: 18, strokeWidth: 2.6 })),
              mn[0] === i ? h('div', { className: 'ng-exmenu ng-glass', role: 'menu' },
                [['Jetzt machen', 'now'], ['Nach oben', 'up'], ['Nach unten', 'down'], ['Entfernen', 'remove']].map(function (a) {
                  return h('button', { key: a[1], type: 'button', role: 'menuitem', className: cx('ng-exmenu-item', a[1] === 'remove' && 'is-danger'), onClick: function () { mn[1](-1); p.onMenu(i, a[1]); } }, a[0]);
                })) : null);
          }),
          h('button', { type: 'button', className: 'ng-textbtn callout', onClick: function () { pk[1](true); } }, h(Icon, { name: 'plus', size: 15, strokeWidth: 2.2 }), 'Übung')) : null),
      h('div', { className: 'ng-sdock-wrap' }, dock),
      pk[0] ? h('div', { className: 'ng-confirm-scrim is-bottom', onClick: function () { pk[1](false); } },
        h('div', { onClick: function (e) { e.stopPropagation(); } }, h(ExercisePicker, { templates: p.templates, onClose: function () { pk[1](false); }, onPick: function (n) { pk[1](false); p.onAddExercise(n); } }))) : null,
      locked ? h('div', { className: 'ng-live-lock' },
        h('span', { className: 'headline' }, 'Gesperrt'),
        h('span', { className: 'meta ng-muted' }, 'Pausen-Timer und Puls laufen weiter.'),
        h(HoldButton, { size: 64, ms: 1000, icon: 'lock', label: '1 s halten zum Entsperren', onHold: function () { lk[1](false); } })) : null);
  }

  function StrengthSummaryParts(r) {
    if (r.type !== 'strength' || !r.exercises) return null;
    return h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Übungen' },
      h(SectionHead, { title: 'Übungen' }),
      r.exercises.filter(function (e) { return setsDone(e); }).map(function (e, i) {
        return h('div', { key: i, className: 'ng-sumex' },
          h('span', { className: 'ng-wrow-title' }, e.name, e.sets.some(function (s) { return s.pr; }) ? h('span', { className: 'ng-badge is-gold' }, 'Bestwert') : null),
          h('span', { className: 'meta ng-muted ng-num' }, e.sets.filter(function (s) { return s.done; }).map(function (s) { return (e.bodyweight && !s.kg ? 'KG' : formatNumber(s.kg, s.kg % 1 ? 1 : 0)) + ' × ' + s.reps; }).join(' · ')));
      }));
  }

  /* Unterzeile als Satz: „9 Wochen · 3 Läufe“ → „9 Wochen, 3 Läufe.“ (Mittelpunkte gehören in Kickerzeilen, nicht in Sätze) */
  function leadOf(s) { var x = String(s || '').split(' · ').join(', ').replace(/\s*·\s*/g, ', '); return x ? nb(x.replace(/[.,]?$/, '.')) : null; }
  /* ========== Ziele ========== */
  var PHASE_COLORS = ['rgba(224, 138, 90, .35)', 'rgba(224, 138, 90, .6)', 'var(--copper)', 'var(--gold-light)'];

  function GoalReview(p) {
    var r = p.review || {};
    return h('div', { className: 'ng-win-col has-dock' },
        h(TrHead, { kicker: 'Für dein Ziel', title: 'Schlüssel-Einheit geschafft.' }),
        h('p', { className: 'ng-page-lead ng-num ng-trlead' }, leadOf(r.sub)),
        h('div', { className: 'ng-review-fc' },
          h('span', { className: 'meta ng-muted' }, 'Prognose ' + (r.event || '')),
          h('div', { className: 'ng-review-row' },
            h('span', { className: 'ng-review-old ng-num' }, r.before),
            h(Icon, { name: 'chevron', size: 18 }),
            h('span', { className: 'numeral-xl ng-num ng-review-new' }, r.after)),
          h('span', { className: 'ng-tchip is-gold callout ng-num' }, r.diff)),
        h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Plan-Fortschritt' },
          h(SectionHead, { title: 'Woche ' + r.week + ' von ' + r.weeks }),
          h('div', { className: 'ng-urows' }, (r.units || []).map(function (u, i) { return h(UnitRow, { key: i, unit: u }); }))),
      r.ai ? h(AiNote, { title: 'AyriAI', text: r.ai }) : null,
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: p.onNext }, 'Weiter zur Zusammenfassung')));
  }

  var UNIT_STATE = { done: ['check', 'erledigt'], missed: ['close', 'verpasst'], today: [null, 'heute'], planned: [null, ''], moved: ['swap', 'verschoben'] };
  function UnitRow(p) {
    var u = p.unit, s = UNIT_STATE[u.state] || UNIT_STATE.planned;
    return h('div', { className: cx('ng-urow', 'is-' + u.state) },
      h('span', { className: 'ng-urow-day meta' }, u.day),
      h('span', { className: 'ng-wrow-text' },
        h('span', { className: 'ng-wrow-title' }, nb(u.title), u.race ? h('span', { className: 'ng-badge is-gold' }, 'Ziel') : null),
        u.detail || u.key ? h('span', { className: 'meta ng-muted ng-num ng-urow-detail' }, u.key ? h('span', { className: 'ng-badge' }, 'Schlüssel') : null, u.detail ? nb(u.detail) : null) : null),
      h('span', { className: 'ng-urow-state meta' }, s[0] ? h(Icon, { name: s[0], size: 14, strokeWidth: 2.4 }) : null, s[1]),
      u.info && p.onInfo ? h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': 'Erklärung', onClick: function () { p.onInfo(u); } }, h(Icon, { name: 'info', size: 16 })) : null);
  }

  /* --- Ziel anlegen --- */
  var GOAL_KINDS = [{ value: 'run', label: 'Lauf-Event', icon: 'run', sub: 'Distanz und Zielzeit' }, { value: 'strength', label: 'Kraft-Ziel', icon: 'training', sub: 'Übung, Gewicht, Wdh.' }, { value: 'custom', label: 'Eigenes', icon: 'flag', sub: 'z. B. 10 Klimmzüge' }];
  var RUN_DIST = [{ value: 5, label: '5 km' }, { value: 10, label: '10 km' }, { value: 21.1, label: 'Halb' }, { value: 42.2, label: 'Marathon' }, { value: 'own', label: 'Eigene' }];
  var WEEKDAYS = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
  function goalAssess(f) {
    if (f.kind === 'run') {
      var need = f.time, now = f.estimate;
      if (!now) return { label: 'Testlauf zuerst', tone: 'gold', text: 'Für eine Einschätzung fehlt ein schneller Lauf. Der Plan beginnt mit einem Testlauf in Woche 1.' };
      var gap = (now - need) / now;
      if (gap <= 0.03) return { label: 'Gut machbar', tone: 'jade', text: 'Deine Form reicht fast schon. Der Plan hält dich frisch bis zum Tag.' };
      if (gap <= 0.07) return { label: 'Ambitioniert · machbar', tone: 'gold', text: 'Knapp ' + Math.round(gap * 100) + ' % schneller als heute. Mit drei Läufen pro Woche realistisch.' };
      return { label: 'Sehr ambitioniert', tone: 'copper', text: 'Mehr als 7 % schneller als heute. Mehr Zeit oder eine leichtere Zielzeit machen es sicherer.', alt: true };
    }
    return { label: 'Ambitioniert · machbar', tone: 'gold', text: 'Etwa 2,5 kg pro Woche – das liegt an der oberen Grenze, aber im Rahmen.' };
  }

  function GoalForm(p) {
    var init = p.initial || {};
    var st = useState(assign({ kind: 'run', dist: 10, ownKm: 15, time: 3300, estimate: 3450, days: ['Di', 'Do', 'So'], ex: 'Bankdrücken', kg: 90, reps: 5, title: '', target: 10, today: 6, date: 'So, 6. Dez', dateLong: 'Sonntag, 6. Dezember', inDays: 30, name: 'Stadtlauf', calendar: true }, init)), f = st[0];
    function set(k, v) { var o = assign({}, f); o[k] = v; st[1](o); }
    var ds = useState(false);
    var km = f.dist === 'own' ? f.ownKm : f.dist;
    var valid = f.kind === 'run' ? f.days.length >= 2 : (f.kind === 'custom' ? !!f.title.trim() : true);
    var a = goalAssess(f);
    var body;
    if (f.kind === 'run') {
      body = [
        h('section', { key: 'd', className: 'ng-material ng-sum-card' }, h(SectionHead, { title: 'Distanz' }),
          h(ChipRow, { wrap: true, label: 'Distanz', value: f.dist, options: RUN_DIST, onChange: function (v) { set('dist', v); } }),
          f.dist === 'own' ? h(Stepper, { label: 'Eigene Distanz', value: f.ownKm, min: 1, max: 100, onStep: function (d) { set('ownKm', Math.min(100, Math.max(1, f.ownKm + d))); } }, h('span', { className: 'numeral-l ng-num' }, f.ownKm), h('span', { className: 'ng-goalval-unit' }, ' km')) : null),
        h('section', { key: 't', className: 'ng-material ng-sum-card' }, h(SectionHead, { title: 'Zielzeit unter' }),
          h(Stepper, { label: 'Zielzeit', value: f.time, onStep: function (d) { set('time', Math.max(600, f.time + d * 30)); } }, h('span', { className: 'numeral-l ng-num' }, fmtSec(f.time))),
          h('p', { className: 'meta ng-muted ng-num' }, 'Pace ' + fmtPace(f.time / km) + ' /km · Vorschlag etwa 5 % schneller als deine Schätzung von ' + fmtSec(f.estimate))),
        h('section', { key: 'w', className: 'ng-material ng-sum-card' }, h(SectionHead, { title: 'Lauftage' }),
          h(ChipRow, { multi: true, label: 'Lauftage', value: f.days, options: WEEKDAYS, onChange: function (v) { var a2 = f.days.indexOf(v) >= 0 ? f.days.filter(function (x) { return x !== v; }) : f.days.concat([v]); set('days', a2); } }),
          h('p', { className: 'meta ng-muted' }, f.days.length < 2 ? 'Mindestens zwei Lauftage' : 'Kraft bleibt Mo · Mi'))
      ];
    } else if (f.kind === 'strength') {
      body = [
        h('section', { key: 'e', className: 'ng-material ng-sum-card' }, h(SectionHead, { title: 'Übung' }),
          h(ChipRow, { wrap: true, label: 'Übung', value: f.ex, options: ['Bankdrücken', 'Kniebeugen', 'Kreuzheben', 'Klimmzüge', 'Andere …'], onChange: function (v) { set('ex', v); } })),
        h('section', { key: 'k', className: 'ng-material ng-sum-card' }, h(SectionHead, { title: 'Ziel' }),
          h(OptionRow, { label: 'Gewicht' }, h(Stepper, { compact: true, label: 'Gewicht', value: f.kg, min: 0, onStep: function (d) { set('kg', Math.max(0, f.kg + d * 2.5)); } }, h('span', { className: 'ng-num ng-stepper-num' }, formatNumber(f.kg, f.kg % 1 ? 1 : 0) + ' kg'))),
          h(OptionRow, { label: 'Wiederholungen' }, h(Stepper, { compact: true, label: 'Wiederholungen', value: f.reps, min: 1, max: 12, onStep: function (d) { set('reps', Math.min(12, Math.max(1, f.reps + d))); } }, h('span', { className: 'ng-num ng-stepper-num' }, f.reps))),
          h('p', { className: 'meta ng-muted ng-num' }, 'entspricht ca. ' + formatNumber(Math.round(f.kg * (1 + f.reps / 30) * 2) / 2, 1) + ' kg 1RM'))
      ];
    } else {
      body = [
        h('section', { key: 'c', className: 'ng-material ng-sum-card' }, h(SectionHead, { title: 'Dein Ziel' }),
          h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Titel'), h('input', { className: 'ng-input', placeholder: 'z. B. Klimmzüge am Stück', value: f.title, onChange: function (e) { set('title', e.target.value); } })),
          h(OptionRow, { label: 'Ziel' }, h(Stepper, { compact: true, label: 'Ziel', value: f.target, min: 1, max: 999, onStep: function (d) { set('target', Math.min(999, Math.max(1, f.target + d))); } }, h('span', { className: 'ng-num ng-stepper-num' }, f.target))),
          h(OptionRow, { label: 'Heute schaffe ich' }, h(Stepper, { compact: true, label: 'Heute', value: f.today, min: 0, max: 999, onStep: function (d) { set('today', Math.min(999, Math.max(0, f.today + d))); } }, h('span', { className: 'ng-num ng-stepper-num' }, f.today))))
      ];
    }
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { kicker: 'Ein Ziel mit Datum – AyriAI plant jede Woche darauf hin.', title: 'Neues Ziel', onClose: p.onClose }),
      h('div', { className: 'ng-kinds', role: 'radiogroup', 'aria-label': 'Art' }, GOAL_KINDS.map(function (k) {
        return h('button', { key: k.value, type: 'button', role: 'radio', 'aria-checked': f.kind === k.value ? 'true' : 'false', className: cx('ng-material ng-kind ng-press', f.kind === k.value && 'is-on'), onClick: function () { set('kind', k.value); } },
          h(Icon, { name: k.icon, size: 20 }), h('span', { className: 'ng-tile-name' }, k.label), h('span', { className: 'meta ng-muted' }, k.sub));
      })),
      body,
      h('button', { type: 'button', className: 'ng-material ng-wrow is-card ng-press', onClick: function () { ds[1](true); } },
        h('span', { className: 'ng-tr-type' }, h(Icon, { name: 'kalender', size: 18 })),
        h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, f.date + (f.name ? ' · ' + f.name : '')), h('span', { className: 'meta ng-muted' }, 'in ' + f.inDays + ' Tagen' + (f.calendar ? ' · im Kalender' : ''))),
        h(Icon, { name: 'chevron', size: 16, className: 'ng-wrow-chev' })),
      h('section', { className: 'ng-material ng-sum-card ng-assess', 'aria-label': 'Einschätzung' },
        h('div', { className: 'ng-row-between' }, h('span', { className: 'ng-today-kicker meta' }, h(AiOrb, { size: 16 }), 'Einschätzung'), h('span', { className: 'ng-tchip callout is-' + a.tone }, a.label)),
        f.kind === 'run' ? h(KeyStats, { items: [['Heute möglich', fmtSec(f.estimate)], ['Ziel', fmtSec(f.time)], ['Nötig', '−' + Math.max(0, Math.round((f.estimate - f.time) / f.inDays * 7)) + ' s', '/Woche']] }) : null,
        h('p', { className: 'ng-body' }, a.text),
        a.alt ? h('div', { className: 'ng-today-more' },
          h('button', { type: 'button', className: 'ng-tchip callout', onClick: function () { st[1](assign({}, f, { date: 'So, 13. Dez', dateLong: 'Sonntag, 13. Dezember', inDays: 37 })); } }, 'Später: So, 13. Dez'),
          h('button', { type: 'button', className: 'ng-tchip callout', onClick: function () { set('time', f.estimate - 90); } }, 'Zielzeit ' + fmtSec(f.estimate - 90))) : null),
      p.replaces ? h('p', { className: 'meta ng-muted ng-center' }, 'Ersetzt dein Ziel „' + p.replaces + '“ – es wandert ins Archiv.') : null,
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', disabled: !valid, onClick: function () { if (p.onCreate) p.onCreate(assign({}, f, { km: km })); } }, 'Plan erstellen')),
      ds[0] ? h('div', { className: 'ng-confirm-scrim is-bottom', onClick: function () { ds[1](false); } },
        h('div', { className: 'ng-picksheet ng-glass', role: 'dialog', 'aria-label': 'Datum und Name', onClick: function (e) { e.stopPropagation(); } },
          h('div', { className: 'ng-row-between' }, h('span', { className: 'headline' }, 'Datum & Name'), h(GlassButton, { label: 'Fertig', icon: 'check', size: 36, onPress: function () { ds[1](false); } })),
          h(MonthGrid, { selected: f.date, onPick: function (dd) { st[1](assign({}, f, dd)); } }),
          h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Name (optional)'), h('input', { className: 'ng-input', value: f.name, placeholder: 'z. B. Stadtlauf', onChange: function (e) { set('name', e.target.value); } })),
          h(OptionRow, { label: 'In Kalender eintragen' }, h(Toggle, { label: 'In Kalender eintragen', on: f.calendar, onChange: function (v) { set('calendar', v); } })))) : null);
  }

  /* Monat Dezember 2026, erlaubt 14–365 Tage ab heute (6. November) */
  function MonthGrid(p) {
    var mo = useState(1), m = mo[0];
    var months = [{ name: 'November 2026', first: 6, days: 30, short: 'Nov', base: 0 }, { name: 'Dezember 2026', first: 1, days: 31, short: 'Dez', base: 24 }, { name: 'Januar 2027', first: 4, days: 31, short: 'Jan', base: 55 }];
    var M = months[m], cells = [];
    for (var i = 0; i < M.first; i++) cells.push(null);
    for (var d = 1; d <= M.days; d++) cells.push(d);
    var WD = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'], WL = ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'];
    return h('div', { className: 'ng-month' },
      h('div', { className: 'ng-row-between' },
        h('button', { type: 'button', className: 'ng-round ng-spring-btn', 'aria-label': 'Voriger Monat', disabled: m === 0, onClick: function () { mo[1](m - 1); } }, h(Icon, { name: 'back', size: 16 })),
        h('span', { className: 'callout' }, M.name),
        h('button', { type: 'button', className: 'ng-round ng-spring-btn', 'aria-label': 'Nächster Monat', disabled: m === months.length - 1, onClick: function () { mo[1](m + 1); } }, h(Icon, { name: 'chevron', size: 16 }))),
      h('div', { className: 'ng-month-grid' },
        WD.map(function (w) { return h('span', { key: w, className: 'meta ng-muted' }, w); }),
        cells.map(function (c, i) {
          if (!c) return h('span', { key: 'e' + i });
          var inDays = M.base + c - (m === 0 ? 6 : 0) + (m === 0 ? 0 : 0);
          if (m === 0) inDays = c - 6;
          var ok = inDays >= 14 && inDays <= 365, wd = (M.first + c - 1) % 7;
          var label = WD[wd] + ', ' + c + '. ' + M.short;
          return h('button', { key: i, type: 'button', disabled: !ok, className: cx('ng-day ng-num', p.selected === label && 'is-on', wd === 6 && 'is-sun'), onClick: function () { p.onPick({ date: label, dateLong: WL[wd] + ', ' + c + '. ' + M.name.split(' ')[0], inDays: inDays }); } }, c);
        })));
  }

  /* --- Plan wird erstellt --- */
  function GoalPlanLoading(p) {
    var g = p.goal || {};
    var stS = useState(0), step = stS[0];
    var cb = useState(false);
    var lines = p.lines || ['Form aus deinen letzten Läufen', g.weeks + ' Wochen in 4 Phasen', 'Schlüssel-Einheiten gesetzt', 'Kraft-Tage berücksichtigt'];
    useEffect(function () {
      var ts = [700, 1300, 2000, 2800].map(function (ms, i) { return setTimeout(function () { stS[1](i + 1); }, ms); });
      ts.push(setTimeout(function () { if (p.onDone) p.onDone(); }, 3300));
      ts.push(setTimeout(function () { cb[1](true); }, 6000));
      return function () { ts.forEach(clearTimeout); };
    }, []);
    var weeks = g.weeks || 9, phases = g.phases || [], ph = [];
    phases.forEach(function (x, i) { for (var k = 0; k < x.weeks; k++) ph.push(i); });
    var W = 330, H = 150;
    function pt(i) { var t = i / (weeks - 1); return [24 + t * (W - 60), 118 - Math.sin(t * Math.PI * 0.9) * 40 - t * 34]; }
    var d = Array.apply(null, Array(weeks)).map(function (_, i) { var q = pt(i); return (i ? 'L' : 'M') + q[0].toFixed(1) + ' ' + q[1].toFixed(1); }).join(' ');
    return h('div', { className: 'ng-win-col ng-planload' },
      h('header', { className: 'ng-page-head' },
        h('span', { className: 'ng-today-kicker meta' }, h(AiOrb, { size: 18 }), 'AyriAI plant'),
        h('h1', { className: 'title-large' }, 'Dein Weg zum ' + (g.event || 'Ziel'))),
      h('div', { className: 'ng-planpath', role: 'img', 'aria-label': 'Plan von heute bis zum Ziel, ' + weeks + ' Wochen' },
        h('svg', { viewBox: '0 0 ' + W + ' ' + H, width: '100%', height: H, 'aria-hidden': 'true' },
          h('path', { d: d, className: 'ng-planpath-line', style: { strokeDashoffset: step >= 1 ? 0 : 600 } }),
          ph.map(function (pi, i) {
            var q = pt(i), test = g.tests && g.tests.indexOf(i + 1) >= 0;
            return h('circle', { key: i, cx: q[0], cy: q[1], r: test ? 6 : 4.5, fill: test ? 'none' : PHASE_COLORS[pi % 4], stroke: test ? 'var(--gold-light)' : 'none', strokeWidth: 2, style: { opacity: step >= 2 ? 1 : 0, transition: 'opacity 300ms ease ' + (i * 70) + 'ms' } });
          })),
        h('span', { className: 'ng-planpath-a meta ng-num' }, g.start ? 'Heute ' + g.start : 'Test in W1'),
        h('span', { className: 'ng-planpath-b meta ng-num' }, h(Icon, { name: 'flag', size: 14 }), (g.date || '') + ' · ' + (g.target || ''))),
      h('ul', { className: 'ng-planload-lines' }, lines.map(function (l, i) {
        var dn = step > i;
        return h('li', { key: i, className: cx(dn && 'is-done') }, dn ? h('span', { className: 'ng-today-check' }, h(Icon, { name: 'check', size: 12, strokeWidth: 2.6 })) : h('span', { className: 'ng-spinner', 'aria-hidden': 'true' }), l);
      })),
      p.fallback ? h('p', { className: 'meta ng-muted' }, 'Nach festen Regeln erstellt – AyriAI war gerade nicht erreichbar.') : null,
      cb[0] ? h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: p.onCancel }, 'Abbrechen') : null);
  }

  /* --- Plan / Zieldetail --- */
  function PlanWeeks(p) {
    var wk = p.weeks || [], max = Math.max.apply(null, wk.map(function (w) { return w.volume; }).concat([1]));
    return h('div', { className: 'ng-planweeks', role: 'img', 'aria-label': 'Umfang je Woche' },
      h('div', { className: 'ng-planweeks-bars' }, wk.map(function (w, i) {
        return h('div', { key: i, className: cx('ng-pw', w.current && 'is-cur', w.light && 'is-light'), style: { '--i': i } },
          h('span', { className: 'ng-pw-mark meta' }, w.race ? h(Icon, { name: 'flag', size: 12 }) : (w.test ? 'Test' : (w.peak ? 'Peak' : ''))),
          h('span', { className: 'ng-pw-bar', style: { height: (w.volume / max * 100) + '%', background: PHASE_COLORS[w.phase % 4] } }),
          h('span', { className: 'ng-pw-lab meta ng-num' }, 'W' + (i + 1)));
      })),
      h('div', { className: 'ng-legend' }, (p.phases || []).map(function (x, i) { return h('span', { key: i, className: 'meta ng-legend-item' }, h('span', { className: 'ng-dot', style: { background: PHASE_COLORS[i % 4] } }), x.name); })));
  }

  function GoalPlan(p) {
    var g = p.goal || {}, plan = p.plan || {}, accept = p.mode === 'accept';
    var rm = useState(false), sc = useState(null);
    if (sc[0] === 'scene') {
      return h('div', { className: 'ng-win-col ng-planscene' },
        h('span', { className: 'meta ng-soft' }, 'Dein Wochenplan · W' + (plan.firstWeek || 1)),
        h('div', { className: 'ng-scene-days' }, WEEKDAYS.map(function (d, i) {
          var u = (plan.firstUnits || []).filter(function (x) { return x.day === d; })[0];
          return h('div', { key: d, className: 'ng-scene-day' }, h('span', { className: 'meta ng-muted' }, d),
            h('span', { className: cx('ng-scene-slot', u && 'is-filled'), style: { animationDelay: (i * 90) + 'ms' } }, u ? h(Icon, { name: u.type === 'strength' ? 'training' : 'run', size: 16 }) : null),
            u ? h('span', { className: 'meta ng-scene-lab' }, u.short) : null);
        })),
        h('h1', { className: 'title-large' }, 'Plan steht.'),
        h('p', { className: 'ng-page-lead' }, plan.sceneText || 'Erster Lauf Dienstag · Kraft bleibt Mo, Mi.'),
        h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: p.onAccepted }, 'Zum Training')));
    }
    return h('div', { className: cx('ng-win-col', accept && 'has-dock') },
      p.bare ? null : h(WinHead, { small: true, title: accept ? 'Dein Plan' : (g.event || 'Ziel'), onBack: accept ? null : p.onBack, onClose: accept ? p.onClose : null }),
        h('header', { className: 'ng-page-head ng-trhead' },
          h('span', { className: 'meta ng-soft ng-num ng-trhead-kicker' }, h(Dots, { parts: [g.event, g.dateLong || g.date] })),
          h('h1', { className: 'title-large', 'data-zoom': 'title', 'data-zoom-mode': 'text' }, nb(g.title))),
        h('p', { className: 'ng-page-lead ng-num ng-trlead' }, leadOf(plan.sub || (g.weeks + ' Wochen · ' + (g.runsPerWeek || 3) + ' Läufe pro Woche · Kraft läuft weiter'))),
        g.kind === 'strength' ? null : h('div', { className: 'ng-goalstage' },
          h('div', { className: 'ng-goalcard-top' },
            h('span', { className: 'ng-goalcard-days ng-num' }, accept ? g.weeks || (plan.weeks || []).length : g.days, h('span', { className: 'ng-goalcard-unit' }, accept ? 'Wochen' : (g.days === 1 ? 'Tag' : 'Tage'))),
            h('span', { className: 'ng-goalcard-what' }, h('span', { className: 'meta ng-soft' }, 'bis zum ' + (g.event || 'Ziel')), h('span', { className: 'ng-vital-label ng-num' }, nb(accept ? 'Heute ' + (g.start || '–') + ' · Ziel ' + g.target : (g.forecastLabel || 'Prognose') + ' ' + g.forecast + ' · Ziel ' + g.target)))),
          h(GoalJourney, { goal: g, milestones: plan.milestones, accept: accept, height: 128 })),
        g.kind === 'strength' ? h(KeyStats, { items: [['Noch', g.days, 'Tage'], ['Ziel', g.target], ['1RM heute', g.forecast]] }) : null,
        !accept && g.status ? h('div', { className: 'ng-row-between' }, h('span', { className: 'meta ng-muted' }, 'Stand zur Ideallinie'), h('span', { className: 'ng-tchip callout is-' + (g.status === 'Im Plan' || g.status === 'Vorne' ? 'jade' : 'copper') }, g.status)) : null,
      !accept && plan.forecast ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Verlauf der Prognose' },
        h(SectionHead, { title: 'Verlauf der Prognose' }),
        h(TrendChart, { values: plan.forecast.values, labels: plan.forecast.labels, unit: '', format: function (v) { return fmtSec(v); }, tone: 'copper', band: plan.forecast.band, width: 322, height: 120 })) : null,
      !accept && plan.behind ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Vorschläge' },
        h('span', { className: 'ng-today-kicker meta' }, h(AiOrb, { size: 16 }), 'AyriAI schlägt vor'),
        h('div', { className: 'ng-today-more' }, ['Späteres Datum', 'Leichtere Zielzeit', 'Eine Woche mehr Umfang'].map(function (x) { return h('button', { key: x, type: 'button', className: 'ng-tchip callout' }, x); }))) : null,
      g.kind === 'strength' && plan.next ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Nächste Einheit' },
        h(SectionHead, { title: plan.next.title }),
        plan.next.sets.map(function (s, i) { return h('div', { key: i, className: 'ng-row-between ng-num' }, h('span', null, s.kg + ' kg × ' + s.reps), h('span', { className: 'meta ng-muted' }, s.role)); })) : null,
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Plan' },
        h(SectionHead, { title: 'Plan · ' + (plan.weeks || []).length + ' Wochen' }),
        h(PlanWeeks, { weeks: accept ? (plan.weeks || []).map(function (w, i) { return assign({}, w, { current: i === 0 }); }) : plan.weeks, phases: g.phases })),
      plan.thisWeek ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Diese Woche' },
        h(SectionHead, { title: (accept ? 'Woche 1' : 'Diese Woche') + ' · ' + (accept ? (g.phases && g.phases[0] ? g.phases[0].name : '') : g.phase) }),
        h('div', { className: 'ng-urows' }, (accept ? plan.firstUnits : plan.thisWeek).map(function (u, i) { return h(UnitRow, { key: i, unit: u, onInfo: p.onInfo }); }))) : null,
      plan.milestones ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Meilensteine' },
        h(SectionHead, { title: 'Meilensteine' }),
        h('ol', { className: 'ng-miles' }, plan.milestones.map(function (m, i) {
          return h('li', { key: i, className: cx(m.done && 'is-done', m.race && 'is-race') }, h('span', { className: 'meta ng-muted ng-num' }, 'Woche ' + m.week), h('span', { className: 'ng-vital-label' }, m.title), h('span', { className: 'meta ng-soft ng-num' }, m.target));
        }))) : null,
      plan.note ? h(AiNote, { title: 'AyriAI', text: plan.note }) : null,
      !accept ? h('button', { type: 'button', className: 'ng-textbtn callout is-danger ng-sum-discard', onClick: function () { rm[1](true); } }, 'Ziel entfernen') : null,
      accept ? h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () { sc[1]('confetti'); vibrate([20, 40, 60]); setTimeout(function () { sc[1]('scene'); }, 900); } }, 'Plan übernehmen')) : null,
      sc[0] === 'confetti' ? h('div', { className: 'ng-confetti', 'aria-hidden': 'true' }, Array.apply(null, Array(36)).map(function (_, i) {
        return h('span', { key: i, style: { left: (i * 37 % 100) + '%', background: ['var(--gold)', 'var(--copper)', 'var(--gold-light)', 'var(--ink)'][i % 4], animationDelay: (i % 9) * 40 + 'ms', rotate: (i * 47 % 180) + 'deg' } });
      })) : null,
      h(ConfirmDialog, { open: rm[0], title: 'Ziel entfernen?', text: 'Der Plan wird gelöscht. Erledigte Workouts bleiben erhalten.', destructive: true, confirmLabel: 'Entfernen', onCancel: function () { rm[1](false); }, onConfirm: function () { rm[1](false); if (p.onRemove) p.onRemove(); } }));
  }

  /* --- Event-Tag, Ergebnis, Wochenziel-Frage --- */
  function EventDayCard(p) {
    var e = p.event || {};
    return h('section', { className: 'ng-material ng-today is-event', 'aria-label': 'Event-Tag' },
      h('span', { className: 'ng-today-kicker meta' }, h(Icon, { name: 'flag', size: 15 }), 'Heute ist Event-Tag · Start ' + e.start),
      h('h2', { className: 'ng-today-title' }, e.title),
      h(KeyStats, { items: [['Erholung', e.recovery], ['Prognose', e.forecast], ['Wetter', e.weather]] }),
      e.pacePlan ? h('div', { className: 'ng-paceplan' }, e.pacePlan.map(function (s, i) { return h('div', { key: i, className: 'ng-paceseg' }, h('span', { className: 'meta ng-muted ng-num' }, 'km ' + s.km), h('span', { className: 'ng-num ng-strong' }, s.pace)); })) : null,
      h('button', { type: 'button', className: 'ng-goldbtn', onClick: p.onStart }, h(Icon, { name: 'play', size: 16 }), e.action || 'Lauf mit Pace-Plan starten'));
  }
  function GoalResultCard(p) {
    var r = p.result || {}, gold = r.reached;
    return h('section', { className: 'ng-material ng-today is-result', 'aria-label': 'Ergebnis' },
      h('span', { className: 'ng-trophy', style: { color: gold ? 'var(--gold)' : 'var(--ink-soft)' } }, h(Icon, { name: 'trophy', size: 30 })),
      h('span', { className: 'callout', style: { color: gold ? 'var(--gold-light)' : 'var(--ink-soft)' } }, gold ? 'Ziel erreicht' : 'Knapp verpasst'),
      h('span', { className: 'numeral-l ng-num' }, r.value),
      h('p', { className: 'meta ng-muted ng-num' }, r.line),
      h(KeyStats, { items: r.tiles }),
      h('button', { type: 'button', className: 'ng-goldbtn', onClick: p.onNext }, 'Nächstes Ziel setzen'),
      h('p', { className: 'meta ng-muted' }, 'Danach folgt eine Erholungswoche.'));
  }
  function WeekPrompt(p) {
    var q = p.prompt || {};
    return h('section', { className: 'ng-material ng-sum-card ng-weekprompt', 'aria-label': 'Wochenziel' },
      h('span', { className: 'ng-vital-label' }, 'Ziel-Läufe zählen zum Wochenziel'),
      h('p', { className: 'meta ng-muted' }, q.text || 'Mit drei Läufen kommst du auf mehr Einheiten, als dein Wochenziel vorsieht.'),
      h('div', { className: 'ng-today-more is-col' },
        h('button', { type: 'button', className: 'ng-tchip callout is-strong', onClick: function () { p.onPick('raise'); } }, 'Wochenziel auf ' + (q.raiseTo || 5) + ' anheben'),
        h('button', { type: 'button', className: 'ng-tchip callout', onClick: function () { p.onPick('reduce'); } }, 'Kraft auf ' + (q.strengthTo || 1) + '× reduzieren'),
        h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: function () { p.onPick('later'); } }, 'Später')));
  }

  /* ========== Verlauf ========== */
  function WeekSummary(p) {
    return h('section', { className: 'ng-material ng-trcard', 'aria-label': 'Woche' },
      h(WeekMedals, { week: p.week }),
      p.stats ? h(KeyStats, { items: p.stats }) : null);
  }

  function WorkoutsPage(p) {
    var d = p.data || {}, all = p.history || [];
    var f = useState('Alle'), del = useState(null), more = useState(2);
    var map = { Kraft: ['strength'], Cardio: ['run', 'bike', 'walk', 'swim', 'hiit', 'other'], Mobility: ['mobility'] };
    var list = all.filter(function (w) { return f[0] === 'Alle' || map[f[0]].indexOf(w.type) >= 0; });
    var groups = [];
    list.forEach(function (w) { var g = groups[groups.length - 1]; if (!g || g.key !== w.weekLabel) groups.push(g = { key: w.weekLabel, items: [] }); g.items.push(w); });
    var shown = groups.slice(0, more[0]);
    var tplSec = h('section', { className: 'ng-trsec', 'aria-label': 'Vorlagen' },
        h(SectionHead, { title: 'Vorlagen', zoom: 'tpl', action: 'Bearbeiten', onAction: function (e) { if (p.onTemplates) p.onTemplates(e.currentTarget.closest('section')); } }),
        h('div', { className: 'ng-carousel' },
          (d.templates || []).map(function (t, i) {
            return h('button', { key: i, type: 'button', className: 'ng-material ng-tile ng-press', onClick: function () { if (p.onTemplate) p.onTemplate(t); } },
              h(TypeIcon, { type: 'strength', size: 18 }), h('span', { className: 'ng-tile-name' }, t.name), h('span', { className: 'meta ng-muted' }, t.exercises.length + ' Übungen'), h('span', { className: 'meta ng-muted' }, 'Zuletzt ' + t.last));
          }),
          h('button', { type: 'button', className: 'ng-tile is-free ng-press', onClick: p.onNewTemplate }, h('span', { className: 'ng-tr-type' }, h(Icon, { name: 'plus', size: 18 })), h('span', { className: 'ng-tile-name' }, 'Neue Vorlage'))));
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { title: 'Workouts', zoom: 'recent' }),
      h(WeekSummary, { week: d.week, stats: p.weekStats }),
      h('button', { type: 'button', className: 'ng-linkrow is-card ng-material', onClick: function (e) { if (p.onDevelopment) p.onDevelopment(e.currentTarget); } }, h('span', { className: 'ng-vital-label', 'data-zoom': 'dev', 'data-zoom-mode': 'text' }, 'Trainingsentwicklung'), h(Icon, { name: 'chevron', size: 16 })),
      h('section', { className: 'ng-trsec', 'aria-label': 'Verlauf' },
        h(SectionHead, { title: 'Verlauf' }),
        h(ChipRow, { label: 'Filter', value: f[0], options: ['Alle', 'Kraft', 'Cardio', 'Mobility'], onChange: f[1] }),
        shown.length ? shown.map(function (g) {
          return h('div', { key: g.key, className: 'ng-material ng-wgroup' },
            h('span', { className: 'meta ng-soft ng-wgroup-h' }, g.key),
            g.items.map(function (w) {
              return h(WorkoutRow, { key: w.id, workout: w, onPress: function (e, el) { if (p.onWorkout) p.onWorkout(w, el); } });
            }));
        }) : h(EmptyState, { title: 'Noch nichts hier', text: f[0] === 'Alle' ? 'Starte dein erstes Training.' : 'Keine ' + f[0] + '-Einheiten in diesem Zeitraum.' }),
        groups.length > more[0] ? h('button', { type: 'button', className: 'ng-textbtn callout ng-center', onClick: function () { more[1](more[0] + 2); } }, 'Ältere Wochen laden') : null),
      tplSec,
      h(ConfirmDialog, { open: !!del[0], title: 'Workout löschen?', text: 'Das lässt sich nicht rückgängig machen.', destructive: true, confirmLabel: 'Löschen', onCancel: function () { del[1](null); }, onConfirm: function () { if (p.onDelete) p.onDelete(del[0]); del[1](null); } }));
  }

  function EffectMeter(p) {
    return h('div', { className: 'ng-effect' }, h('span', { className: 'meta ng-muted' }, p.label),
      h('div', { className: 'ng-effect-bar', role: 'img', 'aria-label': p.label + ' ' + formatNumber(p.value, 1) + ' von 5' }, [1, 2, 3, 4, 5].map(function (i) { return h('span', { key: i, className: cx(p.value >= i - 0.5 && 'is-on'), style: { '--i': i - 1 } }); })),
      h('span', { className: 'ng-num ng-strong' }, formatNumber(p.value, 1)));
  }

  function WorkoutDetail(p) {
    var w = p.workout || {}, x = w.detail || {};
    var cnt = useState(w.counts !== false), rpe = useState(w.rpe || 0), del = useState(false);
    var strength = w.type === 'strength';
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { type: w.type, kicker: [x.time || w.when, { import: 'Importiert', log: 'Nachgetragen', detected: 'Automatisch erkannt', app: 'Live erfasst', manual: 'Manuell' }[w.source || 'app']], title: w.title, zoom: w.id ? 'wt-' + w.id : null }),
      h(TrHero, { value: x.hero ? x.hero[0] : w.duration, unit: x.hero ? x.hero[1] : null, lead: x.sentence }),
      h(KeyStats, { className: 'is-four ng-trhero-stats', items: [['Dauer', w.duration], ['kcal', x.kcal || '–'], ['Ø Puls', x.hrAvg || '–', 'bpm'], ['Max', x.hrMax || '–', 'bpm']] }),
      p.moment ? h(MomentCard, { moment: p.moment }) : null,
      x.hr ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Puls' },
        h(SectionHead, { title: 'Puls' }),
        h('div', { className: 'ng-hrchart' },
          x.setSpans ? h('div', { className: 'ng-hrspans', 'aria-hidden': 'true' }, x.setSpans.map(function (s, i) { return h('span', { key: i, style: { left: s[0] + '%', width: (s[1] - s[0]) + '%' } }); })) : null,
          h(Spark, { values: x.hr, height: 90 })),
        h(KeyStats, { items: strength ? [['Ø Spitze', x.peakAvg, 'bpm'], ['Ø Abfall', x.dropAvg, 'bpm'], ['Satzzeit', x.setTime]] : [['Zone 4–5', x.z45], ['Erholung', x.rec1, 'bpm'], ['Tiefster', x.hrMin, 'bpm']] })) : null,
      x.zonesSec ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Zonen' }, h(SectionHead, { title: 'Zonen' }), h(ZoneTimes, { seconds: x.zonesSec })) : null,
      x.exercises ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Sätze und Gewichte' },
        h(SectionHead, { title: 'Sätze & Gewichte' }),
        x.exercises.map(function (e, i) {
          return h('button', { key: i, type: 'button', className: 'ng-wdex', onClick: function (ev) { if (p.onExercise) p.onExercise(e, ev.currentTarget); } },
            h('span', { className: 'ng-row-between' },
              h('span', { className: 'ng-wrow-title' }, h('span', { 'data-zoom': 'ex', 'data-zoom-mode': 'text' }, e.name), e.pr ? h('span', { className: 'ng-badge is-gold' }, 'Bestwert') : null),
              h('span', { className: 'meta ng-num', style: { color: e.delta && e.delta[0] === '+' ? 'var(--jade-light)' : 'var(--ink-soft)' } }, e.delta)),
            h('span', { className: 'ng-wdex-sets' }, e.sets.map(function (s, k) {
              return h('span', { key: k, className: cx('ng-setchip ng-num', s.est && 'is-est'), title: s.hr ? 'Puls-Spitze ' + s.hr + ' bpm' : undefined }, nb(s.text));
            })),
            e.e1rm || e.est ? h('span', { className: 'meta ng-muted ng-num' }, [e.e1rm ? 'e1RM ' + e.e1rm : null, e.est ? 'übernommene Werte – tippen zum Bestätigen' : null].filter(Boolean).join(' · ')) : null);
        })) : null,
      x.route ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Route' }, h(SectionHead, { title: 'Route' }), h(RouteMap, { points: x.route, height: 180 })) : null,
      x.splits ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Splits' }, h(SectionHead, { title: 'Kilometer-Splits' }), h(SplitList, { splits: x.splits, elev: true }),
        x.vsLast ? h('p', { className: 'meta ng-muted ng-num' }, x.vsLast) : null) : null,
      x.effect ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Trainingseffekt' }, h(SectionHead, { title: 'Trainingseffekt' }),
        h(EffectMeter, { label: 'Aerob', value: x.effect[0] }), h(EffectMeter, { label: 'Anaerob', value: x.effect[1] })) : null,
      x.text ? h(AiNote, { title: 'Einordnung', text: x.text }) : null,
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Einstellungen' },
        h(OptionRow, { label: 'Zählt zum Wochenziel' }, h(Toggle, { label: 'Zählt zum Wochenziel', on: cnt[0], onChange: cnt[1] })),
        h(RpeScale, { value: rpe[0], onChange: rpe[1] }),
        h('textarea', { className: 'ng-input ng-textarea', rows: 2, placeholder: 'Notiz', defaultValue: w.note || '', 'aria-label': 'Notiz' }),
        w.source === 'log' ? h('button', { type: 'button', className: 'ng-textbtn callout' }, h(Icon, { name: 'repeat', size: 15 }), 'Puls neu laden') : null),
      h('button', { type: 'button', className: 'ng-textbtn callout is-danger ng-sum-discard', onClick: function () { del[1](true); } }, 'Workout löschen'),
      h(ConfirmDialog, { open: del[0], title: 'Workout löschen?', text: 'Das lässt sich nicht rückgängig machen.', destructive: true, confirmLabel: 'Löschen', onCancel: function () { del[1](false); }, onConfirm: function () { del[1](false); if (p.onDelete) p.onDelete(w); } }));
  }

  function ExerciseDetail(p) {
    var e = p.exercise || {}, m = useState('e1RM');
    var series = (e.series || {})[m[0]] || [];
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { type: 'strength', kicker: [e.group || 'Kraft', 'Übung'], title: e.name, zoom: 'ex' }),
      h(TrHero, { value: e.e1rm, unit: 'kg', lead: ['Geschätztes 1RM, ', h('span', { key: 'd', style: { color: 'var(--jade-light)' } }, nb(e.delta)), nb(' in ' + e.sessions + ' Einheiten seit ' + e.since + '. ' + e.prs + ' Bestwerte.')] }),
      h('section', { className: 'ng-material ng-sum-card' },
        h(SectionHead, { title: 'Verlauf' }),
        e.forecast ? h('p', { className: 'ng-body ng-num' }, nb('Geht es so weiter, liegst du in 4 Wochen bei etwa ' + e.forecast + '.')) : null,
        h(Segmented, { small: true, label: 'Kennzahl', value: m[0], options: ['e1RM', 'Top-Satz', 'Volumen', 'Wdh.'], onChange: m[1] }),
        h(TrendChart, { values: series, labels: e.labels, unit: m[0] === 'Wdh.' ? '' : ' kg', tone: 'copper', width: 322, height: 140 })),
      h('section', { className: 'ng-material ng-sum-card ng-next', 'aria-label': 'Nächstes Mal' },
        h(SectionHead, { title: 'Nächstes Mal' }),
        h('span', { className: 'ng-next-val ng-num' }, nb(e.next)),
        h('p', { className: 'meta ng-muted' }, e.nextWhy),
        h('button', { type: 'button', className: 'ng-textbtn callout' }, 'In Vorlage übernehmen')),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Wiederholungs-Maxima' },
        h(SectionHead, { title: 'Wiederholungs-Maxima' }),
        h('div', { className: 'ng-repmax' }, (e.repMax || []).map(function (r, i) { return h('div', { key: i }, h('span', { className: 'meta ng-muted' }, r[0] + ' Wdh.'), h('span', { className: 'ng-num ng-strong' }, r[1])); }))),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Verlauf' },
        h(SectionHead, { title: 'Letzte Einheiten' }),
        (e.history || []).map(function (s, i) {
          return h('div', { key: i, className: 'ng-wdex' }, h('span', { className: 'ng-row-between' }, h('span', { className: 'meta ng-soft' }, s.when), s.pr ? h('span', { className: 'ng-badge is-gold' }, 'Bestwert') : null),
            h('span', { className: 'ng-wdex-sets' }, s.sets.map(function (t, k) { return h('span', { key: k, className: 'ng-setchip ng-num' }, t); })));
        })),
      h('textarea', { className: 'ng-input ng-textarea', rows: 2, placeholder: 'Notiz zur Übung', 'aria-label': 'Notiz' }),
      h('button', { type: 'button', className: 'ng-material ng-wrow is-card ng-press', onClick: p.onAsk }, h(AiOrb, { size: 22 }), h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, 'Frag AyriAI'), h('span', { className: 'meta ng-muted' }, 'z. B. warum stagniert das?')), h(Icon, { name: 'chevron', size: 16, className: 'ng-wrow-chev' })));
  }

  function StackBars(p) {
    var wk = p.weeks || [], goal = p.goal || 4, max = Math.max.apply(null, wk.map(function (w) { return w[0] + w[1] + w[2]; }).concat([goal + 1]));
    var sc = useState(-1), s = sc[0];
    var COL = ['var(--copper)', 'rgba(224, 138, 90, .5)', 'var(--fill-strong)'];
    return h('div', { className: 'ng-stack' },
      h('div', { className: 'ng-row-between meta' }, h('span', { className: 'ng-muted' }, s >= 0 ? p.labels[s] : wk.length + ' Wochen'), h('span', { className: 'ng-num ng-strong' }, s >= 0 ? wk[s][0] + ' Kraft · ' + wk[s][1] + ' Cardio' + (wk[s][2] ? ' · ' + wk[s][2] + ' Mobility' : '') : 'Ø ' + formatNumber(wk.reduce(function (a, w) { return a + w[0] + w[1] + w[2]; }, 0) / Math.max(1, wk.length), 1) + ' pro Woche')),
      h('div', { className: 'ng-stack-plot', onPointerLeave: function () { sc[1](-1); } },
        h('span', { className: 'ng-stack-goal', style: { bottom: (goal / max * 100) + '%' } }),
        wk.map(function (w, i) {
          return h('div', { key: i, className: cx('ng-stack-col', s === i && 'is-on'), style: { '--i': i }, onPointerEnter: function () { sc[1](i); }, onPointerDown: function () { sc[1](i); } },
            [0, 1, 2].map(function (k) { return w[k] ? h('span', { key: k, style: { height: (w[k] / max * 100) + '%', background: COL[k] } }) : null; }));
        })),
      h('div', { className: 'ng-legend' }, ['Kraft', 'Cardio', 'Mobility'].map(function (n, i) { return h('span', { key: n, className: 'meta ng-legend-item' }, h('span', { className: 'ng-dot', style: { background: COL[i] } }), n); }), h('span', { className: 'meta ng-legend-item' }, h('span', { className: 'ng-legend-dash' }), 'Wochenziel')));
  }

  function DevelopmentPage(p) {
    var D = p.dev || {}, per = useState('3 M');
    var t = (D.periods || {})[per[0]] || D.periods['3 M'];
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { title: 'Entwicklung', zoom: 'dev' }),
      h(Segmented, { label: 'Zeitraum', value: per[0], options: ['4 W', '3 M', '6 M', '1 J'], onChange: per[1] }),
      D.strength && D.strength.prs ? h(MomentCard, { key: per[0], className: 'is-reveal', moment: { icon: 'trophy', kicker: { '4 W': 'In 4 Wochen', '3 M': 'In 3 Monaten', '6 M': 'In 6 Monaten', '1 J': 'In einem Jahr' }[per[0]], title: D.strength.prs + (D.strength.prs === 1 ? ' neuer Bestwert' : ' neue Bestwerte'), value: (t.trends[2] || [])[1] ? (t.trends[2][1] + ' Kraft') : null, sub: D.strength.list && D.strength.list[0] ? 'zuletzt ' + D.strength.list[0].name + ' · ' + (D.strength.list[0].e1rmText || 'e1RM ' + D.strength.list[0].e1rm + ' kg') : null } }) : null,
      h('div', { className: 'ng-trends' }, t.trends.map(function (x, i) {
        return h('div', { key: i, className: 'ng-material ng-trend' }, h('span', { className: 'meta ng-muted' }, x[0]), h('span', { className: 'ng-keystat-val ng-num' }, x[1]),
          h('span', { className: 'meta ng-num ng-trend-d', style: { color: x[2][0] === '+' ? 'var(--jade-light)' : 'var(--ink-soft)' } }, nb(x[2])), h(Spark, { values: x[3], height: 26 }));
      })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Einheiten pro Woche' },
        h(SectionHead, { title: 'Einheiten pro Woche' }),
        h(StackBars, { weeks: t.weeks, labels: t.weekLabels, goal: 4 }),
        h('p', { className: 'ng-body' }, t.sentence)),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Kraft' },
        h(SectionHead, { title: 'Kraft' }),
        h(KeyStats, { items: [['Bestwerte', D.strength.prs], ['Steigend', D.strength.up], ['Stagniert', D.strength.flat]] }),
        D.strength.list.map(function (e, i) {
          return h('button', { key: i, type: 'button', className: 'ng-wrow', onClick: function (ev) { if (p.onExercise) p.onExercise(e, ev.currentTarget); } },
            h(TypeIcon, { type: 'strength', size: 18 }),
            h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, h('span', { 'data-zoom': 'ex', 'data-zoom-mode': 'text' }, e.name)), h('span', { className: 'meta ng-muted ng-num' }, nb((e.e1rmText || 'e1RM ' + e.e1rm + ' kg') + ' · ' + e.group))),
            h('span', { className: 'ng-tchip callout is-' + ({ Bestwert: 'gold', Steigend: 'jade', Stagniert: 'muted', 'Rückläufig': 'copper', neu: 'muted' }[e.status] || 'muted') }, e.status));
        })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Herzfrequenzzonen' },
        h(SectionHead, { title: 'Herzfrequenzzonen' }),
        h(ZoneTimes, { seconds: t.zones })),
      h('p', { className: 'meta ng-page-foot' }, 'Verglichen mit dem gleich langen Zeitraum davor · Zonen aus allen Workouts mit Puls'));
  }

  function TemplatesPage(p) {
    var list = useState((p.templates || []).map(function (t) { return assign({}, t); })), ed = useState(null), del = useState(null);
    function move(i, d) { var a = list[0].slice(), j = i + d; if (j < 0 || j >= a.length) return; var tmp = a[i]; a[i] = a[j]; a[j] = tmp; list[1](a); }
    if (ed[0]) {
      var t = ed[0];
      return h('div', { className: 'ng-win-col has-dock' },
        p.bare ? null : h(WinHead, { small: true, title: '', onBack: function () { ed[1](null); } }),
        h(TrHead, { title: t.isNew ? 'Neue Vorlage' : 'Vorlage bearbeiten', right: p.bare ? h('button', { type: 'button', className: 'ng-textbtn callout', onClick: function () { ed[1](null); } }, 'Abbrechen') : null }),
        h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Name'), h('input', { className: 'ng-input', defaultValue: t.name, placeholder: 'z. B. Oberkörper', id: 'ng-tpl-name' })),
        h(Segmented, { label: 'Typ', value: t.kind || 'Kraft', options: ['Kraft', 'Cardio', 'Mobility'], onChange: function (v) { ed[1](assign({}, t, { kind: v })); } }),
        h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Übungen, eine pro Zeile'), h('textarea', { className: 'ng-input ng-textarea', rows: 7, id: 'ng-tpl-ex', defaultValue: (t.exercises || []).map(function (e) { return e.name + (e.reps ? ' ' + e.sets + '×' + e.reps + (e.kg ? ' ' + formatNumber(e.kg) + ' kg' : '') : ''); }).join('\n') })),
        h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () {
          var nm = (document.getElementById('ng-tpl-name') || {}).value || t.name || 'Vorlage';
          var lines = ((document.getElementById('ng-tpl-ex') || {}).value || '').split('\n').filter(function (x) { return x.trim(); });
          var exs = lines.map(function (l) { var m2 = l.match(/^(.*?)\s+(\d+)\s*[×x]\s*(\d+)(?:\s+([\d,\.]+)\s*kg)?\s*$/); return m2 ? { name: m2[1], sets: +m2[2], reps: +m2[3], kg: m2[4] ? parseFloat(m2[4].replace(',', '.')) : 0, last: '' } : { name: l.trim(), sets: 3, reps: 10, kg: 0, last: '' }; });
          var a = list[0].slice(), nt = assign({}, t, { name: nm, exercises: exs, last: t.last || 'neu' });
          if (t.isNew) a.push(nt); else a[t.index] = nt;
          list[1](a); ed[1](null); if (p.onChange) p.onChange(a);
        } }, 'Vorlage sichern')));
    }
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { title: 'Vorlagen', zoom: 'tpl' }),
      h('div', { className: 'ng-material ng-wgroup' }, list[0].map(function (t, i) {
        return h('div', { key: t.name + i, className: 'ng-tplrow' },
          h('div', { className: 'ng-tplrow-move' },
            h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': t.name + ' nach oben', disabled: i === 0, onClick: function () { move(i, -1); } }, h(Icon, { name: 'chevron-down', size: 16, style: { transform: 'rotate(180deg)' } })),
            h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': t.name + ' nach unten', disabled: i === list[0].length - 1, onClick: function () { move(i, 1); } }, h(Icon, { name: 'chevron-down', size: 16 }))),
          h('button', { type: 'button', className: 'ng-wrow-text ng-tplrow-main', onClick: function () { ed[1](assign({ index: i }, t)); } },
            h('span', { className: 'ng-wrow-title' }, t.name), h('span', { className: 'meta ng-muted' }, t.exercises.slice(0, 2).map(function (e) { return e.name; }).join(', ') + (t.exercises.length > 2 ? ' und ' + (t.exercises.length - 2) + ' weitere' : ''))),
          h('button', { type: 'button', className: 'ng-info-btn', 'aria-label': t.name + ' löschen', onClick: function () { del[1](i); } }, h(Icon, { name: 'trash', size: 17 })));
      })),
      h('button', { type: 'button', className: 'ng-material ng-wrow is-card ng-press', onClick: function () { ed[1]({ isNew: true, name: '', exercises: [] }); } },
        h('span', { className: 'ng-tr-type' }, h(Icon, { name: 'plus', size: 18 })), h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, 'Neue Vorlage'), h('span', { className: 'meta ng-muted' }, 'Name, Typ und Übungen')), h(Icon, { name: 'chevron', size: 16, className: 'ng-wrow-chev' })),
      h(ConfirmDialog, { open: del[0] != null, title: 'Vorlage löschen?', text: 'Bisherige Workouts bleiben erhalten.', destructive: true, confirmLabel: 'Löschen', onCancel: function () { del[1](null); }, onConfirm: function () { var a = list[0].filter(function (_, k) { return k !== del[0]; }); list[1](a); del[1](null); if (p.onChange) p.onChange(a); } }));
  }

  /* ========== Erkannt und Nachtragen ========== */
  function AdoptSheet(p) {
    var d = p.item || {};
    var ty = useState(d.suggestion || 'strength'), a = useState(0), b = useState(0), tp = useState(true);
    var mins = Math.max(5, d.minutes - a[0] - b[0]);
    function clock(base, add) { var parts = base.split(':'); var m = +parts[0] * 60 + +parts[1] + add; return Math.floor(m / 60) + ':' + ('0' + (m % 60)).slice(-2); }
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { kicker: 'Training erkannt · ' + d.when, title: 'Training übernehmen', onClose: p.onClose }),
      d.hr ? h('section', { className: 'ng-material ng-sum-card' }, h(Spark, { values: d.hr, height: 60 }),
        h('div', { className: 'ng-row-between meta ng-muted ng-num' }, h('span', null, clock(d.from, a[0])), h('span', null, mins + ' min'), h('span', null, clock(d.to, -b[0])))) : null,
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Art' },
        h('div', { className: 'ng-row-between' }, h('h2', { className: 'section-title' }, 'Art'), h('span', { className: 'meta ng-soft' }, 'Vorschlag: ' + TYPE_META[d.suggestion].label + ' · ' + d.confidence + ' %')),
        h(ChipRow, { wrap: true, label: 'Art', value: ty[0], options: ['strength', 'run', 'bike', 'walk', 'hiit', 'mobility', 'other'].map(function (k) { return { value: k, label: TYPE_META[k].label, icon: TYPE_META[k].icon }; }), onChange: ty[1] })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Zeitraum' },
        h(SectionHead, { title: 'Zeitraum' }),
        h(OptionRow, { label: 'Beginn', sub: a[0] ? 'Erkannt ' + d.from + ' · ' + a[0] + ' min später' : 'Wie erkannt' }, h(Stepper, { compact: true, label: 'Beginn', value: a[0], min: 0, onStep: function (x) { var v = Math.max(0, a[0] + x * 5); if (d.minutes - v - b[0] >= 5) a[1](v); } }, h('span', { className: 'ng-num ng-stepper-num' }, clock(d.from, a[0])))),
        h(OptionRow, { label: 'Ende', sub: b[0] ? 'Erkannt ' + d.to + ' · ' + b[0] + ' min früher' : 'Wie erkannt' }, h(Stepper, { compact: true, label: 'Ende', value: -b[0], max: 0, onStep: function (x) { var v = Math.max(0, b[0] - x * 5); if (d.minutes - a[0] - v >= 5) b[1](v); } }, h('span', { className: 'ng-num ng-stepper-num' }, clock(d.to, -b[0])))),
        h('p', { className: 'meta ng-muted ng-num' }, nb(mins + ' min · mindestens 5 min'))),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Vorhandene Daten' },
        h(SectionHead, { title: 'Vorhandene Daten' }),
        h('div', { className: 'ng-tchips is-wrap' }, (d.data || []).map(function (x, i) { return h('span', { key: i, className: 'ng-tchip callout' }, x); }))),
      ty[0] === 'strength' && d.template ? h('section', { className: 'ng-material ng-sum-card' }, h(OptionRow, { label: 'Vorlage „' + d.template + '“ übernehmen', sub: 'Übungen und Gewichte als Schätzung' }, h(Toggle, { label: 'Vorlage übernehmen', on: tp[0], onChange: tp[1] }))) : null,
      h('div', { className: 'ng-dock' },
        h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () { if (p.onAdopt) p.onAdopt({ type: ty[0], minutes: mins, template: ty[0] === 'strength' && tp[0] ? d.template : null }); } }, 'Weiter zum Abschluss'),
        h('button', { type: 'button', className: 'ng-textbtn callout is-quiet ng-center', onClick: p.onReject }, 'Kein Training')));
  }

  function LogPage(p) {
    var txt = useState(''), f = useState({ type: 'strength', name: '', from: '18:00', to: '19:10', km: '', template: 'Push', rpe: 0, note: '' }), stt = useState('idle'), hr = useState('idle');
    var F = f[0];
    function set(k, v) { var o = assign({}, F); o[k] = v; f[1](o); }
    function recognize() {
      stt[1]('busy');
      setTimeout(function () {
        var t = txt[0].toLowerCase();
        var o = assign({}, F, { type: /lauf|km/.test(t) ? 'run' : (/rad/.test(t) ? 'bike' : 'strength') });
        var m = t.match(/(\d{1,2})[:.]?(\d{2})?\s*(?:uhr)?\s*bis\s*(\d{1,2})[:.]?(\d{2})?/);
        if (m) { o.from = m[1] + ':' + (m[2] || '00'); o.to = m[3] + ':' + (m[4] || '00'); }
        if (/push/.test(t)) { o.template = 'Push'; o.name = 'Push'; } else if (/pull/.test(t)) { o.template = 'Pull'; o.name = 'Pull'; }
        f[1](o); stt[1]('done'); hr[1]('busy'); setTimeout(function () { hr[1]('found'); }, 1200);
      }, 1100);
    }
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: !!p.onBack, wz: 'title', title: 'Nachtragen', onBack: p.onBack, onClose: p.onBack ? null : p.onClose }),
      h('section', { className: 'ng-material ng-sum-card ng-ailog', 'aria-label': 'Mit AyriAI' },
        h('span', { className: 'ng-today-kicker meta' }, h(AiOrb, { size: 16 }), 'Erzähl AyriAI, was du wann gemacht hast'),
        h('div', { className: 'ng-ailog-row' },
          h('textarea', { className: 'ng-input ng-textarea', rows: 2, value: txt[0], placeholder: 'Gestern 18:00 bis 19:10 Push, Bankdrücken 3×8 mit 80 kg', onChange: function (e) { txt[1](e.target.value); } }),
          h('button', { type: 'button', className: 'ng-round ng-spring-btn', 'aria-label': 'Diktieren', onClick: function () { txt[1]('Gestern 18:00 bis 19:10 Push, Bankdrücken 3×8 mit 80 kg'); } }, h(Icon, { name: 'mic', size: 18 }))),
        h('button', { type: 'button', className: 'ng-tchip callout is-strong', disabled: !txt[0].trim() || stt[0] === 'busy', onClick: recognize }, stt[0] === 'busy' ? 'Erkenne …' : 'Erkennen'),
        stt[0] === 'done' ? h('p', { className: 'meta ng-muted' }, 'Erkannt und unten eingetragen. Prüf die Werte.') : null),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Formular' },
        h(ChipRow, { wrap: true, label: 'Typ', value: F.type, options: ['strength', 'run', 'bike', 'walk', 'swim', 'hiit', 'mobility', 'other'].map(function (k) { return { value: k, label: TYPE_META[k].label }; }), onChange: function (v) { set('type', v); } }),
        h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Name'), h('input', { className: 'ng-input', value: F.name, placeholder: TYPE_META[F.type].label, onChange: function (e) { set('name', e.target.value); } })),
        h('div', { className: 'ng-field-row' },
          h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Beginn'), h('input', { className: 'ng-input ng-num', value: F.from, onChange: function (e) { set('from', e.target.value); } })),
          h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Ende'), h('input', { className: 'ng-input ng-num', value: F.to, onChange: function (e) { set('to', e.target.value); } }))),
        F.type !== 'strength' && F.type !== 'mobility' ? h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Distanz (km)'), h('input', { className: 'ng-input ng-num', inputMode: 'decimal', value: F.km, onChange: function (e) { set('km', e.target.value); } })) : null,
        F.type === 'strength' ? h('div', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Übungen'), h(ChipRow, { wrap: true, label: 'Vorlage', value: F.template, options: (p.templates || []).map(function (t) { return t.name; }).concat(['Leer']), onChange: function (v) { set('template', v); } })) : null,
        h(RpeScale, { value: F.rpe, onChange: function (v) { set('rpe', v); } }),
        h('textarea', { className: 'ng-input ng-textarea', rows: 2, placeholder: 'Notiz', value: F.note, onChange: function (e) { set('note', e.target.value); }, 'aria-label': 'Notiz' })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Puls' },
        h(SectionHead, { title: 'Puls' }),
        hr[0] === 'busy' ? h('p', { className: 'meta ng-muted' }, h('span', { className: 'ng-spinner' }), ' Suche Pulswerte …') :
          hr[0] === 'found' ? [h('p', { key: 'a', className: 'ng-num' }, 'Ø 128 · max 161 bpm', h('span', { className: 'meta ng-muted' }, ' · 412 Werte aus Apple Health')), h(Spark, { key: 'b', values: [96, 112, 124, 138, 121, 145, 128, 151, 133, 161, 129, 142, 118, 108], height: 50 })] :
            h('p', { className: 'meta ng-muted' }, stt[0] === 'idle' ? 'Pulswerte werden für den Zeitraum gesucht, sobald er feststeht.' : 'Keine Pulswerte für diesen Zeitraum')),
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () { if (p.onSave) p.onSave(F); } }, 'Training eintragen')));
  }

  /* ========== TrainingArea: Tab, Seiten und Trainingsfenster mit Simulation (nur Prototyp) ========== */
  var SIM_CARDIO = 5, SIM_STRENGTH = 3;
  function nowClock(addSec) { var d = new Date(Date.now() + (addSec || 0) * 1000); return d.getHours() + ':' + ('0' + d.getMinutes()).slice(-2); }
  function clone(o) { return JSON.parse(JSON.stringify(o)); }

  function cardioPlan(settings, unit) {
    if (unit) {
      var pl = [{ phase: 'warm', sec: 90 }];
      for (var i = 1; i <= unit.reps; i++) { pl.push({ phase: 'work', dist: unit.dist, rep: i }); if (i < unit.reps) pl.push({ phase: 'rest', sec: unit.rest, rep: i }); }
      pl.push({ phase: 'cool', sec: 90, rep: unit.reps });
      return pl;
    }
    if (settings.goal === 'intervals') {
      var q = [];
      for (var k = 1; k <= settings.rounds; k++) { q.push({ phase: 'work', sec: settings.work, rep: k }); if (k < settings.rounds && settings.rest) q.push({ phase: 'rest', sec: settings.rest, rep: k }); }
      return q;
    }
    return null;
  }
  function newCardio(settings, unit, maxHr) {
    var g = settings.goal;
    return {
      type: settings.type, mode: MODES[settings.type] ? settings.mode : null, title: unit ? 'Intervalle ' + unit.title : (settings.type === 'other' && settings.name ? settings.name : TYPE_META[settings.type].label),
      goal: { type: unit ? 'intervals' : g, value: g === 'distance' ? settings.km : (g === 'time' ? settings.min : (g === 'laps' ? settings.laps : null)), zone: settings.zone },
      unit: unit || null, plan: cardioPlan(settings, unit), pi: 0, phaseStart: 0, phaseDist: 0, repTimes: [],
      elapsed: 0, total: 0, distance: 0, hr: 88, hrSum: 0, hrN: 0, hrMax: 0, hrSeries: [], zoneSec: [0, 0, 0, 0, 0], kcal: 0, elev: 0, elevGain: 0,
      splits: [], splitAt: 0, splitHr: [0, 0], route: [], laps: 0, paused: false, toast: null, toastUntil: 0, goalHit: false, maxHr: maxHr || 187,
      startClock: nowClock(), hrState: 'connected', gpsAcc: 4, roundPeaks: [], roundPeak: 0, hrSeriesAll: []
    };
  }
  function stepCardio(S, dt) {
    if (S.paused) { S.total += dt; return null; }
    S.elapsed += dt; S.total += dt;
    var ph = S.plan ? S.plan[S.pi] : null, phase = ph ? ph.phase : 'steady';
    var moving = ['run', 'walk', 'bike', 'swim'].indexOf(S.type) >= 0;
    var pace = { run: 344, walk: 640, bike: 138, swim: 1250 }[S.type] || 0, hrT = { run: 148, walk: 108, bike: 132, swim: 140, hiit: 158, mobility: 96, other: 122 }[S.type] || 130;
    if (S.goal.type === 'zone') hrT = Math.round(S.maxHr * (0.55 + S.goal.zone * 0.1));
    if (phase === 'warm') { pace = 372; hrT = 132; } else if (phase === 'work') { pace = S.type === 'run' ? 249 + Math.sin(S.elapsed / 9) * 6 : pace * 0.85; hrT = S.type === 'hiit' ? 172 : 166; } else if (phase === 'rest') { pace = 430; hrT = S.type === 'hiit' ? 138 : 142; } else if (phase === 'cool') { pace = 385; hrT = 128; }
    S.hr += (hrT - S.hr) * Math.min(1, dt / 16) + (Math.random() - 0.5) * 1.6;
    var hr = Math.round(S.hr);
    S.hrSum += hr * dt; S.hrN += dt; S.hrMax = Math.max(S.hrMax, hr);
    var z = hrZoneOf(hr, S.maxHr); if (z) S.zoneSec[z - 1] += dt;
    if (!S.hrSeries.length || S.elapsed - (S._lastHrT || 0) >= 5) { S.hrSeries.push(hr); S.hrSeriesAll.push(hr); S._lastHrT = S.elapsed; if (S.hrSeries.length > 60) S.hrSeries.shift(); }
    S.kcal += dt / 60 * hr * 0.074;
    if (moving && pace) {
      var dk = dt / pace;
      S.distance += dk;
      S.pace = pace;
      var e = Math.sin(S.distance * 2.1) * 9 + Math.sin(S.distance * 5.3) * 3;
      if (e > S.elev) S.elevGain += e - S.elev; S.elev = e;
      if (!S.route.length || S.distance - S._lastRoute >= 0.02) {
        var t = S.distance / 2.6 * Math.PI * 2;
        S.route.push([Math.cos(t) * 100 + Math.sin(t * 3) * 14, Math.sin(t) * 64 + Math.cos(t * 2) * 10, z || 1]); S._lastRoute = S.distance;
      }
      S.splitHr[0] += hr * dt; S.splitHr[1] += dt;
      if (Math.floor(S.distance) > S.splits.length) {
        var sec = S.elapsed - S.splitAt, shr = Math.round(S.splitHr[0] / (S.splitHr[1] || 1));
        S.splits.push({ km: S.splits.length + 1, sec: sec, hr: shr, elev: Math.round(e - (S._splitElev || 0)) }); S._splitElev = e;
        S.splitAt = S.elapsed; S.splitHr = [0, 0];
        S.toast = 'Km ' + S.splits.length + ' · ' + fmtPace(sec) + ' · Ø ' + shr + ' bpm'; S.toastUntil = Date.now() + 4000; vibrate([20, 50, 20]);
      }
    }
    if (S.type === 'hiit' && phase === 'work') S.roundPeak = Math.max(S.roundPeak, hr);
    if (ph) {
      var doneP = ph.dist ? S.distance - S.phaseDist >= ph.dist : S.elapsed - S.phaseStart >= ph.sec;
      if (doneP) {
        if (ph.phase === 'work') {
          var rt = S.elapsed - S.phaseStart, rp = ph.dist ? rt / ph.dist : 0;
          S.repTimes.push(rp);
          if (S.type === 'hiit') { S.roundPeaks.push(S.roundPeak); S.roundPeak = 0; }
          if (S.unit) { var ok = rp <= S.unit.paceHi + 3; S.check = { ok: ok, text: 'Runde ' + ph.rep + ' · ' + fmtPace(rp) + ' /km · ' + (ok ? 'passt' : 'zu langsam') }; }
        }
        S.pi++; S.phaseStart = S.elapsed; S.phaseDist = S.distance;
        var nx = S.plan[S.pi];
        if (nx) { S.toast = nx.phase === 'work' ? 'Los.' : (nx.phase === 'rest' ? 'Pause.' : (nx.phase === 'cool' ? 'Auslaufen.' : '')); S.toastUntil = Date.now() + 2500; vibrate([30, 80, 30]); }
        else { S.plan = null; S.goalHit = true; S.toast = 'Ziel erreicht.'; S.toastUntil = Date.now() + 3000; vibrate([40, 60, 40]); }
      }
    }
    if (!S.goalHit && ((S.goal.type === 'distance' && S.distance >= S.goal.value) || (S.goal.type === 'time' && S.elapsed >= S.goal.value * 60))) { S.goalHit = true; S.toast = 'Ziel erreicht.'; S.toastUntil = Date.now() + 3000; vibrate([40, 60, 40]); }
    if (S.toast && Date.now() > S.toastUntil) S.toast = null;
    return null;
  }
  function cardioSnapshot(S) {
    var ph = S.plan ? S.plan[S.pi] : null, iv = null;
    if (S.unit || S.goal.type === 'intervals') {
      var reps = S.unit ? S.unit.reps : (S.plan ? S.plan.filter(function (x) { return x.phase === 'work'; }).length : 0) || S.repTimes.length;
      if (ph) {
        var remain = ph.dist ? null : ph.sec - (S.elapsed - S.phaseStart);
        var remDist = ph.dist ? ph.dist - (S.distance - S.phaseDist) : null;
        iv = { phase: ph.phase, rep: ph.rep || 1, reps: reps, remain: remain, remainText: remDist != null ? Math.max(0, Math.round(remDist * 1000)) + ' m' : null, remainUnit: remDist != null ? 'bis zur Pause' : null, progress: ph.dist ? (S.distance - S.phaseDist) / ph.dist : (S.elapsed - S.phaseStart) / ph.sec, check: S.check, workLabel: S.unit ? 'Schnell' : 'Belastung', restLabel: S.unit ? 'Trab' : 'Pause' };
      } else iv = { phase: 'cool', rep: reps, reps: reps, remain: 0, remainText: 'geschafft', remainUnit: 'Halten zum Beenden', check: S.check };
    }
    var last = S.splits[S.splits.length - 1];
    return {
      type: S.type, mode: S.mode, goal: S.goal, elapsed: S.elapsed, total: S.total, distance: S.distance, pace: S.pace, avgPace: S.distance > 0.05 ? S.elapsed / S.distance : null,
      speed: S.pace ? 3600 / S.pace : 0, avgSpeed: S.distance > 0.05 ? S.distance / (S.elapsed / 3600) : 0, pace100: S.pace ? S.pace / 10 : null,
      hr: Math.round(S.hr), hrAvg: S.hrN ? Math.round(S.hrSum / S.hrN) : null, hrMax: S.hrMax || null, zone: hrZoneOf(S.hr, S.maxHr), hrSeries: S.hrSeries, zoneSec: S.zoneSec,
      kcal: S.kcal, elev: S.elevGain, cadence: S.type === 'run' ? (ph && ph.phase === 'work' ? 178 : 166) : null, steps: Math.round(S.distance * 1350),
      splits: S.splits, route: S.route, paused: S.paused, hrState: S.hrState, gpsAcc: S.gpsAcc, laps: S.laps, roundPeak: S.roundPeak || null,
      lastSplit: last && S.type !== 'swim' ? 'Km ' + last.km + ' · ' + fmtPace(last.sec) + ' · Ø ' + last.hr + ' bpm' + (S.goal.type === 'distance' && S.goal.value > S.distance ? ' · noch ' + formatNumber(S.goal.value - S.distance, 2) + ' km' : '') : null,
      interval: iv, toast: S.toast
    };
  }
  function cardioResult(S) {
    var km = S.distance > 0.05 ? S.distance : 0;
    var avg = km ? S.elapsed / km : null, reps = S.repTimes.filter(Boolean);
    var repAvg = reps.length ? reps.reduce(function (a, b) { return a + b; }, 0) / reps.length : null;
    var badges = [];
    if (S.goalHit) badges.push({ icon: 'flag', text: 'Ziel erreicht' });
    if (km >= 5 && avg && avg < 330) badges.push({ icon: 'trophy', text: 'Schnellste 5 km seit Juli' });
    var sentence = S.unit ? (repAvg ? 'Starke Intervalle. Im Schnitt ' + fmtPace(repAvg) + ' /km, Ziel war ' + fmtPace(S.unit.paceLo) + '–' + fmtPace(S.unit.paceHi) + '.' : 'Intervalle beendet.') : (avg && avg < 320 ? 'Starker Lauf.' : (S.hrSum / (S.hrN || 1) < 140 ? 'Lockere Einheit.' : 'Solide Einheit.'));
    var corr = [];
    if (S.mode === 'Laufband') corr.push({ label: 'Distanz (km)', value: formatNumber(km, 2) });
    if (S.type === 'bike') { corr.push({ label: 'Distanz (km)', value: formatNumber(km, 1) }); corr.push({ label: 'Ø Leistung (Watt)', value: '' }); }
    if (S.type === 'swim') corr.push({ label: 'Bahnen', value: S.laps });
    return {
      type: S.type, title: S.title, start: S.startClock, end: nowClock(), durationSec: S.total, activeSec: S.elapsed, distance: km, avgPace: avg,
      hrAvg: S.hrN ? Math.round(S.hrSum / S.hrN) : null, hrMax: S.hrMax, kcal: S.kcal, elev: S.elevGain, cadence: S.type === 'run' ? 169 : null, hrRecovery: 23,
      zonesSec: S.zoneSec, splits: S.splits, route: S.route.length > 2 ? S.route : null, rounds: S.roundPeaks.length ? S.roundPeaks : null, badges: badges, sentence: sentence,
      rule: S.unit ? 'Die Wiederholungen lagen gleichmäßig im Zielbereich, der Puls kam in den Trabpausen gut herunter. Am Sonntag folgt die lange Runde – locker, Zone 2.' : 'Gleichmäßiges Tempo, der Puls blieb überwiegend in Zone 2 und 3. Gute Grundlage für die nächste Schlüssel-Einheit.',
      nutrition: 'Heute ' + Math.round(S.kcal) + ' kcal verbrannt – Protein-Ziel im Blick: noch 40 g offen.', corrections: corr, unit: S.unit, repAvg: repAvg
    };
  }

  function newStrength(tpl) {
    return {
      title: tpl ? tpl.name : 'Freies Training', elapsed: 0, cur: 0, hr: 90, hrSeries: [], zone: 0, peakLast: null, drops: [], volume: 0, kcal: 0, rest: null, restOver: false, restDefault: 90, prFlash: -1, hrState: 'connected', hrSum: 0, hrN: 0, hrMax: 0, startClock: nowClock(),
      exercises: tpl ? tpl.exercises.map(function (e) {
        return { name: e.name, last: e.last, bodyweight: !!e.bodyweight, ref: e.kg * (1 + e.reps / 30), sets: Array.apply(null, Array(e.sets)).map(function () { return { kg: e.kg, reps: e.reps, done: false }; }) };
      }) : []
    };
  }
  function nextOpen(K, from) {
    for (var k = 0; k < K.exercises.length; k++) { var i = (from + k) % K.exercises.length; if (K.exercises[i].sets.some(function (s) { return !s.done; })) return i; }
    return from;
  }
  function stepStrength(K, dt) {
    K.elapsed += dt;
    var resting = K.rest && K.rest.left > 0;
    var target = resting || K.restOver ? 104 : 146;
    K.hr += (target - K.hr) * Math.min(1, dt / (resting ? 22 : 12)) + (Math.random() - 0.5) * 1.4;
    var hr = Math.round(K.hr); K.hrSum += hr * dt; K.hrN += dt; K.hrMax = Math.max(K.hrMax, hr); K.zone = hrZoneOf(hr, 187);
    if (!K.hrSeries.length || K.elapsed - (K._t || 0) >= 4) { K.hrSeries.push(hr); K._t = K.elapsed; if (K.hrSeries.length > 70) K.hrSeries.shift(); }
    K.kcal += dt / 60 * hr * 0.055;
    if (resting) {
      K.rest.left -= dt;
      if (!K.rest.recovered && hr <= K.rest.from - 25) K.rest.recovered = true;
      if (K.rest.left <= 0) { K.drops.push(K.rest.from - hr); K.dropAvg = Math.round(K.drops.reduce(function (a, b) { return a + b; }, 0) / K.drops.length); K.rest = null; K.restOver = true; vibrate([30, 80, 30]); }
    }
  }
  function strengthResult(K) {
    var sets = 0, reps = 0, prs = [];
    K.exercises.forEach(function (e) { var best = null; e.sets.forEach(function (s) { if (s.done) { sets++; reps += s.reps; if (s.pr && (!best || s.kg > best.kg)) best = s; } }); if (best) prs.push(e.name + ' ' + formatNumber(best.kg, best.kg % 1 ? 1 : 0) + ' kg'); });
    return {
      type: 'strength', title: K.title, start: K.startClock, end: nowClock(), durationSec: K.elapsed, sets: sets, reps: reps, volume: Math.round(K.volume), hrAvg: K.hrN ? Math.round(K.hrSum / K.hrN) : null, hrMax: K.hrMax, kcal: K.kcal,
      badges: prs.map(function (x) { return { icon: 'trophy', text: 'Bestwert: ' + x }; }), sentence: prs.length > 1 ? 'Starke Einheit mit ' + prs.length + ' neuen Bestwerten.' : prs.length ? 'Starke Einheit mit neuem Bestwert.' : (sets ? 'Saubere Einheit.' : 'Kurze Einheit.'),
      rule: 'Der Puls fiel in den Pausen ' + (K.dropAvg ? 'im Schnitt um ' + K.dropAvg + ' bpm' : 'gut') + '. Beim nächsten Mal kannst du beim Bankdrücken 82,5 kg für 8 versuchen.',
      exercises: K.exercises, zonesSec: null
    };
  }

  /* ---------- Fensterinhalt mit Übergang ----------
     Der bisherige Bildschirm bleibt stehen, bis der neue angekommen ist:
     grow   – aus der Kachel, die man angetippt hat (Seite wächst aus ihr, der Titel fliegt mit)
     ungrow – zurück in diese Kachel
     push / pop – seitlich, wenn es keine Kachel gibt (Ziel-Einheit → Abschluss)
     reveal – Kreis aus dem Startknopf in den Countdown
     live   – nach dem Countdown blendet Live über das Kupfer
     settle – Training endet: Live tritt zurück, der Abschluss baut sich auf
     fade   – Ziel anlegen → Plan wird erstellt → Plan */
  var WIN_EASE = 'cubic-bezier(.32,.72,0,1)', WIN_LUXE = 'cubic-bezier(.22,1,.36,1)', WIN_IO = 'cubic-bezier(.65,0,.35,1)';
  function WinStage(p) {
    var last = useRef(null), out = useState(null), seq = useRef(0);
    var stage = useRef(null), inEl = useRef(null), outEl = useRef(null);
    var cur = { k: p.k, node: p.children, dark: p.dark };
    if (last.current && last.current.k !== p.k) {
      var prev = last.current; last.current = cur;
      if (p.tr && !prefersReduced()) { seq.current += 1; out[1](assign({}, prev, { tr: p.tr, seq: seq.current })); }
      else if (out[0]) out[1](null);
    } else last.current = cur;
    var o = out[0];
    useLayoutEffect(function () {
      if (!o) return undefined;
      var A = inEl.current, B = outEl.current, S = stage.current;
      if (!A || !B || !S) { out[1](null); return undefined; }
      var f = zoomFrame(S), W = f.W, H = f.H, tr = o.tr, anims = [], clones = [], hidden = [], end = 0;
      function an(el, kf, opt) {
        if (!el || !el.animate) return;
        var o2 = assign({ duration: 560, easing: WIN_EASE, fill: 'both', delay: 0 }, opt);
        anims.push(el.animate(kf, o2)); end = Math.max(end, o2.delay + o2.duration);
      }
      function inset(r, rad) { return 'inset(' + r.y.toFixed(1) + 'px ' + (W - r.x - r.w).toFixed(1) + 'px ' + (H - r.y - r.h).toFixed(1) + 'px ' + r.x.toFixed(1) + 'px round ' + rad.toFixed(1) + 'px)'; }
      var FULL = 'inset(0px 0px 0px 0px round 0px)';
      function pageBox(r) { return 'translate(' + r.x.toFixed(1) + 'px,' + r.y.toFixed(1) + 'px) scale(' + (r.w / W).toFixed(4) + ')'; }
      if (tr.restore != null) A.scrollTop = tr.restore;
      if (tr.type === 'grow' && tr.rect) {
        var r = tr.rect, rad = tr.rect.radius || 22;
        /* Paare mit data-wz fliegen: erst messen, dann bewegen */
        var src = tr.src && tr.src.isConnected ? tr.src : null, pairs = [];
        if (src) {
          var dests = {}; Array.prototype.forEach.call(A.querySelectorAll('[data-wz]'), function (el) { dests[el.getAttribute('data-wz')] = el; });
          var srcs = Array.prototype.slice.call(src.querySelectorAll('[data-wz]')); if (src.hasAttribute('data-wz')) srcs.unshift(src);
          srcs.forEach(function (a) { var b = dests[a.getAttribute('data-wz')]; if (b) pairs.push({ a: a, b: b, A: rectIn(a, f), B: rectIn(b, f) }); });
          src.style.visibility = 'hidden'; hidden.push(src);
        }
        A.style.zIndex = '2';
        an(A, [{ clipPath: inset(r, rad) }, { clipPath: FULL }], {});
        if (A.firstElementChild) {
          A.firstElementChild.style.transformOrigin = '0 0';
          an(A.firstElementChild, [{ transform: pageBox(r), opacity: 0 }, { opacity: 1, offset: 0.3 }, { transform: 'none', opacity: 1 }], {});
        }
        an(B, [{ transform: 'scale(1)', opacity: 1 }, { transform: 'scale(.94)', opacity: 0 }], { duration: 420, easing: WIN_LUXE });
        pairs.forEach(function (pr) {
          var ca = flyClone(pr.a), cb = flyClone(pr.b);
          [ca, cb].forEach(function (c) { c.el.classList.add('ng-wflight'); S.appendChild(c.el); clones.push(c.el); });
          pr.b.style.visibility = 'hidden'; hidden.push(pr.b);
          var sA = pr.A.h / ca.h, sB = pr.B.h / ca.h, tA = pr.A.h / cb.h, tB = pr.B.h / cb.h;
          an(ca.el, [{ transform: 'translate(' + pr.A.x + 'px,' + pr.A.y + 'px) scale(' + sA + ')', opacity: 1 }, { opacity: 0, offset: 0.45 }, { transform: 'translate(' + pr.B.x + 'px,' + pr.B.y + 'px) scale(' + sB + ')', opacity: 0 }], {});
          an(cb.el, [{ transform: 'translate(' + pr.A.x + 'px,' + pr.A.y + 'px) scale(' + tA + ')', opacity: 0 }, { opacity: 0, offset: 0.12 }, { opacity: 1, offset: 0.5 }, { transform: 'translate(' + pr.B.x + 'px,' + pr.B.y + 'px) scale(' + tB + ')', opacity: 1 }], {});
        });
      } else if (tr.type === 'ungrow' && tr.rect) {
        var r2 = tr.rect;
        B.style.zIndex = '2';
        an(B, [{ clipPath: FULL }, { clipPath: inset(r2, r2.radius || 22) }], { duration: 520 });
        if (B.firstElementChild) {
          B.firstElementChild.style.transformOrigin = '0 0';
          var sc = B.scrollTop, box = { x: r2.x, y: r2.y + sc * (1 - r2.w / W), w: r2.w };
          an(B.firstElementChild, [{ transform: 'none', opacity: 1 }, { opacity: 1, offset: 0.55 }, { transform: pageBox(box), opacity: 0 }], { duration: 520 });
        }
        an(A, [{ transform: 'scale(.94)', opacity: 0.2 }, { transform: 'scale(1)', opacity: 1 }], { duration: 520, easing: WIN_LUXE });
      } else if (tr.type === 'push') {
        A.style.zIndex = '2';
        an(A, [{ transform: 'translateX(' + W + 'px)' }, { transform: 'translateX(0)' }], { duration: 520 });
        an(B, [{ transform: 'translateX(0)', opacity: 1 }, { transform: 'translateX(' + (-W * 0.28) + 'px)', opacity: 0.3 }], { duration: 520 });
      } else if (tr.type === 'pop') {
        B.style.zIndex = '2';
        an(B, [{ transform: 'translateX(0)' }, { transform: 'translateX(' + W + 'px)' }], { duration: 480 });
        an(A, [{ transform: 'translateX(' + (-W * 0.28) + 'px)', opacity: 0.3 }, { transform: 'translateX(0)', opacity: 1 }], { duration: 480 });
      } else if (tr.type === 'reveal') {
        var pt = tr.point || { x: W / 2, y: H - 80 }, R = Math.hypot(Math.max(pt.x, W - pt.x), Math.max(pt.y, H - pt.y)) + 4;
        A.style.zIndex = '2';
        an(A, [{ clipPath: 'circle(0px at ' + pt.x + 'px ' + pt.y + 'px)' }, { clipPath: 'circle(' + R + 'px at ' + pt.x + 'px ' + pt.y + 'px)' }], { duration: 620, easing: WIN_IO });
        an(B, [{ opacity: 1 }, { opacity: 0.6 }], { duration: 620 });
      } else if (tr.type === 'live') {
        A.style.zIndex = '2';
        an(A, [{ opacity: 0, transform: 'scale(1.04)' }, { opacity: 1, transform: 'scale(1)' }], { duration: 520, easing: WIN_LUXE });
      } else if (tr.type === 'settle') {
        an(B, [{ transform: 'scale(1)', opacity: 1 }, { transform: 'scale(.92)', opacity: 0 }], { duration: 380, easing: 'cubic-bezier(.4,0,1,1)' });
        an(A, [{ opacity: 0 }, { opacity: 1 }], { duration: 420, delay: 160, easing: 'ease' });
        var col = A.querySelector('.ng-win-col');
        if (col) Array.prototype.slice.call(col.children, 0, 6).forEach(function (el, i) {
          if (el.classList.contains('ng-dock')) an(el, [{ transform: 'translateY(60px)', opacity: 0 }, { transform: 'none', opacity: 1 }], { duration: 560, delay: 420, easing: WIN_LUXE });
          else an(el, [{ transform: 'translateY(26px)', opacity: 0 }, { transform: 'none', opacity: 1 }], { duration: 640, delay: 200 + i * 70, easing: WIN_LUXE });
        });
      } else {
        an(B, [{ opacity: 1 }, { opacity: 0 }], { duration: 260, easing: 'ease' });
        an(A, [{ opacity: 0, transform: 'translateY(16px)' }, { opacity: 1, transform: 'none' }], { duration: 520, delay: 120, easing: WIN_LUXE });
      }
      var my = o.seq, t = setTimeout(done, end + 40);
      function done() {
        clearTimeout(t);
        anims.forEach(function (a) { try { a.cancel(); } catch (e) { } });
        clones.forEach(function (c) { c.remove(); });
        hidden.forEach(function (el) { el.style.visibility = ''; });
        if (A) { A.style.zIndex = ''; if (A.firstElementChild) A.firstElementChild.style.transformOrigin = ''; }
        if (seq.current === my) out[1](null);
      }
      return done;
    }, [o && o.seq]);
    return h('div', { ref: stage, className: 'ng-wstage' },
      o ? h('div', { key: o.k, ref: outEl, className: cx('ng-trwin-body is-out', !o.dark && 'ng-trwin-scroll'), 'aria-hidden': 'true' }, o.node) : null,
      h('div', { key: p.k, ref: inEl, className: cx('ng-trwin-body is-in', !p.dark && 'ng-trwin-scroll') }, p.children));
  }

  function TrainingArea(p) {
    var D = useState(function () { return clone(p.data || {}); }), data = D[0];
    function upd(fn) { D[1](function (o) { var n = clone(o); fn(n); return n; }); }
    var W = useState(null), win = W[0];
    var M = useState(false), minimized = M[0];
    var PG = useState([]), pages = PG[0], pid = useRef(0), pageEls = useRef({});
    var CL = useState(false), closing = CL[0], clT = useRef(0);
    var Z = useState(null), zoomGoal = Z[0];
    var ZG = useState(null);
    var ZP = useState('closed');
    useEffect(function () { if (ZP[0] === 'closed' && !zoomGoal) ZG[1](null); }, [ZP[0], zoomGoal]);
    var DLG = useState(null), dialog = DLG[0];
    var AR = useState(false);
    var sess = useRef(null), kind = useRef(null);
    var tk = useState(0);
    var scrollRef = useRef(null), tabRef = useRef(null), zoomSrc = useRef(null);
    var sc = useState(false);
    var running = !!sess.current && (kind.current === 'cardio' || kind.current === 'strength') && win && (win.screen === 'live' || win.screen === 'strength');

    useEffect(function () {
      if (!running) return undefined;
      var iv = setInterval(function () {
        var S = sess.current; if (!S) return;
        var boost = window.__ngSim || 1;
        if (kind.current === 'cardio') stepCardio(S, 0.25 * SIM_CARDIO * boost); else stepStrength(S, 0.25 * SIM_STRENGTH * boost);
        tk[1](function (x) { return x + 1; });
      }, 250);
      return function () { clearInterval(iv); };
    }, [running]);

    var windowOpen = !!win && !minimized && !closing;
    var anyPage = pages.some(function (x) { return x.open; });
    useEffect(function () { if (p.onState) p.onState({ windowOpen: windowOpen, pageOpen: anyPage || ZP[0] !== 'closed', running: running, paused: running && kind.current === 'cardio' && sess.current.paused, detected: !!data.detected }); }, [windowOpen, anyPage, ZP[0], running, running && kind.current === 'cardio' && sess.current && sess.current.paused, !!data.detected]);

    var winRef = useRef(null);
    function isEl(x) { return !!(x && x.nodeType === 1 && x.isConnected); }
    function relRect(el) { if (!isEl(el) || !winRef.current) return null; var r = rectIn(el, zoomFrame(winRef.current)); r.radius = radiusOf(el, r.w); return r; }
    function curScroll() { var b = winRef.current && winRef.current.querySelector('.ng-trwin-body.is-in'); return b ? b.scrollTop : 0; }
    function open(screen, extra) { clearTimeout(clT.current); CL[1](false); M[1](false); W[1](assign({ screen: screen, stack: [] }, extra || {})); }
    function go(screen, extra, tr) { W[1](assign({ screen: screen, stack: [], tr: tr }, extra || {})); }
    /* Weiter im Fenster: aus der angetippten Kachel heraus, sonst seitlich */
    function push(screen, extra, el) {
      var rc = relRect(el), sc0 = curScroll();
      W[1](function (w) { return assign({ screen: screen, stack: (w ? w.stack.concat([assign({}, w, { scrollTop: sc0 })]) : []), from: rc, tr: rc ? { type: 'grow', rect: rc, src: el } : { type: 'push' } }, extra || {}); });
    }
    function back() { W[1](function (w) { if (!w || !w.stack.length) return null; var pv = w.stack[w.stack.length - 1]; return assign({}, pv, { tr: w.from ? { type: 'ungrow', rect: w.from, restore: pv.scrollTop } : { type: 'pop', restore: pv.scrollTop } }); }); }
    function centerOf(el) { var r = relRect(el); return r ? { x: r.x + r.w / 2, y: r.y + r.h / 2 } : null; }
    /* Fenster gleitet nach unten weg, erst danach verschwindet es */
    function close() {
      clearTimeout(clT.current); CL[1](true);
      clT.current = setTimeout(function () { W[1](null); M[1](false); CL[1](false); }, prefersReduced() ? 0 : 420);
    }
    useEffect(function () { return function () { clearTimeout(clT.current); }; }, []);
    /* Seiten zoomen aus dem Element, das sie geöffnet hat (wie auf der Startseite) */
    function pushPage(kindP, props, src) { pid.current += 1; var id = pid.current; PG[1](function (a) { return a.concat([{ id: id, kind: kindP, props: props || {}, src: src || null, open: true }]); }); }
    function popPage() { PG[1](function (a) { for (var i = a.length - 1; i >= 0; i--) if (a[i].open) { var b = a.slice(); b[i] = assign({}, a[i], { open: false }); return b; } return a; }); }
    function closePage(id) { PG[1](function (a) { return a.map(function (x) { return x.id === id && x.open ? assign({}, x, { open: false }) : x; }); }); }
    function dropPage(id) { PG[1](function (a) { return a.filter(function (x) { return !(x.id === id && !x.open); }); }); delete pageEls.current[id]; }

    function startPlanned(el) {
      var t = data.today, inWin = !!win && isEl(el);
      if (t && t.unit) { if (inWin) push('setup', { type: t.type || 'run', unit: t.unit }, el); else open('setup', { type: t.type || 'run', unit: t.unit }); }
      else if (t && t.template) startStrength(t.template, inWin ? el : null); else open('picker');
    }
    /* Start: Kreis aus dem Knopf in den Countdown */
    function startCardio(settings, unit, el) { sess.current = newCardio(settings, unit, data.maxHr); kind.current = 'cardio'; go('countdown', null, { type: 'reveal', point: centerOf(el) }); }
    function startStrength(tpl, el) {
      sess.current = newStrength(tpl); kind.current = 'strength';
      if (win) { var rc = relRect(el); go('strength', null, rc ? { type: 'grow', rect: rc, src: el } : { type: 'fade' }); } else open('strength');
    }
    function endSession() {
      var S = sess.current, k = kind.current;
      if (!S) return;
      var r = k === 'cardio' ? cardioResult(S) : strengthResult(S);
      sess.current = null; kind.current = null;
      if (r.unit && r.repAvg) {
        var g = (data.goals || [])[0];
        W[1]({ screen: 'review', stack: [], tr: { type: 'settle' }, result: r, review: { event: g ? g.event : '', sub: r.unit.title + ' · Ø ' + fmtPace(r.repAvg) + ' /km · Ziel war ' + fmtPace(r.unit.paceLo) + '–' + fmtPace(r.unit.paceHi), before: g ? g.forecast : '', after: '55:22', diff: '−18 s · Ziel 55:00 rückt näher', week: g ? g.week : 5, weeks: g ? g.weeks : 9, units: data.plan ? data.plan.thisWeek.map(function (u) { return u.day === 'Fr' ? assign({}, u, { state: 'done' }) : u; }) : [], ai: 'Gleichmäßige Wiederholungen, die letzte war die schnellste. Am Sonntag die lange Runde locker halten; ab Woche 6 beginnt die spezifische Phase mit Tempo-Läufen.' } });
      } else W[1]({ screen: 'summary', stack: [], tr: { type: 'settle' }, result: r });
      M[1](false);
    }
    function saveResult(r, extra) {
      var meta = r.type === 'strength' ? (r.exercises || []).filter(function (e) { return setsDone(e); }).length + ' Übungen · ' + formatNumber(r.volume || 0) + ' kg' : (r.distance ? formatNumber(r.distance, 2) + ' km · Ø ' + (r.hrAvg || '–') + ' bpm' : (r.hrAvg ? 'Ø ' + r.hrAvg + ' bpm' : ''));
      upd(function (n) {
        var w = { id: 'n' + Date.now(), type: r.type, title: r.title, when: r.fromDetected ? 'Do, ' + r.start : 'Heute, ' + r.start, meta: meta, duration: Math.max(1, Math.round(r.durationSec / 60)) + ' min', pr: (r.badges || []).some(function (b) { return /Bestwert/.test(b.text); }), result: r, source: r.fromDetected ? 'detected' : (r.source || 'app'), weekLabel: 'Diese Woche · Woche 45' };
        n.recent.unshift(w); n.justSaved = w.id;
        setTimeout(function () { upd(function (m) { if (m.justSaved === w.id) m.justSaved = null; }); }, 2600);
        if (extra.counts && !n.week.paused) n.week.done += 1;
        if (r.fromDetected) { n.detected = null; n.week.days[3] = { d: 'Do', state: 'done', title: r.title }; }
        else if (n.today && (n.today.state === 'goal' || n.today.state === 'template') && r.unit) {
          n.week.days[4] = assign({}, n.week.days[4], { state: 'done' });
          n.today = { state: 'done', type: r.type, title: r.title, meta: meta + ' · ' + w.duration };
          if (n.goals && n.goals[0]) { n.goals[0].forecast = '55:22'; }
        }
      });
      close();
    }

    var tabData = assign({}, data);
    if (sess.current && minimized) {
      var S0 = sess.current;
      tabData.today = { state: 'running', title: S0.title, elapsed: fmtSec(S0.elapsed), paused: !!S0.paused };
    }
    var plan = data.plan;
    var goalForZoom = zoomGoal || ZG[0];

    /* --- Fensterinhalt --- */
    var content = null, dark = false;
    if (win) {
      var s = win.screen;
      if (s === 'picker') content = h(StartPicker, {
        data: data, now: data.now, onClose: close, onPlanStart: startPlanned, onSensor: function () { DLG[1]('sensor'); },
        onTemplate: function (t, el) { startStrength(t, el); }, onFree: function (el) { startStrength(null, el); }, onCardio: function (t, el) { push('setup', { type: t }, el); },
        onRepeat: function (el) { startCardio(assign(defaultSetup('run'), data.repeat.settings), null, el); }, onLog: function (el) { push('log', null, el); }, onEditTemplates: function (el) { push('templates', null, el); }
      });
      else if (s === 'setup') content = h(CardioSetup, { key: win.type, type: win.type, unit: win.unit, sensors: data.sensors, maxHr: data.maxHr, onBack: win.stack.length ? back : close, onInfo: function () { DLG[1]('info'); }, onSensor: function () { DLG[1]('sensor'); }, onStart: function (st, el) { startCardio(st, win.unit, el); } });
      else if (s === 'countdown') { dark = true; content = h(Countdown, { onDone: function () { go('live', null, { type: 'live' }); } }); }
      else if (s === 'live' && sess.current) {
        dark = true;
        var S = sess.current;
        content = h(CardioLive, {
          live: cardioSnapshot(S), onMinimize: function () { M[1](true); },
          onPause: function () { S.paused = true; vibrate(20); tk[1](function (x) { return x + 1; }); }, onResume: function () { S.paused = false; vibrate(20); tk[1](function (x) { return x + 1; }); },
          onLap: function () { if (S.type === 'swim') S.laps++; else { S.toast = 'Runde ' + (S.splits.length + 1) + ' · ' + fmtSec(S.elapsed - S.splitAt); S.toastUntil = Date.now() + 2500; } vibrate(15); tk[1](function (x) { return x + 1; }); },
          onEnd: endSession
        });
      } else if (s === 'strength' && sess.current) {
        dark = true;
        var K = sess.current;
        function bump() { tk[1](function (x) { return x + 1; }); }
        content = h(StrengthLive, {
          session: K, templates: data.templates, onMinimize: function () { M[1](true); }, onEnd: endSession, onSensor: function () { DLG[1]('sensor'); },
          onSetDone: function () {
            var e = K.exercises[K.cur], i = e.sets.findIndex(function (x) { return !x.done; }); if (i < 0) return;
            var st = e.sets[i]; st.done = true; K.volume += st.kg * st.reps; K.peakLast = Math.round(K.hr + 6);
            if (!e.bodyweight && st.kg * (1 + st.reps / 30) > e.ref + 0.01) { st.pr = true; K.prFlash = i; setTimeout(function () { K.prFlash = -1; bump(); }, 1400); vibrate([20, 40, 60]); } else vibrate(35);
            K.rest = { left: K.restDefault, total: K.restDefault, from: K.peakLast, recovered: false }; K.restOver = false;
            if (!e.sets.some(function (x) { return !x.done; })) K.cur = nextOpen(K, K.cur);
            bump();
          },
          onUndo: function (ei, si) { var st = K.exercises[ei].sets[si]; st.done = false; st.pr = false; K.volume -= st.kg * st.reps; K.cur = ei; bump(); },
          onStep: function (ei, si, f, d) { var st = K.exercises[ei].sets[si]; if (f === 'kg') st.kg = Math.max(0, st.kg + d * 2.5); else st.reps = Math.max(1, st.reps + d); K.exercises[ei].sets.forEach(function (x, k) { if (k > si && !x.done) x[f] = st[f]; }); bump(); },
          onAddSet: function () { var e = K.exercises[K.cur]; if (!e) return; var l = e.sets[e.sets.length - 1] || { kg: 0, reps: 10 }; e.sets.push({ kg: l.kg, reps: l.reps, done: false }); bump(); },
          onAddExercise: function (name) { K.exercises.push({ name: name, last: null, bodyweight: false, ref: 9999, sets: [{ kg: 20, reps: 10, done: false }, { kg: 20, reps: 10, done: false }, { kg: 20, reps: 10, done: false }] }); if (K.exercises.length === 1) K.cur = 0; bump(); },
          onSelect: function (i) { K.cur = i; bump(); },
          onMenu: function (i, a) {
            var ex2 = K.exercises;
            if (a === 'now') K.cur = i;
            else if (a === 'up' && i > 0) { var t1 = ex2[i - 1]; ex2[i - 1] = ex2[i]; ex2[i] = t1; if (K.cur === i) K.cur = i - 1; else if (K.cur === i - 1) K.cur = i; }
            else if (a === 'down' && i < ex2.length - 1) { var t2 = ex2[i + 1]; ex2[i + 1] = ex2[i]; ex2[i] = t2; if (K.cur === i) K.cur = i + 1; else if (K.cur === i + 1) K.cur = i; }
            else if (a === 'remove') { ex2.splice(i, 1); K.cur = Math.min(K.cur, Math.max(0, ex2.length - 1)); }
            bump();
          },
          onRestAdd: function () { if (K.rest) { K.rest.left += 30; K.rest.total += 30; } bump(); },
          onRestSkip: function () { if (K.rest) { K.drops.push(K.rest.from - Math.round(K.hr)); K.dropAvg = Math.round(K.drops.reduce(function (a, b) { return a + b; }, 0) / K.drops.length); } K.rest = null; K.restOver = false; bump(); }
        });
      } else if (s === 'review') content = h(GoalReview, { review: win.review, onNext: function () { go('summary', { result: win.result }, { type: 'push' }); } });
      else if (s === 'summary') content = h(WorkoutSummary, { key: 'sum', result: win.result, data: data, renderStrength: StrengthSummaryParts, onSave: function (x) { saveResult(win.result, x); }, onDiscard: close });
      else if (s === 'log') content = h(LogPage, { templates: data.templates, onBack: win.stack.length ? back : null, onClose: close, onSave: function (F) { saveResult({ type: F.type, title: F.name || TYPE_META[F.type].label, start: F.from, durationSec: 70 * 60, hrAvg: 128, volume: 0, exercises: [], badges: [], fromDetected: false, source: 'log' }, { counts: true }); } });
      else if (s === 'templates') content = h(TemplatesPage, { templates: data.templates, onBack: win.stack.length ? back : close, onChange: function (a) { upd(function (n) { n.templates = a; }); } });
      else if (s === 'adopt') content = h(AdoptSheet, {
        item: data.detected, onClose: close, onReject: function () { upd(function (n) { n.detected = null; }); close(); },
        onAdopt: function (x) {
          var d = data.detected, tpl = x.template ? data.templates.filter(function (t) { return t.name === x.template; })[0] : null;
          var K2 = newStrength(tpl); K2.exercises.forEach(function (e) { e.sets.forEach(function (st) { st.done = true; st.est = true; }); });
          var vol = 0; K2.exercises.forEach(function (e) { e.sets.forEach(function (st) { vol += st.kg * st.reps; }); });
          W[1]({ screen: 'summary', stack: [], tr: { type: 'push' }, result: { type: x.type, title: tpl ? tpl.name : TYPE_META[x.type].label, start: d.from, end: d.to, durationSec: x.minutes * 60, hrAvg: 118, hrMax: 156, kcal: 312, sets: tpl ? 15 : null, reps: tpl ? 141 : null, volume: tpl ? vol : 0, exercises: tpl ? K2.exercises : null, sentence: 'Aus Bewegung, Puls und Ort erkannt. Die Sätze sind aus der Vorlage geschätzt.', rule: 'Erkannt am Fitnessstudio, 45 Minuten mit Puls-Spitzen wie bei Satzarbeit.', badges: [], fromDetected: true } });
        }
      });
      else if (s === 'goalForm') content = h(GoalForm, { replaces: (data.goals || []).length ? (data.goals[0].title) : null, onClose: close, onCreate: function (f) { go('goalLoading', { form: f }, { type: 'fade' }); } });
      else if (s === 'goalLoading') {
        var nf = win.form, ng = assign({}, (data.goals || [])[0] || {}, plan && plan.goalTemplate, { event: nf.name || 'Ziel', date: nf.date, dateLong: nf.dateLong, days: nf.inDays, title: nf.kind === 'run' ? formatNumber(nf.km, nf.km % 1 ? 1 : 0) + ' km unter ' + fmtSec(nf.time) : (nf.kind === 'strength' ? nf.ex + ' ' + formatNumber(nf.kg) + ' kg × ' + nf.reps : nf.title), target: nf.kind === 'run' ? fmtSec(nf.time) : '', start: fmtSec(nf.estimate), week: 1, phase: 'Aufbau', forecast: fmtSec(nf.estimate), status: 'Im Plan', kind: nf.kind, tests: [4] });
        content = h(GoalPlanLoading, { goal: ng, onCancel: close, onDone: function () { go('goalAccept', { goal: ng }, { type: 'fade' }); } });
      } else if (s === 'goalAccept') content = h(GoalPlan, {
        mode: 'accept', goal: win.goal, plan: plan, onClose: close, onInfo: function () { DLG[1]('info'); },
        onAccepted: function () { var g2 = win.goal; upd(function (n) { var slot = function (k) { return k === 'run' ? 'run' : 'other'; }; n.goals = [assign({ key: 'g' + Date.now() }, g2)].concat((n.goals || []).filter(function (x) { return slot(x.kind) !== slot(g2.kind); })).slice(0, 2); n.weekPrompt = { raiseTo: 5, strengthTo: 1 }; }); close(); AR[1](true); setTimeout(function () { AR[1](false); }, 1800); if (scrollRef.current) scrollRef.current.scrollTo({ top: 420, behavior: 'smooth' }); }
      });
    }

    /* --- Seiten über dem Tab --- */
    function exPage(e, el) { pushPage('exercise', { exercise: assign({}, data.exerciseDetail, e && e.name ? { name: e.name, group: e.group || data.exerciseDetail.group } : null) }, el); }
    function renderPage(pg, i) {
      var props = pg.props, c, title = '';
      if (pg.kind === 'workouts') { title = 'Workouts'; c = h(WorkoutsPage, { bare: true, data: data, history: data.recent.map(function (w) { return assign({ weekLabel: 'Diese Woche · Woche 45' }, w); }).concat(data.history || []), weekStats: [['Einheiten', data.week.done], ['Trainingszeit', '2:02 h'], ['Ø Intensität', '6,5', 'RPE']], onBack: popPage, onDevelopment: function (el) { pushPage('dev', {}, el); }, onTemplates: function (el) { pushPage('templates', {}, el); }, onNewTemplate: function (el) { pushPage('templates', {}, el); }, onTemplate: function (t) { startStrength(t); }, onWorkout: function (w, el) { pushPage('workout', { workout: w }, el); } }); }
      else if (pg.kind === 'workout') { title = props.workout.title; c = h(WorkoutDetail, { bare: true, workout: workoutWithDetail(props.workout, data), moment: data.moment && data.moment.workout === props.workout.id ? data.moment : null, onBack: popPage, onExercise: exPage, onDelete: function (w) { upd(function (n) { n.recent = n.recent.filter(function (x) { return x.id !== w.id; }); n.history = (n.history || []).filter(function (x) { return x.id !== w.id; }); }); popPage(); } }); }
      else if (pg.kind === 'exercise') { title = props.exercise.name; c = h(ExerciseDetail, { bare: true, exercise: props.exercise, onBack: popPage, onAsk: function () { DLG[1]('ask'); } }); }
      else if (pg.kind === 'dev') { title = 'Entwicklung'; c = h(DevelopmentPage, { bare: true, dev: data.dev, onBack: popPage, onExercise: exPage }); }
      else if (pg.kind === 'templates') { title = 'Vorlagen'; c = h(TemplatesPage, { bare: true, templates: data.templates, onBack: popPage, onChange: function (a) { upd(function (n) { n.templates = a; }); } }); }
      var prevId = i > 0 ? pages[i - 1].id : null;
      var behind = i === 0 ? tabRef : { get current() { return pageEls.current[prevId] || null; } };
      return h('div', { key: pg.id, className: 'ng-trzwrap', ref: function (el) { if (el) pageEls.current[pg.id] = el; } },
        h(ZoomTransition, {
          className: 'ng-trzoom', open: pg.open, scroll: true, label: title, title: title, behindRef: behind,
          sourceRef: function () { return pg.src && pg.src.isConnected ? pg.src : null; },
          onClose: function () { closePage(pg.id); }, onClosed: function () { dropPage(pg.id); }
        }, h('div', { className: 'ng-page', 'data-zoom-scroll': '', ref: markZoomIn }, c)));
    }

    var DIALOGS = {
      info: { title: 'Schlüssel-Einheit', text: (data.today && data.today.info) || 'Die wichtigsten Einheiten der Woche für dein Ziel.' },
      sensor: { title: 'Puls verbinden', text: 'Brustgurt oder Uhr werden gesucht. Verbunden: Polar H10 · 74 bpm.' },
      plan: { title: 'Wochenplanung', text: 'Die Wochenplanung ist ein eigener Ablauf. Hier wird sie nur verlinkt.' },
      ask: { title: 'Frag AyriAI', text: 'Öffnet den Chat mit der Übung als Thema.' }
    };

    return h(React.Fragment, null,
      h('div', { ref: tabRef, className: 'ng-trarea', style: { display: p.visible === false ? 'none' : undefined } },
        h('div', { ref: scrollRef, className: 'ng-trscroll', onScroll: function (e) { var y = e.currentTarget.scrollTop; sc[1](y > 46); if (p.onScroll) p.onScroll(y); } },
          h('div', { className: cx('ng-trcol', AR[0] && 'is-arrived') },
            h(TrainingTab, {
              data: tabData, enter: p.enter,
              onStart: startPlanned, onSlide: p.onSlide, onOther: function () { open('picker'); }, onResume: function () { M[1](false); }, onSwap: function () { DLG[1]('plan'); }, onInfo: function () { DLG[1]('info'); },
              onDetected: function () { open('adopt'); }, onPlanWeek: function () { DLG[1]('plan'); }, onCreateGoal: function () { open('goalForm'); },
              onGoal: function (g, el) { zoomSrc.current = el; ZG[1](g); Z[1](g); },
              onAll: function (el) { pushPage('workouts', {}, el); }, onDevelopment: function (el) { pushPage('dev', {}, el); }, onWorkout: function (w, el) { pushPage('workout', { workout: w }, el); },
              renderEvent: function (t) { return h(EventDayCard, { event: t.event, onStart: startPlanned }); },
              renderPrompt: function (q) { return h(WeekPrompt, { prompt: q, onPick: function (k) { upd(function (n) { n.weekPrompt = null; if (k === 'raise') n.week.goal = q.raiseTo; }); } }); }
            }))),
        h('div', { className: 'ng-tredge', 'aria-hidden': 'true', style: { opacity: sc[0] ? 1 : 0 } }),
        h('span', { className: 'headline ng-trinl', 'aria-hidden': 'true', style: { opacity: sc[0] ? 1 : 0 } }, 'Training'),
        null),
      pages.map(renderPage),
      h(ZoomTransition, {
        open: !!zoomGoal, sourceRef: function () { return zoomSrc.current; }, behindRef: tabRef, label: zoomGoal ? zoomGoal.event : 'Ziel', title: zoomGoal ? zoomGoal.event : 'Ziel', scroll: true,
        onClose: function () { Z[1](null); }, onPhase: ZP[1]
        , className: 'ng-trzoom'
      }, goalForZoom ? h('div', { className: 'ng-page', 'data-zoom-scroll': '', ref: markZoomIn },
        h(GoalPlan, { bare: true, mode: 'detail', goal: goalForZoom, plan: plan, onInfo: function () { DLG[1]('info'); }, onRemove: function () { upd(function (n) { n.goals = n.goals.filter(function (g) { return g.key !== goalForZoom.key; }); }); Z[1](null); } })) : null),
      sess.current && minimized ? h('div', { className: 'ng-trlivebar', role: 'button', tabIndex: 0, 'aria-label': 'Training öffnen', onClick: function (e) { if (!e.target.closest('.ng-round')) M[1](false); } },
        h(N_LiveActivityProxy, { session: sess.current, kind: kind.current, onTogglePause: function () { if (kind.current === 'cardio') { sess.current.paused = !sess.current.paused; tk[1](function (x) { return x + 1; }); } } })) : null,
      win ? h('div', { ref: winRef, className: cx('ng-trwin', dark && 'is-dark', minimized && 'is-min', closing && 'is-closing', 'is-' + win.screen) },
        dark && win.screen !== 'countdown' ? h(Plasma, { color: '#e08a5a', speed: 1.6, intensity: 0.8, opacity: 0.42, pulse: true, interactive: false, quality: 0.45, className: 'ng-trwin-plasma' }) : null,
        h(WinStage, { k: win.screen + (win.type || ''), tr: win.tr, dark: dark }, content)) : null,
      h(ConfirmDialog, { open: !!dialog, single: true, title: dialog ? DIALOGS[dialog].title : '', text: dialog ? DIALOGS[dialog].text : '', confirmLabel: 'OK', onCancel: function () { DLG[1](null); }, onConfirm: function () { DLG[1](null); } }));
  }
  function N_LiveActivityProxy(p) {
    var S = p.session, cardio = p.kind === 'cardio';
    var title = S.title, sub;
    if (cardio) { var L = cardioSnapshot(S); sub = fmtSec(L.elapsed) + (L.distance > 0.05 ? ' · ' + formatNumber(L.distance, 2) + ' km' : '') + ' · ' + L.hr + ' bpm' + (S.paused ? ' · Pausiert' : ''); }
    else sub = fmtSec(S.elapsed) + (S.rest && S.rest.left > 0 ? ' · Pause ' + fmtSec(S.rest.left) : ' · ' + Math.round(S.hr) + ' bpm');
    var prog = cardio ? (S.goal.type === 'distance' ? S.distance / S.goal.value : (S.plan ? S.pi / (S.plan.length || 1) : 0)) : (function () { var t = 0, d = 0; S.exercises.forEach(function (e) { t += e.sets.length; d += setsDone(e); }); return t ? d / t : 0; })();
    var badge = cardio ? (S.unit && S.plan && S.plan[S.pi] && S.plan[S.pi].rep ? S.plan[S.pi].rep + '/' + S.unit.reps : (S.distance > 0.05 ? formatNumber(S.distance, 1) : '')) : '';
    return h(LiveActivity, { className: 'ng-trlive', title: title, subtitle: sub, progress: clamp01(prog), badge: badge, paused: cardio ? !!S.paused : false, onTogglePause: p.onTogglePause });
  }
  function workoutWithDetail(w, data) {
    var det = (data.workoutDetails || {})[w.id];
    if (det) return assign({}, w, { detail: det });
    var r = w.result;
    if (r) return assign({}, w, { detail: { time: r.start + '–' + r.end, hero: r.distance ? [formatNumber(r.distance, 2), 'km'] : (r.volume ? [formatNumber(r.volume), 'kg'] : null), kcal: Math.round(r.kcal || 0), hrAvg: r.hrAvg, hrMax: r.hrMax, hr: (r.splits && r.splits.length ? null : null), zonesSec: r.zonesSec, splits: r.splits && r.splits.length ? r.splits : null, route: r.route, text: r.rule, exercises: r.exercises ? r.exercises.filter(function (e) { return setsDone(e); }).map(function (e) { return { name: e.name, delta: '', e1rm: formatNumber(Math.round(Math.max.apply(null, e.sets.filter(function (s) { return s.done; }).map(function (s) { return s.kg * (1 + s.reps / 30); })) * 2) / 2, 1) + ' kg', sets: e.sets.filter(function (s) { return s.done; }).map(function (s) { return { text: formatNumber(s.kg, s.kg % 1 ? 1 : 0) + ' × ' + s.reps, est: s.est }; }), pr: e.sets.some(function (s) { return s.pr; }), est: e.sets.some(function (s) { return s.est; }) }; }) : null } });
    return assign({}, w, { detail: { time: w.when, kcal: '–' } });
  }

  /* ---------- RecoveryPage ---------- */
  function RecoveryPage(p) {
    var d = p.data || {};
    var zone = zoneOf(d.score || 0);
    var base = p.delay == null ? 700 : p.delay;
    return h('div', { className: cx('ng-page', p.className), style: p.style, 'data-zoom-scroll': '' },
      h('div', { className: 'ng-page-col' },
        h('div', { className: 'ng-page-first' },
          h('header', { className: 'ng-page-head' },
            d.kicker ? h('span', { className: 'meta ng-soft ng-zoom-in' }, d.kicker) : null,
            h('h1', { className: 'title-large ng-zoom-in' }, d.title || 'Erholung')),
          h('div', { className: 'ng-page-hero' },
            h(RecoveryDial, { zoom: 'dial', instant: true, value: d.score, label: zone.label, delta: d.delta, size: p.dialSize || 252 }),
            d.lead ? h('p', { className: 'ng-page-lead ng-zoom-in' }, d.lead) : null),
          h(ZoneScale, { className: 'ng-zoom-in ng-page-zones', value: d.score, normal: d.normal, delay: base })),
        h(ScoreBreakdown, {
          className: 'ng-zoom-in', title: 'Was den Wert ausmacht', summary: d.summary, parts: d.parts, deductions: d.deductions,
          checks: d.checks, total: d.score, normal: d.normal, delay: base + 150, totalLabel: d.title || 'Erholung'
        }),
        d.history ? h(ScoreHistory, { className: 'ng-zoom-in', quiet: true, values: d.history, labels: d.historyLabels, normal: d.normal, unitLabel: 'Tagen', delay: base + 300 }) : null,
        h(Disclosure, { className: 'ng-zoom-in', title: d.explainTitle || 'So wird der Erholungswert berechnet' },
          h('p', { className: 'ng-body ng-explain-lead' }, d.curveLead || 'Jeder Baustein wird mit deinen eigenen letzten 30 Tagen verglichen. Wie weit du heute davon abweichst, übersetzt diese Kurve in Punkte.'),
          h(ScoreCurve, { markers: d.curveMarkers, normal: d.normal, delay: 100 }),
          d.rules ? h('ul', { className: 'ng-explain-rules' }, d.rules.map(function (r, i) {
            return h('li', { key: i }, h('span', { className: 'ng-explain-bullet', 'aria-hidden': 'true' }), h('span', null, r));
          })) : null),
        d.foot ? h('p', { className: 'ng-page-foot meta ng-zoom-in' }, d.foot) : null));
  }

  /* ---------- SleepPage ---------- */
  function SleepPage(p) {
    var d = p.data || {};
    var zones = d.zones || SLEEP_ZONES, zone = zoneOf(d.score || 0, zones);
    var base = p.delay == null ? 700 : p.delay;
    var segs = d.segments || [];
    var total = nightTotal(segs);
    var asleep = total - segs.filter(function (s) { return s[0] === 'wach'; }).reduce(function (a, s) { return a + s[1]; }, 0);
    var stages = d.stages || [];
    var pageRef = useRef(null);
    var ph = useState(0);
    useLayoutEffect(function () {
      var el = pageRef.current;
      if (!el) return undefined;
      function measure() { if (el.clientHeight) ph[1](el.clientHeight); }
      measure();
      if (typeof ResizeObserver === 'undefined') return undefined;
      var ro = new ResizeObserver(measure);
      ro.observe(el);
      return function () { ro.disconnect(); };
    }, []);
    /* Die Nachtlinie füllt, was vom ersten Bildschirm übrig bleibt: 844 hoch → 300, 760 → 248, kleinste 180. */
    var curveH = p.curveHeight || (ph[0] ? Math.max(180, Math.min(300, ph[0] - 512)) : 290);
    return h('div', { ref: pageRef, className: cx('ng-page', p.className), style: p.style, 'data-zoom-scroll': '' },
      h('div', { className: 'ng-page-col' },
        h('div', { className: 'ng-page-first' },
          h('header', { className: 'ng-page-head' },
            d.kicker ? h('span', { className: 'meta ng-soft ng-zoom-in' }, d.kicker) : null,
            h('h1', { className: 'title-large ng-page-title', 'data-zoom': 'title', 'data-zoom-mode': 'text' }, d.title || 'Schlaf')),
          h('div', { className: 'ng-sleep-hero' },
            h('span', { className: 'numeral-xl ng-num ng-sleep-value', 'data-zoom': 'value', 'data-zoom-mode': 'text' },
              fmtDur(asleep), h('span', { className: 'ng-sleep-unit' }, ' h')),
            d.lead ? h('p', { className: 'ng-page-lead ng-zoom-in' }, d.lead) : null,
            h('span', { className: 'ng-score-pill callout ng-zoom-in' },
              h('span', { className: 'ng-dot', style: { background: ZONE_COLORS[zone.tone] } }),
              h('span', { 'data-zoom': 'caption', 'data-zoom-mode': 'text' }, 'Score ' + d.score),
              h('span', { className: 'ng-muted' }, ' · ' + zone.label.toLowerCase()))),
          h('div', { className: 'ng-sleep-night' },
            h(NightCurve, { className: 'ng-zoom-in', bed: d.bed, segments: segs, height: curveH, delay: base }),
            h(StageBar, { zoom: 'stages', stages: stages, instant: true }),
            h('div', { className: 'ng-stage-sum ng-zoom-in', role: 'list', 'aria-label': 'Schlafphasen' }, stages.map(function (s, i) {
              return h('div', { key: i, className: 'ng-stage-sum-item', role: 'listitem' },
                h('span', { className: 'meta ng-stage-sum-label' },
                  h('span', { className: 'ng-dot', style: { background: s.color || STAGE_COLORS[i % 4] } }), s.label),
                h('span', { className: 'headline ng-num' }, s.duration || fmtDur(s.value || 0), h('span', { className: 'meta ng-muted' }, ' h')));
            })))),
        h(ScoreBreakdown, {
          className: 'ng-zoom-in', title: 'Was den Wert ausmacht', summary: d.summary, parts: d.parts, deductions: d.deductions,
          checks: d.checks, total: d.score, normal: d.normal, normalLabel: 'Ø', tone: 'moon', delay: base + 300, totalLabel: d.title || 'Schlaf'
        }),
        d.windows ? h(SleepWindows, { className: 'ng-zoom-in', nights: d.windows, delay: base + 450 }) : null,
        d.history ? h(ScoreHistory, { className: 'ng-zoom-in', quiet: true, title: 'Letzte 30 Nächte', unitLabel: 'Nächten', values: d.history, labels: d.historyLabels, zones: zones, normal: d.normal, normalLabel: 'Ø', delay: base + 500 }) : null,
        d.rules ? h(Disclosure, { className: 'ng-zoom-in', title: d.explainTitle || 'So wird der Schlafscore berechnet' },
          d.explainLead ? h('p', { className: 'ng-body ng-explain-lead' }, d.explainLead) : null,
          h('ul', { className: 'ng-explain-rules ng-explain-rules-moon' }, d.rules.map(function (r, i) {
            return h('li', { key: i }, h('span', { className: 'ng-explain-bullet', 'aria-hidden': 'true' }), h('span', null, r));
          }))) : null,
        d.foot ? h('p', { className: 'ng-page-foot meta ng-zoom-in' }, d.foot) : null));
  }

  /* ---------- Plasma ---------- */
  var QUAD = '#version 300 es\nin vec2 aPosition;\nvoid main(){gl_Position=vec4(aPosition,0.0,1.0);}';
  var VOLUME = [
    '#version 300 es', 'precision highp float;',
    'uniform vec2 uView;uniform vec2 uScale;uniform float uZoom;uniform float uTime;uniform float uTwist;uniform float uWave;uniform float uSharpness;uniform vec2 uOrbit;uniform float uDither;',
    'out vec4 outColor;',
    'float hash(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}',
    'void main(){',
    '  vec2 c=(gl_FragCoord.xy*uScale-0.5*uView)/uZoom;',
    '  vec3 rd=normalize(vec3(c,uView.y));',
    '  vec3 ro=vec3(0.0,0.0,-4.0);',
    '  float cy=cos(uOrbit.x);float sy=sin(uOrbit.x);float cx=cos(uOrbit.y);float sx=sin(uOrbit.y);',
    '  mat3 orbit=mat3(cy,0.0,-sy,0.0,1.0,0.0,sy,0.0,cy)*mat3(1.0,0.0,0.0,0.0,cx,sx,0.0,-sx,cx);',
    '  ro=orbit*ro;rd=orbit*rd;',
    '  float z=0.0;float density=0.0;float band=0.0;',
    '  for(int i=0;i<60;i++){',
    '    vec3 p=ro+rd*z;vec3 s=p;',
    '    float d=p.y-uTime;',
    '    p.x+=uWave*(1.0+p.y)*sin(d+p.x*0.1)*cos(0.34*d+p.x*0.05);',
    '    vec2 q=p.xz*=mat2(cos(p.y*uTwist+vec4(0.0,11.0,33.0,0.0)-uTime));',
    '    float shell=abs(sqrt(length(q*q))-0.25*(5.0+s.y))/3.0;',
    '    float stepLength=shell+0.0008;',
    '    z+=stepLength;',
    '    float phase=s.y+p.z*0.5+s.z-length(s-p);',
    '    float weight=(1.0+sin(phase+8.0))*exp(-shell*uSharpness)*stepLength;',
    '    density+=weight;',
    '    band+=weight*(0.5+0.5*sin(phase*0.5+1.0));',
    '  }',
    '  vec2 encoded=sqrt(vec2(density,band)/(1.0+vec2(density,band)));',
    '  encoded+=(vec2(hash(gl_FragCoord.xy),hash(gl_FragCoord.yx+17.0))-0.5)*uDither;',
    '  outColor=vec4(encoded,0.0,1.0);',
    '}'
  ].join('\n');
  var COMPOSITE = [
    '#version 300 es', 'precision highp float;',
    'uniform sampler2D uVolume;uniform vec2 uResolution;uniform vec3 uColor;uniform vec3 uHighlight;uniform float uGain;uniform float uShine;uniform float uPresence;uniform float uGrain;uniform float uOpacity;uniform float uTime;uniform vec3 uHeat;',
    'out vec4 outColor;',
    'float hash(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}',
    'void main(){',
    '  vec2 uv=gl_FragCoord.xy/uResolution;',
    '  vec2 encoded=clamp(texture(uVolume,uv).rg,0.0,0.9995);',
    '  encoded*=encoded;',
    '  vec2 volume=encoded/(1.0-encoded);',
    '  vec2 offset=(gl_FragCoord.xy-uHeat.xy)/uResolution.y;',
    '  float heat=uHeat.z*exp(-dot(offset,offset)/0.05);',
    '  float density=volume.r*uGain*uPresence*(1.0+heat*0.35);',
    '  float band=clamp(volume.g/max(volume.r,0.00001),0.0,1.0);',
    '  vec3 tint=mix(uColor,uHighlight,band*0.35);',
    '  vec3 hdr=tint*density+uHighlight*density*density*uShine;',
    '  float peak=max(hdr.r,max(hdr.g,hdr.b));',
    '  float level=1.0-exp(-peak);',
    '  float hot=smoothstep(1.0,3.0,peak);',
    '  float grain=(hash(gl_FragCoord.xy+fract(uTime*7.31)*113.0)-0.5)*uGrain;',
    '  vec3 hue=hdr/max(peak,0.0001);',
    '  vec3 color=mix(hue*level,vec3(level),hot*0.6);',
    '  color=pow(color,vec3(1.0/2.2));',
    '  color=clamp(color+grain*level,0.0,1.0)*uOpacity;',
    '  outColor=vec4(color,max(color.r,max(color.g,color.b)));',
    '}'
  ].join('\n');
  function toLinear(hex) {
    var m = /^#?([0-9a-f]{6})$/i.exec(String(hex).trim());
    var v = m ? m[1] : 'c9a45a';
    return [0, 2, 4].map(function (i) { return Math.pow(parseInt(v.substr(i, 2), 16) / 255, 2.2); });
  }
  function Plasma(p) {
    var wrap = useRef(null), canvas = useRef(null);
    var settings = useRef(null);
    var c = p.color || (p.tone ? tone(p.tone).plasma : '#c9a45a');
    settings.current = {
      color: c,
      speed: p.speed == null ? 1 : p.speed,
      intensity: p.intensity == null ? 1 : p.intensity,
      opacity: p.opacity == null ? 1 : p.opacity,
      interactive: p.interactive !== false,
      pulse: !!p.pulse,
      tilt: p.tilt || 0,
      quality: Math.max(0.3, Math.min(1, p.quality || 0.62))
    };
    useEffect(function () {
      var el = wrap.current, cv = canvas.current;
      if (!el || !cv) return undefined;
      var gl = null;
      try { gl = cv.getContext('webgl2', { alpha: true, premultipliedAlpha: true, antialias: false, depth: false, stencil: false, powerPreference: 'high-performance' }); } catch (e) { gl = null; }
      if (!gl) { el.classList.add('ng-plasma-fallback'); return undefined; }
      function compile(type, src) {
        var s = gl.createShader(type); if (!s) return null;
        gl.shaderSource(s, src); gl.compileShader(s);
        if (gl.getShaderParameter(s, gl.COMPILE_STATUS)) return s;
        gl.deleteShader(s); return null;
      }
      function link(src) {
        var v = compile(gl.VERTEX_SHADER, QUAD), f = compile(gl.FRAGMENT_SHADER, src), pr = gl.createProgram();
        if (!v || !f || !pr) return null;
        gl.attachShader(pr, v); gl.attachShader(pr, f); gl.bindAttribLocation(pr, 0, 'aPosition'); gl.linkProgram(pr);
        gl.deleteShader(v); gl.deleteShader(f);
        if (!gl.getProgramParameter(pr, gl.LINK_STATUS)) { gl.deleteProgram(pr); return null; }
        var u = {}, n = gl.getProgramParameter(pr, gl.ACTIVE_UNIFORMS);
        for (var i = 0; i < n; i++) { var info = gl.getActiveUniform(pr, i); if (info) u[info.name] = gl.getUniformLocation(pr, info.name); }
        return { program: pr, u: u };
      }
      var floatTargets = !!gl.getExtension('EXT_color_buffer_float');
      var vol = link(VOLUME), comp = link(COMPOSITE);
      if (!vol || !comp) { el.classList.add('ng-plasma-fallback'); return undefined; }
      var buf = gl.createBuffer(), vao = gl.createVertexArray();
      gl.bindVertexArray(vao);
      gl.bindBuffer(gl.ARRAY_BUFFER, buf);
      gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
      gl.enableVertexAttribArray(0);
      gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
      var tex = gl.createTexture(), fbo = gl.createFramebuffer();
      var view = { w: 1, h: 1, tw: 0, th: 0 };
      function sizeTarget(w, hh) {
        if (view.tw === w && view.th === hh) return;
        view.tw = w; view.th = hh;
        gl.bindTexture(gl.TEXTURE_2D, tex);
        if (floatTargets) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, w, hh, 0, gl.RGBA, gl.HALF_FLOAT, null);
        else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, w, hh, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
        gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
        gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, tex, 0);
      }
      function resize() {
        var w = Math.max(1, el.clientWidth), hh = Math.max(1, el.clientHeight);
        var ratio = Math.min(window.devicePixelRatio || 1, 2);
        view.w = w; view.h = hh;
        cv.width = Math.round(w * ratio); cv.height = Math.round(hh * ratio);
        var q = settings.current.quality;
        if (w * hh * q * q > 1600000) q = Math.sqrt(1600000 / (w * hh));
        sizeTarget(Math.max(1, Math.round(w * q)), Math.max(1, Math.round(hh * q)));
      }
      var reduce = prefersReduced();
      var st = { clock: 0, intro: reduce ? 1 : 0, yaw: 0, pitch: 0, yv: 0, pv: 0, heat: 0, hx: 0, hy: 0, speed: 1, op: 1 };
      var base = toLinear(settings.current.color);
      var pointer = { x: 0, y: 0, inside: false };
      var visible = true, raf = 0, last = 0;
      function render(beat) {
        var s = settings.current;
        var presence = st.intro * st.intro * (3 - 2 * st.intro);
        gl.bindVertexArray(vao);
        gl.bindFramebuffer(gl.FRAMEBUFFER, fbo);
        gl.viewport(0, 0, view.tw, view.th);
        gl.useProgram(vol.program);
        var u = vol.u;
        gl.uniform2f(u.uView, view.w, view.h);
        gl.uniform2f(u.uScale, view.w / view.tw, view.h / view.th);
        gl.uniform1f(u.uZoom, 1);
        gl.uniform1f(u.uTime, st.clock * 0.4 + (1 - presence) * 1.4);
        gl.uniform1f(u.uTwist, 1);
        gl.uniform1f(u.uWave, 0.4);
        gl.uniform1f(u.uSharpness, 55);
        gl.uniform2f(u.uOrbit, st.yaw, st.pitch);
        gl.uniform1f(u.uDither, floatTargets ? 0 : 1 / 255);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
        var c2 = comp.u;
        gl.bindFramebuffer(gl.FRAMEBUFFER, null);
        gl.viewport(0, 0, cv.width, cv.height);
        gl.useProgram(comp.program);
        gl.uniform2f(c2.uResolution, cv.width, cv.height);
        gl.uniform3fv(c2.uColor, base);
        gl.uniform3fv(c2.uHighlight, base.map(function (v) { return v + (1 - v) * 0.85; }));
        gl.uniform1f(c2.uGain, 4.6 * s.intensity * (1 + beat * 0.28));
        gl.uniform1f(c2.uShine, 0.03);
        gl.uniform1f(c2.uPresence, presence);
        gl.uniform1f(c2.uGrain, 0.035);
        gl.uniform1f(c2.uOpacity, st.op);
        gl.uniform1f(c2.uTime, st.clock % 1000);
        gl.uniform3f(c2.uHeat, st.hx * cv.width / view.w, (view.h - st.hy) * cv.height / view.h, st.heat);
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D, tex);
        gl.uniform1i(c2.uVolume, 0);
        gl.drawArrays(gl.TRIANGLES, 0, 3);
      }
      function frame(now) {
        raf = requestAnimationFrame(frame);
        if (!visible || document.hidden) { last = 0; return; }
        var s = settings.current;
        var dt = last ? Math.min(0.05, (now - last) / 1000) : 1 / 60;
        last = now;
        var k = function (rate) { return 1 - Math.exp(-dt * rate); };
        st.speed += (s.speed - st.speed) * k(1.8);
        if (!reduce) st.clock += dt * st.speed;
        if (st.intro < 1) st.intro = Math.min(1, st.intro + dt / 1.8);
        var engaged = s.interactive && pointer.inside && !reduce;
        var gy = engaged ? (pointer.x / view.w - 0.5) * 0.9 : 0;
        var gp = (engaged ? (pointer.y / view.h - 0.5) * 0.18 : 0) + s.tilt;
        st.yv += (40 * (gy - st.yaw) - 11 * st.yv) * dt;
        st.pv += (40 * (gp - st.pitch) - 11 * st.pv) * dt;
        st.yaw += st.yv * dt; st.pitch += st.pv * dt;
        st.heat += ((engaged ? 1 : 0) - st.heat) * k(engaged ? 4 : 2);
        st.hx += (pointer.x - st.hx) * k(8);
        st.hy += (pointer.y - st.hy) * k(8);
        st.op += (s.opacity - st.op) * k(4);
        var target = toLinear(s.color);
        for (var i = 0; i < 3; i++) base[i] += (target[i] - base[i]) * k(2.6);
        var beat = s.pulse && !reduce ? Math.exp(-((now / 1000 * 1.3) % 1) * 5) : 0;
        render(beat);
      }
      function onMove(e) {
        var r = el.getBoundingClientRect();
        var sx = r.width / (el.clientWidth || r.width) || 1;
        pointer.x = (e.clientX - r.left) / sx; pointer.y = (e.clientY - r.top) / sx;
        pointer.inside = pointer.x >= 0 && pointer.y >= 0 && pointer.x <= el.clientWidth && pointer.y <= el.clientHeight;
      }
      function onLeave() { pointer.inside = false; }
      var ro = typeof ResizeObserver !== 'undefined' ? new ResizeObserver(resize) : null;
      if (ro) ro.observe(el);
      var io = typeof IntersectionObserver !== 'undefined' ? new IntersectionObserver(function (es) { visible = es.some(function (x) { return x.isIntersecting; }); }) : null;
      if (io) io.observe(el);
      window.addEventListener('pointermove', onMove, { passive: true });
      window.addEventListener('pointerdown', onMove, { passive: true });
      document.documentElement.addEventListener('pointerleave', onLeave);
      resize();
      raf = requestAnimationFrame(frame);
      return function () {
        cancelAnimationFrame(raf);
        if (ro) ro.disconnect();
        if (io) io.disconnect();
        window.removeEventListener('pointermove', onMove);
        window.removeEventListener('pointerdown', onMove);
        document.documentElement.removeEventListener('pointerleave', onLeave);
        gl.deleteTexture(tex); gl.deleteFramebuffer(fbo);
        gl.deleteProgram(vol.program); gl.deleteProgram(comp.program);
        gl.deleteBuffer(buf); gl.deleteVertexArray(vao);
        var ext = gl.getExtension('WEBGL_lose_context'); if (ext) ext.loseContext();
      };
    }, []);
    return h('div', { ref: wrap, className: cx('ng-plasma', p.className), style: p.style, 'aria-hidden': 'true' },
      h('canvas', { ref: canvas, className: 'ng-plasma-canvas' }));
  }


































  /* ========== Ernährung ========== */
  /* ========== Ernährung: Rechnen ========== */
  var NU_MACROS = [
    { key: 'p', label: 'Eiweiß', color: 'var(--macro-protein)', k: 4 },
    { key: 'c', label: 'Kohlenhydrate', color: 'var(--macro-carbs)', k: 4 },
    { key: 'f', label: 'Fett', color: 'var(--macro-fat)', k: 9 }
  ];
  var NU_KEYS = ['kcal', 'p', 'c', 'f', 'fib', 'sug', 'sat', 'salt'];
  function nuZero() { var o = {}; NU_KEYS.forEach(function (k) { o[k] = 0; }); return o; }
  function nuAdd(a, b, k) { NU_KEYS.forEach(function (x) { a[x] += (b[x] || 0) * (k == null ? 1 : k); }); return a; }
  function nuDb(data) {
    var f = {}, r = {};
    (data.foods || []).forEach(function (x) { f[x.id] = x; });
    (data.recipes || []).forEach(function (x) { r[x.id] = x; });
    return { foods: f, recipes: r, data: data };
  }
  function nuGrams(food, n, u) { var unit = food.units[u || 0] || food.units[0]; return n * unit.g; }
  function nuOfFood(food, grams) { var o = nuZero(); NU_KEYS.forEach(function (k) { o[k] = (food[k] || 0) * grams / 100; }); return o; }
  function nuOfRecipe(db, rec) {
    var o = nuZero(), g = 0;
    (rec.parts || []).forEach(function (pt) { var fd = db.foods[pt[0]]; if (fd) { nuAdd(o, nuOfFood(fd, pt[1])); g += pt[1]; } });
    var s = rec.servings || 1; NU_KEYS.forEach(function (k) { o[k] /= s; });
    o.grams = g / s; return o;
  }
  function nuIsRecipe(item) { return typeof item.food === 'string' && item.food.indexOf('r:') === 0; }
  function nuOfItem(db, item) {
    if (item.quick) { var q = nuZero(); q.kcal = item.kcal || 0; q.p = item.p || 0; q.c = item.c || 0; q.f = item.f || 0; return q; }
    if (nuIsRecipe(item)) { var rec = db.recipes[item.food.slice(2)]; if (!rec) return nuZero(); var per = nuOfRecipe(db, rec); return nuAdd(nuZero(), per, item.n); }
    var fd = db.foods[item.food]; if (!fd) return nuZero();
    return nuOfFood(fd, nuGrams(fd, item.n, item.u));
  }
  function nuSum(db, items) { var o = nuZero(); (items || []).forEach(function (x) { nuAdd(o, nuOfItem(db, x)); }); return o; }
  function nuName(db, item) {
    if (item.quick) return item.name || 'Schnell erfasst';
    if (nuIsRecipe(item)) { var r = db.recipes[item.food.slice(2)]; return r ? r.name : 'Gericht'; }
    var f = db.foods[item.food]; return f ? f.name : '?';
  }
  function nuAmount(n) { return n === 0.5 ? '½' : formatNumber(n, n % 1 ? 1 : 0); }
  function nuPortion(db, item) {
    if (item.quick) return 'Schnell erfasst';
    if (nuIsRecipe(item)) return nuAmount(item.n) + ' ' + (item.n === 1 ? 'Portion' : 'Portionen');
    var f = db.foods[item.food]; if (!f) return '';
    var u = f.units[item.u || 0];
    return u.l === 'g' ? formatNumber(item.n) + ' g' : nuAmount(item.n) + ' ' + u.l + ' · ' + formatNumber(Math.round(item.n * u.g)) + ' g';
  }
  function nuKcal(x) { return formatNumber(Math.round(x)); }
  /* Ziel des Tages: Grundumsatz + Alltag, je nach Ziel ± Tempo, Training zur Hälfte */
  function nuBase(G) { var b = (G.bmr || 2040) + (G.daily || 210); if (G.mode === 'abnehmen') b -= Math.round((G.pace || 0.5) * 1000); if (G.mode === 'aufbauen') b += Math.round((G.pace || 0.25) * 1000); return b; }
  function nuDayGoal(G, day) { var extra = (day.goal || 2250) - 2250; return nuBase(G) + (G.training ? extra : 0); }
  function round5(x) { return Math.round(x / 5) * 5; }
  var NU_PRESETS = [
    { key: 'ausgewogen', label: 'Ausgewogen', sub: '20 % Eiweiß · 50 % Kohlenhydrate · 30 % Fett' },
    { key: 'sportlich', label: 'Sportlich', sub: '2 g Eiweiß je kg, 30 % Fett, der Rest Kohlenhydrate' },
    { key: 'eiweiss', label: 'Eiweißreich', sub: '2,4 g Eiweiß je kg, 30 % Fett' },
    { key: 'lowcarb', label: 'Low Carb', sub: '100 g Kohlenhydrate, 2 g Eiweiß je kg, der Rest Fett' },
    { key: 'eigene', label: 'Eigene', sub: 'Gramm selbst festlegen' }
  ];
  function nuTargets(G, kcal) {
    var w = G.weight || 78, p, c, f;
    if (G.preset === 'eigene') return { p: G.custom.p, c: G.custom.c, f: G.custom.f };
    if (G.preset === 'ausgewogen') { p = kcal * 0.2 / 4; f = kcal * 0.3 / 9; c = kcal * 0.5 / 4; }
    else if (G.preset === 'eiweiss') { p = 2.4 * w; f = kcal * 0.3 / 9; c = (kcal - p * 4 - f * 9) / 4; }
    else if (G.preset === 'lowcarb') { c = 100; p = 2 * w; f = (kcal - c * 4 - p * 4) / 9; }
    else { p = 2 * w; f = kcal * 0.3 / 9; c = (kcal - p * 4 - f * 9) / 4; }
    return { p: round5(p), c: round5(c), f: round5(f) };
  }
  function nuDayState(eaten, goal, idx, today) {
    if (idx > today) return 'later';
    if (idx === today) return 'today';
    if (!eaten) return 'empty';
    var r = eaten / goal; return r > 1.1 ? 'over' : (r < 0.9 ? 'under' : 'ok');
  }
  function nuMealFor(meals, hour) { for (var i = 0; i < meals.length; i++) if (hour < meals[i].until) return meals[i].key; return meals[meals.length - 1].key; }
  function nuLiters(glasses, ml) { return formatNumber(glasses * (ml || 250) / 1000, (glasses * (ml || 250)) % 1000 ? 1 : 0); }

  /* ========== Ernährung: Bausteine ========== */
  /* Tagesbalken: gegessen nach Makros gestapelt, Ende = Ziel; was darüber liegt, wird kupfern */
  function EnergyBar(p) {
    var t = p.totals || nuZero(), goal = p.goal || 1;
    var full = Math.max(goal, t.kcal) || 1, ready = useReady(p.delay == null ? 200 : p.delay);
    var parts = NU_MACROS.map(function (m) { return { m: m, kcal: (t[m.key] || 0) * m.k }; });
    var mk = parts.reduce(function (a, x) { return a + x.kcal; }, 0) || 1;
    var eatenW = Math.min(t.kcal, goal) / full, overW = Math.max(0, t.kcal - goal) / full;
    return h('div', { className: cx('ng-ebar', p.className), role: 'img', 'aria-label': nuKcal(t.kcal) + ' von ' + nuKcal(goal) + ' kcal gegessen' },
      h('div', { className: 'ng-ebar-track' },
        h('div', { className: 'ng-ebar-fill', style: { width: (eatenW * 100) + '%', transform: 'scaleX(' + (ready ? 1 : 0) + ')' } },
          parts.map(function (x, i) { return h('span', { key: i, style: { flex: x.kcal / mk, background: x.m.color } }); })),
        overW > 0 ? h('div', { className: 'ng-ebar-over', style: { left: (goal / full * 100) + '%', width: (overW * 100) + '%', transform: 'scaleX(' + (ready ? 1 : 0) + ')' } }) : null,
        t.kcal > goal ? h('span', { className: 'ng-ebar-goal', style: { left: (goal / full * 100) + '%' } }) : null));
  }
  /* Drei Makros nebeneinander: Name, gegessen / Ziel, dünne Leiste */
  function MacroTrio(p) {
    var t = p.totals || nuZero(), g = p.targets || { p: 1, c: 1, f: 1 }, ready = useReady(p.delay == null ? 300 : p.delay);
    var Tag = p.onPress ? 'button' : 'div';
    return h(Tag, { type: p.onPress ? 'button' : undefined, className: cx('ng-mtrio', p.onPress && 'ng-press', p.className), onClick: p.onPress ? function (e) { p.onPress(e.currentTarget); } : undefined, 'aria-label': p.onPress ? 'Nährwerte öffnen' : undefined },
      NU_MACROS.map(function (m) {
        var v = t[m.key] || 0, goal = g[m.key] || 1;
        return h('span', { key: m.key, className: 'ng-mtrio-col' },
          h('span', { className: 'meta ng-muted', 'data-zoom': p.zoom ? p.zoom + '-' + m.key : undefined, 'data-zoom-mode': p.zoom ? 'text' : undefined }, m.label),
          h('span', { className: 'ng-mtrio-val ng-num' }, Math.round(v), h('span', { className: 'ng-mtrio-goal' }, nb(' / ' + goal + ' g'))),
          h('span', { className: cx('ng-mtrio-bar', v > goal * 1.1 && 'is-over') }, h('span', { style: { background: v > goal * 1.1 ? 'var(--copper)' : m.color, transform: 'scaleX(' + (ready ? Math.min(1, v / goal) : 0) + ')' } })));
      }));
  }
  /* Makro-Anteil einer Mahlzeit: gestapelte Leiste nach Kalorien, darunter Gramm */
  function MacroSplit(p) {
    var t = p.totals || nuZero(), ready = useReady(p.delay == null ? 300 : p.delay);
    var parts = NU_MACROS.map(function (m) { return { m: m, g: t[m.key] || 0, kcal: (t[m.key] || 0) * m.k }; });
    var sum = parts.reduce(function (a, x) { return a + x.kcal; }, 0) || 1;
    return h('div', { className: 'ng-msplit' },
      h('div', { className: 'ng-msplit-bar', style: { transform: 'scaleX(' + (ready ? 1 : 0) + ')' } }, parts.map(function (x) { return h('span', { key: x.m.key, style: { flex: x.kcal / sum, background: x.m.color } }); })),
      h('div', { className: 'ng-msplit-legend' }, parts.map(function (x) {
        return h('span', { key: x.m.key, className: 'ng-msplit-key' },
          h('span', { className: 'meta ng-muted' }, h('span', { className: 'ng-dot', style: { background: x.m.color } }), x.m.label),
          h('span', { className: 'ng-num ng-msplit-val' }, nb(Math.round(x.g) + ' g'), h('span', { className: 'ng-mtrio-goal' }, ' · ' + Math.round(x.kcal / sum * 100) + ' %')));
      })));
  }
  /* Wasser: ein Glas je 250 ml, Tippen füllt das nächste, das letzte volle leert sich wieder */
  function WaterGlasses(p) {
    var v = p.value || 0, goal = p.goal || 10, n = Math.max(goal, v + 1);
    return h('div', { className: 'ng-water', role: 'group', 'aria-label': 'Wasser' },
      Array.apply(null, Array(n)).map(function (_, i) {
        var full = i < v, next = i === v;
        return h('button', {
          key: i, type: 'button', className: cx('ng-glass-cup', full && 'is-full', next && 'is-next'), 'aria-label': full ? (i === v - 1 ? 'Ein Glas zurücknehmen' : nuLiters(i + 1, p.ml) + ' l') : 'Ein Glas trinken',
          onClick: function () { if (!p.onChange) return; if (i === v - 1) p.onChange(v - 1); else if (i >= v) p.onChange(v + 1); }
        }, h('svg', { viewBox: '0 0 24 30', width: 22, height: 28, 'aria-hidden': 'true' },
          h('path', { className: 'ng-cup-fill', d: 'M5.4 11h13.2l-1.3 14.2a2 2 0 0 1-2 1.8H8.7a2 2 0 0 1-2-1.8z' }),
          h('path', { className: 'ng-cup-line', d: 'M4 4h16l-1.9 21.3a2 2 0 0 1-2 1.7H7.9a2 2 0 0 1-2-1.7z', fill: 'none', strokeWidth: 1.6, strokeLinejoin: 'round' })));
      }));
  }
  /* Mahlzeit als Zeile: Symbol, Name, Uhrzeit, was drin ist, Kalorien, Plus */
  function MealRow(p) {
    var m = p.meal, items = p.items || [], db = p.db, has = items.length > 0;
    var names = items.map(function (x) { return nuName(db, x); });
    var preview = names.length > 2 ? names.slice(0, 2).join(', ') + ' und ' + (names.length - 2) + ' weitere' : names.join(' und ');
    return h('div', { className: cx('ng-mealrow', !has && 'is-empty') },
      h('button', { type: 'button', className: 'ng-mealrow-main', disabled: !has, onClick: has && p.onOpen ? function (e) { p.onOpen(e.currentTarget); } : undefined, 'aria-label': has ? m.label + ' öffnen' : undefined },
        h('span', { className: 'ng-meal-icon' }, h(Icon, { name: m.icon, size: 18 })),
        h('span', { className: 'ng-wrow-text' },
          h('span', { className: 'ng-wrow-title' }, h('span', { 'data-zoom': 'meal-' + m.key, 'data-zoom-mode': 'text' }, m.label), p.time && has ? h('span', { className: 'meta ng-muted ng-num' }, p.time) : null),
          h('span', { className: 'meta ng-muted ng-mealrow-sub' }, has ? preview : 'Noch nichts erfasst')),
        has ? h('span', { className: 'ng-mealrow-kcal ng-num', 'data-zoom': 'meal-kcal-' + m.key, 'data-zoom-mode': 'text' }, nuKcal(p.total.kcal), h('span', { className: 'ng-unit' }, ' kcal')) : null),
      h('button', { type: 'button', className: 'ng-round ng-glass ng-mealrow-add', 'aria-label': m.label + ': Essen erfassen', onClick: function (e) { if (p.onAdd) p.onAdd(e.currentTarget); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.2 })));
  }
  /* Woche oben im Tab: Tag antippen zeigt sein Protokoll */
  function DayStrip(p) {
    var ref = useRef(null);
    /* kompakt (neben dem Titel): so viele Tage, wie Platz haben, seitlich scrollbar; der gewählte Tag rückt in die Mitte */
    useEffect(function () {
      var el = ref.current; if (!el || !p.compact) return undefined;
      function center(smooth) {
        var b = el.querySelector('.is-sel'); if (!b || !el.clientWidth) return false;
        var x = Math.max(0, b.offsetLeft - (el.clientWidth - b.offsetWidth) / 2);
        if (el.scrollTo) el.scrollTo({ left: x, behavior: smooth && !prefersReduced() ? 'smooth' : 'auto' }); else el.scrollLeft = x;
        return true;
      }
      if (center(!!el.dataset.ready)) { el.dataset.ready = '1'; return undefined; }
      /* noch unsichtbar (Tab im Hintergrund): mittig setzen, sobald der Streifen Breite hat */
      if (typeof ResizeObserver === 'undefined') return undefined;
      var ro = new ResizeObserver(function () { if (center(false)) { el.dataset.ready = '1'; ro.disconnect(); } });
      ro.observe(el);
      return function () { ro.disconnect(); };
    }, [p.value, p.compact]);
    return h('div', { ref: ref, className: cx('ng-daystrip', p.compact && 'is-compact'), role: 'tablist', 'aria-label': 'Tag wählen' },
      (p.days || []).map(function (d, i) {
        var sel = i === p.value;
        return h('button', { key: i, type: 'button', role: 'tab', 'aria-selected': sel ? 'true' : 'false', disabled: d.state === 'later', className: cx('ng-nuday', sel && 'is-sel', 'is-' + d.state), onClick: function () { if (p.onPick) p.onPick(i); }, 'aria-label': d.label + (d.state === 'ok' ? ', im Ziel' : d.state === 'over' ? ', über dem Ziel' : d.state === 'under' ? ', unter dem Ziel' : '') },
          h('span', { className: 'meta' }, d.d), h('span', { className: 'ng-nuday-num ng-num' }, d.date), h('span', { className: 'ng-nuday-dot', 'aria-hidden': 'true' }));
      }));
  }
  /* Woche als Balken je Tag, gemessen am Ziel des Tages (gestrichelt = 100 %) */
  function WeekBars(p) {
    var ready = useReady(p.delay == null ? 300 : p.delay), H = p.height || 64;
    return h('div', { className: 'ng-wbars', style: { height: H }, role: 'img', 'aria-label': p.label || 'Kalorien der Woche' },
      h('span', { className: 'ng-wbars-goal', style: { bottom: (H * 0.77) + 'px' } }),
      (p.days || []).map(function (d, i) {
        var r = d.goal ? d.eaten / d.goal : 0;
        return h('span', { key: i, className: cx('ng-wbar', 'is-' + d.state) },
          d.state === 'later' ? h('span', { className: 'ng-wbar-later' }) : h('span', { className: 'ng-wbar-fill', style: { height: Math.max(3, Math.min(1.3, r) * H * 0.77) + 'px', transform: 'scaleY(' + (ready ? 1 : 0) + ')', transitionDelay: (i * 50) + 'ms' } }),
          h('span', { className: 'meta ng-wbar-d' }, d.d));
      }));
  }
  /* Lebensmittel als Zeile: Tippen öffnet die Portion, Plus nimmt die übliche Portion */
  function FoodRow(p) {
    return h('div', { className: 'ng-foodrow' },
      h('button', { type: 'button', className: 'ng-foodrow-main', onClick: function (e) { if (p.onOpen) p.onOpen(e.currentTarget); } },
        h('span', { className: 'ng-wrow-text' },
          h('span', { className: 'ng-wrow-title' }, h('span', { 'data-wz': 'title' }, p.name), p.recipe ? h('span', { className: 'ng-badge' }, 'Gericht') : null, p.verified === false ? h('span', { className: 'ng-badge' }, 'Ungeprüft') : null),
          h('span', { className: 'meta ng-muted ng-num' }, nb(p.sub))),
        h('span', { className: 'ng-foodrow-kcal ng-num' }, nuKcal(p.kcal), h('span', { className: 'ng-unit' }, ' kcal'))),
      p.onAdd ? h('button', { type: 'button', className: cx('ng-round ng-foodrow-add', p.added && 'is-added'), 'aria-label': p.added ? p.name + ' hinzugefügt' : p.name + ' hinzufügen', onClick: function (e) { p.onAdd(e.currentTarget); } }, h(Icon, { name: p.added ? 'check' : 'plus', size: 18, strokeWidth: 2.2 })) : null);
  }
  /* Zahl gleitet vom alten zum neuen Wert (nach dem Erfassen), beim ersten Mal von null */
  function useTween(target, ms) {
    var st = useState(prefersReduced() ? target : 0), cur = useRef(prefersReduced() ? target : 0);
    useEffect(function () {
      if (prefersReduced()) { cur.current = target; st[1](target); return undefined; }
      var from = cur.current, raf = 0, t0 = 0, dur = ms || 900;
      function fr(now) { if (!t0) t0 = now; var q = Math.min(1, (now - t0) / dur); var v = from + (target - from) * easeOut3(q); cur.current = v; st[1](v); if (q < 1) raf = requestAnimationFrame(fr); }
      raf = requestAnimationFrame(fr);
      return function () { cancelAnimationFrame(raf); };
    }, [target]);
    return st[0];
  }

  /* ========== Ernährung: Tab ========== */
  function NutritionTab(p) {
    var d = p.data, db = p.db, day = p.day, today = day.isToday, past = day.isPast;
    var t = day.totals, goal = day.goal, rest = goal - t.kcal, over = rest < 0;
    var shown = useTween(today ? Math.abs(rest) : t.kcal, 900);
    var lead, value, label;
    if (today) {
      value = nuKcal(shown); label = over ? 'über dem Ziel' : 'noch frei';
      lead = over ? 'Mehr als geplant. Ein Tag darüber gleicht sich meist von selbst aus.' : 'Bis zum Ziel von ' + nuKcal(goal) + (day.meta.tlead ? ' – ' + day.meta.tlead + '.' : '.');
    } else {
      value = nuKcal(shown); label = 'gegessen';
      lead = !t.kcal ? 'Für diesen Tag ist nichts erfasst.' : day.state === 'ok' ? 'Im Ziel von ' + nuKcal(goal) + '.' : day.state === 'over' ? nuKcal(t.kcal - goal) + ' über dem Ziel von ' + nuKcal(goal) + '.' : nuKcal(goal - t.kcal) + ' unter dem Ziel von ' + nuKcal(goal) + '.';
    }
    var pLeft = Math.max(0, Math.round(day.targets.p - t.p)), cum = 0;
    var mealPts = day.meals.filter(function (m) { return m.total && m.total.kcal > 0; }).map(function (m) { cum += m.total.kcal; return { at: goal ? Math.min(1, cum / goal) : 0, state: 'meal', tone: 'leaf', title: m.meal.label + ' ' + nuKcal(m.total.kcal) + ' kcal' }; });
    var wk = p.week || [], inGoal = wk.filter(function (x) { return x.state === 'ok'; }).length, done = wk.filter(function (x) { return x.state === 'ok' || x.state === 'over' || x.state === 'under'; });
    var avg = done.length ? Math.round(done.reduce(function (a, x) { return a + x.eaten; }, 0) / done.length) : 0;
    var hist = d.history || {}, wNow = hist.weight ? hist.weight[hist.weight.length - 1] : null, w30 = hist.weight ? hist.weight[hist.weight.length - 31] : null;
    return h('div', { className: 'ng-trtab ng-nutab' },
      h('header', { className: 'ng-trtab-head' },
        h('span', { className: 'meta ng-soft ng-num' }, day.meta.label),
        h('h1', { className: 'title-large' }, 'Ernährung'),
        h('div', { className: 'ng-trhead-aside is-fill' }, h(DayStrip, { days: wk, value: day.idx, onPick: p.onPickDay, compact: true }))),
      h('section', { key: 'r' + (p.enter || 0), className: 'ng-nuring', 'aria-label': 'Kalorien' },
        h(TabDial, { tone: 'leaf', fill: goal ? Math.min(1, t.kcal / goal) : 0, tickTone: today && over ? function () { return 'copper'; } : null, markTone: today && over ? 'copper' : 'leaf',
          points: mealPts, label: 'Kalorien', labelTone: 'leaf', value: value, numSize: String(value).length >= 5 ? 72 : 92,
          sub: nb('kcal ' + label), subTone: today && over ? 'copper' : (today ? 'leaf' : null),
          ariaLabel: 'Kalorien: ' + nuKcal(t.kcal) + ' von ' + nuKcal(goal) + ' gegessen, ' + (over ? nuKcal(-rest) + ' über dem Ziel' : nuKcal(rest) + ' frei') }),
        h('div', { className: 'ng-nuring-row' },
          h('button', { type: 'button', className: 'ng-dialpill is-btn callout ng-num', onClick: function (e) { if (p.onGoals) p.onGoals(e.currentTarget); } }, h(Icon, { name: 'sliders', size: 15, strokeWidth: 2.1 }), nb('Ziel ' + nuKcal(goal))),
          today ? h('span', { className: 'ng-dialpill callout ng-num' }, nb(nuKcal(t.kcal) + ' gegessen')) : null)),
      h('section', { className: 'ng-material ng-nuhero', 'aria-label': 'Makros' },
        h('p', { className: 'ng-body ng-soft ng-num ng-nuhero-lead' }, nb(lead)),
        h(MacroTrio, { totals: t, targets: day.targets, zoom: 'nutrients', onPress: p.onNutrients }),
        h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function (e) { if (p.onLog) p.onLog(null, e.currentTarget); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.4 }), past ? 'Essen nachtragen' : 'Essen erfassen')),
      h('section', { className: 'ng-material ng-meals', 'aria-label': 'Mahlzeiten' },
        h(SectionHead, { title: 'Mahlzeiten' }),
        day.meals.map(function (m) {
          return h(MealRow, { key: m.meal.key, meal: m.meal, items: m.items, total: m.total, time: m.time, db: db, onOpen: function (el) { if (p.onMeal) p.onMeal(m.meal.key, el); }, onAdd: function (el) { if (p.onLog) p.onLog(m.meal.key, el); } });
        })),
      h('section', { className: 'ng-material ng-watercard', 'aria-label': 'Wasser' },
        h('div', { className: 'ng-trsec-head' }, h('h2', { className: 'section-title' }, 'Wasser'), h('span', { className: 'meta ng-soft ng-num' }, nb(nuLiters(day.water, d.glassMl) + ' von ' + nuLiters(d.waterGoalGlasses || d.waterGoal, d.glassMl) + ' l'))),
        h(WaterGlasses, { value: day.water, goal: d.waterGoalGlasses || d.waterGoal, ml: d.glassMl, onChange: p.onWater })),
      h('section', { className: 'ng-material ng-nuweek', 'aria-label': 'Diese Woche' },
        h(SectionHead, { title: 'Diese Woche', zoom: 'nuhist', action: 'Verlauf', onAction: function (e) { if (p.onHistory) p.onHistory(e.currentTarget.closest('section')); } }),
        h(WeekBars, { days: wk, label: 'Kalorien je Tag, gemessen am Ziel' }),
        h('p', { className: 'meta ng-soft ng-num' }, done.length ? nb('Im Ziel an ' + inGoal + ' von ' + done.length + ' Tagen · Ø ' + nuKcal(avg) + ' kcal') : 'Noch kein ganzer Tag erfasst')),
      wNow != null ? h('div', { className: 'ng-material ng-weightrow' },
        h('button', { type: 'button', className: 'ng-weightrow-main', onClick: function (e) { if (p.onHistory) p.onHistory(e.currentTarget.closest('.ng-weightrow')); } },
          h('span', { className: 'ng-meal-icon' }, h(Icon, { name: 'scale', size: 18 })),
          h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, 'Gewicht'), h('span', { className: 'meta ng-muted ng-num' }, w30 != null ? nb((wNow - w30 <= 0 ? '−' : '+') + formatNumber(Math.abs(wNow - w30), 1) + ' kg in 30 Tagen') : '')),
          h('span', { className: 'ng-mealrow-kcal ng-num' }, formatNumber(wNow, 1), h('span', { className: 'ng-unit' }, ' kg'))),
        h('button', { type: 'button', className: 'ng-round ng-glass ng-mealrow-add', 'aria-label': 'Gewicht eintragen', onClick: function (e) { if (p.onWeight) p.onWeight(e.currentTarget); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.2 }))) : null,
      h('p', { className: 'meta ng-muted ng-page-foot' }, 'Nährwerte aus der Lebensmitteldatenbank, je 100 g geprüft · Verbrauch aus Apple Health'));
  }
  /* ========== Ernährung: Erfassen ========== */
  var NU_METHODS = [
    { key: 'photo', label: 'Foto', icon: 'camera', sub: 'AyriAI erkennt den Teller' },
    { key: 'barcode', label: 'Barcode', icon: 'barcode', sub: 'Verpackung scannen' },
    { key: 'text', label: 'Sprechen', icon: 'mic', sub: 'Sagen, was es gab' },
    { key: 'quick', label: 'Schnell', icon: 'bolt', sub: 'Nur Kalorien' }
  ];
  function nuEntrySub(db, entry) {
    if (entry.recipe) { var per = nuOfRecipe(db, entry.recipe); return '1 Portion · ' + formatNumber(Math.round(per.grams)) + ' g'; }
    var f = entry.food, u = f.units[f.def.u] || f.units[0];
    return u.l === 'g' ? formatNumber(f.def.n) + ' g' : nuAmount(f.def.n) + ' ' + u.l + ' · ' + formatNumber(Math.round(f.def.n * u.g)) + ' g';
  }
  function nuEntryKcal(db, entry) {
    if (entry.recipe) return nuOfRecipe(db, entry.recipe).kcal;
    var f = entry.food; return nuOfFood(f, nuGrams(f, f.def.n, f.def.u)).kcal;
  }
  function nuEntry(db, id) { if (id.indexOf('r:') === 0) { var r = db.recipes[id.slice(2)]; return r ? { id: id, recipe: r, name: r.name } : null; } var f = db.foods[id]; return f ? { id: id, food: f, name: f.name } : null; }

  function LogWindow(p) {
    var db = p.db, d = db.data, q = useState(''), query = q[0].trim().toLowerCase();
    var mealOpts = d.meals.map(function (m) { return { value: m.key, label: m.label.replace('essen', '') }; });
    var mealLabel = (d.meals.filter(function (m) { return m.key === p.meal; })[0] || {}).label || '';
    var added = p.added || [];
    function row(entry, i) {
      if (!entry) return null;
      var was = added.some(function (a) { return a.id === entry.id; });
      return h(FoodRow, { key: entry.id + i, name: entry.name, recipe: !!entry.recipe, verified: entry.food ? entry.food.verified : true, sub: nuEntrySub(db, entry), kcal: nuEntryKcal(db, entry), added: was,
        onOpen: function (el) { if (p.onOpen) p.onOpen(entry, el); }, onAdd: function (el) { if (p.onQuickAdd) p.onQuickAdd(entry, el); } });
    }
    var results = null;
    if (query) {
      var all = Object.keys(db.recipes).map(function (k) { return 'r:' + k; }).concat(Object.keys(db.foods));
      results = all.map(function (id) { return nuEntry(db, id); }).filter(function (e) { return e && e.name.toLowerCase().indexOf(query) >= 0; })
        .sort(function (a, b) { return (b.food ? (b.food.verified ? 1 : 0) : 2) - (a.food ? (a.food.verified ? 1 : 0) : 2) || a.name.localeCompare(b.name); });
    }
    var addedKcal = added.reduce(function (a, x) { return a + x.kcal; }, 0);
    return h('div', { className: cx('ng-win-col', added.length && 'has-dock') },
      h(WinHead, { title: 'Essen erfassen', kicker: p.dayLabel, onClose: p.onClose }),
      h(Segmented, { label: 'Mahlzeit', value: p.meal, options: mealOpts, onChange: p.onMeal }),
      h('label', { className: 'ng-search ng-nusearch' }, h(Icon, { name: 'search', size: 18 }),
        h('input', { className: 'ng-input is-bare', placeholder: 'Lebensmittel oder Gericht suchen', value: q[0], onChange: function (e) { q[1](e.target.value); }, 'aria-label': 'Suchen' }),
        q[0] ? h('button', { type: 'button', className: 'ng-textbtn callout', onClick: function () { q[1](''); } }, 'Leeren') : null),
      results ? h('section', { className: 'ng-material ng-foodlist', 'aria-label': 'Treffer' },
        results.length ? results.map(row) : h(EmptyState, { icon: 'search', title: 'Nichts gefunden', text: 'Barcode scannen oder ein eigenes Gericht anlegen.', action: 'Gericht anlegen', onAction: function (e) { if (p.onNewRecipe) p.onNewRecipe(e.currentTarget); } })) : [
        h('div', { key: 'm', className: 'ng-nutiles' }, NU_METHODS.map(function (m) {
          return h('button', { key: m.key, type: 'button', className: 'ng-material ng-nutile ng-press', onClick: function (e) { if (p.onMethod) p.onMethod(m.key, e.currentTarget); } },
            h('span', { className: 'ng-nutile-icon' }, h(Icon, { name: m.icon, size: 20 })), h('span', { className: 'ng-tile-name', 'data-wz': 'title' }, m.label));
        })),
        h('section', { key: 'r', className: 'ng-material ng-foodlist', 'aria-label': 'Zuletzt' }, h(SectionHead, { title: 'Zuletzt' }), (p.recent || d.recent || []).map(function (id, i) { return row(nuEntry(db, id), i); })),
        h('section', { key: 'f', className: 'ng-material ng-foodlist', 'aria-label': 'Favoriten' }, h(SectionHead, { title: 'Favoriten' }), (d.favorites || []).length ? d.favorites.map(function (id, i) { return row(nuEntry(db, id), i); }) : h(EmptyState, { icon: 'star', title: 'Noch keine Favoriten', text: 'Stern in einem Lebensmittel antippen.' })),
        h('section', { key: 'g', className: 'ng-material ng-foodlist', 'aria-label': 'Meine Gerichte' }, h(SectionHead, { title: 'Meine Gerichte', action: 'Neu', actionIcon: 'plus', onAction: function (e) { if (p.onNewRecipe) p.onNewRecipe(e.currentTarget.closest('section')); } }),
          Object.keys(db.recipes).map(function (k, i) { return row(nuEntry(db, 'r:' + k), i); }))],
      added.length ? h('div', { className: 'ng-dock' },
        h('p', { className: 'meta ng-soft ng-num ng-dock-status' }, nb(added.length + (added.length === 1 ? ' Eintrag' : ' Einträge') + ' in ' + mealLabel + ' · ' + nuKcal(addedKcal) + ' kcal')),
        h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: p.onDone }, 'Fertig')) : null);
  }

  /* Portion wählen: Einheit, Menge, was das bringt */
  function FoodDetail(p) {
    var db = p.db, entry = p.entry, rec = entry.recipe, f = entry.food;
    var init = p.initial || (rec ? { n: 1, u: 0 } : { n: f.def.n, u: f.def.u });
    var U = useState(init.u || 0), N = useState(init.n), u = U[0], n = N[0];
    var unit = rec ? null : f.units[u];
    var tot = rec ? nuAdd(nuZero(), nuOfRecipe(db, rec), n) : nuOfFood(f, nuGrams(f, n, u));
    var grams = rec ? nuOfRecipe(db, rec).grams * n : nuGrams(f, n, u);
    var kc = useTween(tot.kcal, 500);
    function step(dir) {
      if (rec) { N[1](Math.max(0.5, n + dir * 0.5)); return; }
      if (unit.l === 'g') N[1](Math.max(5, n + dir * (n >= 100 ? 10 : 5))); else N[1](Math.max(0.5, n + dir * 0.5));
      vibrate(6);
    }
    function pickUnit(lbl) {
      var i = 0; f.units.forEach(function (x, k) { if (x.l === lbl) i = k; });
      var g = nuGrams(f, n, u);
      U[1](i); N[1](f.units[i].l === 'g' ? Math.max(5, Math.round(g / 5) * 5) : Math.max(0.5, Math.round(g / f.units[i].g * 2) / 2));
    }
    var mealLabel = p.mealLabel || '';
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: true, wz: 'title', title: entry.name, onBack: p.onBack, right: f ? h(GlassButton, { label: p.fav ? 'Aus Favoriten entfernen' : 'Zu Favoriten', icon: p.fav ? 'star-fill' : 'star', size: 44, className: p.fav ? 'ng-isfav' : '', onPress: p.onFav }) : null }),
      h('div', { className: 'ng-trhero' },
        h('span', { className: 'numeral-l ng-num' }, nuKcal(kc), h('span', { className: 'ng-sleep-unit' }, ' kcal')),
        h('p', { className: 'ng-page-lead ng-num' }, nb(rec ? nuAmount(n) + (n === 1 ? ' Portion' : ' Portionen') + ' · ' + formatNumber(Math.round(grams)) + ' g' : (unit.l === 'g' ? formatNumber(n) + ' g' : nuAmount(n) + ' ' + unit.l + ' · ' + formatNumber(Math.round(grams)) + ' g')))),
      h('section', { className: 'ng-material ng-portion', 'aria-label': 'Portion' },
        rec ? null : h(ChipRow, { wrap: true, label: 'Einheit', value: unit.l, options: f.units.map(function (x) { return { value: x.l, label: x.l === 'g' ? 'Gramm' : x.l + ' · ' + formatNumber(x.g) + ' g' }; }), onChange: pickUnit }),
        h(OptionRow, { label: rec ? 'Portionen' : 'Menge', sub: rec ? 'Das Gericht ergibt ' + rec.servings + (rec.servings === 1 ? ' Portion' : ' Portionen') : null },
          h(Stepper, { compact: true, label: 'Menge', value: n, min: rec ? 0.5 : (unit.l === 'g' ? 5 : 0.5), onStep: step }, h('span', { className: 'ng-num ng-stepper-num' }, rec || unit.l !== 'g' ? nuAmount(n) : formatNumber(n) + ' g')))),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Makros' }, h(SectionHead, { title: 'Makros' }), h(MacroSplit, { totals: tot })),
      rec ? h('section', { className: 'ng-material ng-foodlist', 'aria-label': 'Zutaten' }, h(SectionHead, { title: 'Zutaten' }),
        rec.parts.map(function (pt, i) { var fd = db.foods[pt[0]]; return fd ? h('div', { key: i, className: 'ng-zutat' }, h('span', { className: 'ng-vital-label' }, fd.name), h('span', { className: 'meta ng-muted ng-num' }, nb(formatNumber(Math.round(pt[1] / rec.servings)) + ' g je Portion'))) : null; })) : null,
      f ? h(Disclosure, { title: 'Nährwerte je 100 g' },
        h('div', { className: 'ng-nutable' }, [['Energie', f.kcal, 'kcal'], ['Eiweiß', f.p, 'g'], ['Kohlenhydrate', f.c, 'g'], ['davon Zucker', f.sug, 'g', true], ['Fett', f.f, 'g'], ['davon gesättigt', f.sat, 'g', true], ['Ballaststoffe', f.fib, 'g'], ['Salz', f.salt, 'g']].map(function (r, i) {
          return h('div', { key: i, className: cx('ng-nutable-row', r[3] && 'is-sub') }, h('span', null, r[0]), h('span', { className: 'ng-num' }, nb(formatNumber(r[1], r[1] % 1 ? 1 : 0) + ' ' + r[2])));
        }), h('p', { className: 'meta ng-muted' }, f.verified ? 'Werte geprüft' : 'Von anderen eingetragen, nicht geprüft'))) : null,
      h('div', { className: 'ng-dock' },
        p.mode === 'edit' ? h('div', { className: 'ng-dock-row' },
          h('button', { type: 'button', className: 'ng-textbtn is-danger callout', onClick: p.onRemove }, h(Icon, { name: 'trash', size: 16 }), 'Entfernen'),
          h('button', { type: 'button', className: 'ng-goldbtn', style: { flex: 1 }, onClick: function () { p.onSave({ n: n, u: u }); } }, 'Sichern')) :
          h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () { p.onSave({ n: n, u: u }); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.4 }), nb('Zu ' + mealLabel + ' hinzufügen'))));
  }

  /* Kamera: Foto vom Teller oder Barcode. Im Prototyp ein ruhiges Bild statt Kamera */
  function CameraView(p) {
    var bar = p.mode === 'barcode', sh = useState(false);
    useEffect(function () { if (!bar || p.auto === false) return undefined; var t = setTimeout(function () { vibrate([10, 30, 10]); if (p.onFound) p.onFound(); }, prefersReduced() ? 600 : 1800); return function () { clearTimeout(t); }; }, []);
    return h('div', { className: cx('ng-cam', bar && 'is-barcode') },
      h('div', { className: 'ng-cam-feed', 'aria-hidden': 'true' }, bar ? h('span', { className: 'ng-cam-pack' }, h('span', { className: 'ng-cam-code' })) : h('span', { className: 'ng-cam-plate' }, h('span', null), h('span', null), h('span', null))),
      h('div', { className: 'ng-cam-frame', 'aria-hidden': 'true', onClick: bar && p.onFound ? function () { p.onFound(); } : undefined }, h('i'), h('i'), h('i'), h('i'), bar ? h('span', { className: 'ng-cam-scan' }) : null),
      h('header', { className: 'ng-cam-head' },
        h(GlassButton, { label: 'Zurück', icon: 'back', size: 44, onPress: p.onBack }),
        h('span', { className: 'headline', 'data-wz': 'title' }, bar ? 'Barcode' : 'Foto'),
        h('span', { style: { width: 44 } })),
      h('p', { className: 'ng-cam-hint callout' }, bar ? 'Barcode in den Rahmen halten' : 'Den ganzen Teller ins Bild'),
      bar ? h('button', { type: 'button', className: 'ng-textbtn callout ng-cam-alt', onClick: p.onManual }, 'Nummer eingeben') :
        h('button', { type: 'button', className: cx('ng-shutter', sh[0] && 'is-shot'), 'aria-label': 'Foto aufnehmen', onClick: function () { if (sh[0]) return; sh[1](true); vibrate(18); setTimeout(function () { if (p.onCapture) p.onCapture(); }, prefersReduced() ? 0 : 260); } }, h('span', null)));
  }

  /* Was AyriAI erkannt hat: Mengen prüfen, dann hinzufügen */
  function AiResult(p) {
    var db = p.db, ld = useState(true);
    useEffect(function () { var t = setTimeout(function () { ld[1](false); }, prefersReduced() ? 0 : 1300); return function () { clearTimeout(t); }; }, []);
    var items = p.items || [], tot = nuSum(db, items), kc = useTween(ld[0] ? 0 : tot.kcal, 700);
    var unsure = items.filter(function (x) { return !x.sure; });
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: true, title: p.source === 'photo' ? 'Foto erkannt' : 'Erkannt', onBack: p.onBack }),
      p.source === 'photo' ? h('div', { className: 'ng-airesult-top' }, h('span', { className: 'ng-cam-thumb', 'aria-hidden': 'true' }, h('span', { className: 'ng-cam-plate is-small' }, h('span', null), h('span', null), h('span', null))),
        h('div', { className: 'ng-wrow-text' }, h('span', { className: 'meta ng-soft' }, 'AyriAI'), h('span', { className: 'headline' }, p.title))) :
        h('p', { className: 'ng-body ng-airesult-quote' }, '„' + p.input + '“'),
      h('div', { className: 'ng-trhero' }, ld[0] ? h('span', { className: 'ng-airesult-skel', 'aria-hidden': 'true' }) : h('span', { className: 'numeral-l ng-num' }, nuKcal(kc), h('span', { className: 'ng-sleep-unit' }, ' kcal')), h('p', { className: 'ng-page-lead ng-num', 'aria-live': 'polite' }, ld[0] ? 'AyriAI erkennt die Bestandteile …' : nb(items.length + ' Bestandteile · ' + Math.round(tot.p) + ' g Eiweiß'))),
      ld[0] ? h('section', { className: 'ng-material ng-sum-card' }, h('div', { className: 'ng-skel' }, h('span', null), h('span', null), h('span', { style: { width: '60%' } }))) :
        h('section', { className: 'ng-material ng-foodlist', 'aria-label': 'Bestandteile' },
          items.map(function (x, i) {
            var fd = db.foods[x.food], unit = fd.units[x.u || 0], g = unit.l === 'g';
            return h('div', { key: i, className: 'ng-airow' },
              h('div', { className: 'ng-wrow-text' },
                h('span', { className: 'ng-wrow-title' }, fd.name, x.sure ? null : h('span', { className: 'ng-badge is-copper' }, 'prüfen')),
                h('span', { className: 'meta ng-muted ng-num' }, nb(nuPortion(db, x) + ' · ' + nuKcal(nuOfItem(db, x).kcal) + ' kcal'))),
              h(Stepper, { compact: true, label: fd.name, value: x.n, min: g ? 5 : 0.5, onStep: function (dir) { if (p.onChange) p.onChange(i, Math.max(g ? 5 : 0.5, x.n + dir * (g ? 10 : 0.5))); } }, h('span', { className: 'ng-num ng-stepper-num' }, g ? formatNumber(x.n) + ' g' : nuAmount(x.n))),
              h('button', { type: 'button', className: 'ng-round ng-airow-x', 'aria-label': fd.name + ' entfernen', onClick: function () { if (p.onRemove) p.onRemove(i); } }, h(Icon, { name: 'close', size: 15, strokeWidth: 2.2 })));
          })),
      !ld[0] && unsure.length ? h(AiNote, { text: unsure.map(function (x) { return db.foods[x.food].name; }).join(' und ') + ' ist geschätzt. Stimmt die Menge nicht, kurz anpassen.' }) : null,
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', disabled: ld[0] || !items.length, onClick: p.onAdd }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.4 }), nb('Zu ' + (p.mealLabel || '') + ' hinzufügen'))));
  }

  /* Sprechen oder schreiben, AyriAI macht daraus Einträge */
  function TextLog(p) {
    var t = useState(''), rec = useState(false);
    function listen() {
      if (rec[0]) return; rec[1](true); vibrate(10);
      var full = p.sample || '', i = 0;
      var iv = setInterval(function () { i += 3; t[1](full.slice(0, i)); if (i >= full.length) { clearInterval(iv); rec[1](false); } }, prefersReduced() ? 1 : 40);
    }
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: true, wz: 'title', title: 'Sprechen', onBack: p.onBack }),
      h('p', { className: 'ng-body ng-soft' }, 'Sag oder schreib, was es gab – mit Mengen, wenn du sie weißt.'),
      h('section', { className: 'ng-material ng-sum-card ng-textlog' },
        h('textarea', { className: 'ng-input ng-textarea', rows: 4, placeholder: 'Zum Beispiel: zwei Eier und ein Vollkornbrot', value: t[0], onChange: function (e) { t[1](e.target.value); }, 'aria-label': 'Was hast du gegessen?' }),
        h('button', { type: 'button', className: cx('ng-micbtn', rec[0] && 'is-rec'), 'aria-label': rec[0] ? 'Hört zu' : 'Sprechen', onClick: listen }, h(Icon, { name: 'mic', size: 22 }), h('span', { className: 'callout' }, rec[0] ? 'Hört zu …' : 'Zum Sprechen tippen'))),
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', disabled: t[0].trim().length < 4 || rec[0], onClick: function () { p.onRecognize(t[0]); } }, 'Erkennen')));
  }

  /* Nur Kalorien (und auf Wunsch Makros), ohne Lebensmittel */
  function QuickAdd(p) {
    var I = p.initial || {}, k = useState(I.kcal || 300), P = useState(I.p || 0), C = useState(I.c || 0), F = useState(I.f || 0), nm = useState(I.name && I.name !== 'Schnell erfasst' ? I.name : '');
    function out() { return { quick: true, kcal: k[0], p: P[0], c: C[0], f: F[0], name: nm[0].trim() || 'Schnell erfasst' }; }
    function st(s, step, min) { return function (dir) { s[1](Math.max(min || 0, s[0] + dir * step)); vibrate(6); }; }
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: true, wz: 'title', title: p.mode === 'edit' ? 'Schnell erfasst' : 'Schnell', onBack: p.onBack }),
      h('section', { className: 'ng-material ng-sum-card ng-quick' },
        h(Stepper, { label: 'Kalorien', value: k[0], min: 10, onStep: st(k, 10, 10) }, h('span', { className: 'numeral-l ng-num' }, nuKcal(k[0]), h('span', { className: 'ng-sleep-unit' }, ' kcal')))),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Makros' },
        h(SectionHead, { title: 'Makros' }),
        [['Eiweiß', P], ['Kohlenhydrate', C], ['Fett', F]].map(function (r, i) {
          return h(OptionRow, { key: i, label: r[0] }, h(Stepper, { compact: true, label: r[0], value: r[1][0], min: 0, onStep: st(r[1], 5) }, h('span', { className: 'ng-num ng-stepper-num' }, nb(r[1][0] + ' g'))));
        }),
        h('p', { className: 'meta ng-muted' }, 'Freiwillig. Ohne Makros zählt der Eintrag nur zu den Kalorien.')),
      h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Name'), h('input', { className: 'ng-input', placeholder: 'Zum Beispiel: Kuchen beim Bäcker', value: nm[0], onChange: function (e) { nm[1](e.target.value); } })),
      h('div', { className: 'ng-dock' }, p.mode === 'edit' ? h('div', { className: 'ng-dock-row' },
          h('button', { type: 'button', className: 'ng-textbtn is-danger callout', onClick: p.onRemove }, h(Icon, { name: 'trash', size: 16 }), 'Entfernen'),
          h('button', { type: 'button', className: 'ng-goldbtn', style: { flex: 1 }, onClick: function () { p.onAdd(out()); } }, 'Sichern')) :
        h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () { p.onAdd(out()); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.4 }), nb('Zu ' + (p.mealLabel || '') + ' hinzufügen'))));
  }

  /* Eigenes Gericht: Zutaten in Gramm, Portionen, Werte je Portion */
  function RecipeForm(p) {
    var db = p.db, init = p.initial || {}, nm = useState(init.name || ''), sv = useState(init.servings || 2), parts = useState(init.parts || [['chicken', 300], ['pasta', 440], ['tomsauce', 300]]), q = useState('');
    var rec = { name: nm[0] || 'Neues Gericht', servings: sv[0], parts: parts[0] }, per = nuOfRecipe(db, rec);
    var query = q[0].trim().toLowerCase();
    var hits = query ? Object.keys(db.foods).map(function (k) { return db.foods[k]; }).filter(function (f) { return f.name.toLowerCase().indexOf(query) >= 0; }).slice(0, 5) : [];
    function setPart(i, v) { var a = parts[0].slice(); if (v == null) a.splice(i, 1); else a[i] = [a[i][0], v]; parts[1](a); }
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: true, title: 'Neues Gericht', onBack: p.onBack }),
      h('label', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Name'), h('input', { className: 'ng-input', placeholder: 'Zum Beispiel: Nudeln mit Hähnchen', value: nm[0], onChange: function (e) { nm[1](e.target.value); } })),
      h('section', { className: 'ng-material ng-foodlist', 'aria-label': 'Zutaten' },
        h(SectionHead, { title: 'Zutaten' }),
        parts[0].map(function (pt, i) {
          var fd = db.foods[pt[0]];
          return h('div', { key: pt[0] + i, className: 'ng-airow' },
            h('div', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, fd.name), h('span', { className: 'meta ng-muted ng-num' }, nb(nuKcal(nuOfFood(fd, pt[1]).kcal) + ' kcal'))),
            h(Stepper, { compact: true, label: fd.name, value: pt[1], min: 10, onStep: function (dir) { setPart(i, Math.max(10, pt[1] + dir * 10)); } }, h('span', { className: 'ng-num ng-stepper-num' }, nb(formatNumber(pt[1]) + ' g'))),
            h('button', { type: 'button', className: 'ng-round ng-airow-x', 'aria-label': fd.name + ' entfernen', onClick: function () { setPart(i, null); } }, h(Icon, { name: 'close', size: 15, strokeWidth: 2.2 })));
        }),
        h('label', { className: 'ng-search' }, h(Icon, { name: 'plus', size: 18 }), h('input', { className: 'ng-input is-bare', placeholder: 'Zutat hinzufügen', value: q[0], onChange: function (e) { q[1](e.target.value); }, 'aria-label': 'Zutat suchen' })),
        hits.map(function (f) { return h('button', { key: f.id, type: 'button', className: 'ng-linkrow', onClick: function () { parts[1](parts[0].concat([[f.id, Math.round(nuGrams(f, f.def.n, f.def.u))]])); q[1](''); } }, h('span', { className: 'ng-vital-label' }, f.name), h('span', { className: 'meta ng-muted ng-num' }, nb(f.kcal + ' kcal je 100 g'))); })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Je Portion' },
        h(OptionRow, { label: 'Portionen', sub: 'So viele Teller ergibt das Rezept' }, h(Stepper, { compact: true, label: 'Portionen', value: sv[0], min: 1, onStep: function (dir) { sv[1](Math.max(1, sv[0] + dir)); } }, h('span', { className: 'ng-num ng-stepper-num' }, sv[0]))),
        h('div', { className: 'ng-recipe-per' }, h('span', { className: 'metric-l ng-num' }, nuKcal(per.kcal), h('span', { className: 'ng-unit' }, ' kcal')), h('span', { className: 'meta ng-muted ng-num' }, nb('je Portion · ' + formatNumber(Math.round(per.grams)) + ' g'))),
        h(MacroSplit, { totals: per })),
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', disabled: !nm[0].trim() || !parts[0].length, onClick: function () { p.onSave({ id: 'u' + Date.now(), name: nm[0].trim(), servings: sv[0], parts: parts[0] }); } }, 'Gericht sichern')));
  }
  /* ========== Ernährung: Seiten ========== */
  /* Kalorien je Tag als Balken, gemessen am Ziel des Tages; viele Tage werden schmal */
  function KcalBars(p) {
    var items = p.items || [], H = p.height || 96, ready = useReady(p.delay == null ? 250 : p.delay), dense = items.length > 14;
    return h('div', { className: 'ng-kbars-wrap' },
      h('div', { className: cx('ng-wbars ng-kbars', dense && 'is-dense'), style: { height: H }, role: 'img', 'aria-label': p.label || 'Kalorien je Tag' },
        h('span', { className: 'ng-wbars-goal', style: { bottom: (H * 0.77) + 'px' } }),
        items.map(function (d, i) {
          var r = d.goal ? d.eaten / d.goal : 0;
          return h('span', { key: i, className: cx('ng-wbar', 'is-' + d.state) },
            d.state === 'later' ? h('span', { className: 'ng-wbar-later' }) : h('span', { className: 'ng-wbar-fill', style: { height: Math.max(3, Math.min(1.3, r) * H * 0.77) + 'px', transform: 'scaleY(' + (ready ? 1 : 0) + ')', transitionDelay: (dense ? i * 6 : i * 50) + 'ms' } }),
            dense ? null : h('span', { className: 'meta ng-wbar-d' }, d.d));
        })),
      dense && p.ends ? h('div', { className: 'ng-kbars-ends meta ng-muted ng-num' }, h('span', null, p.ends[0]), h('span', null, p.ends[1])) : null);
  }
  /* Makros als Zeilen: gegessen / Ziel, Leiste, Anteil an den Kalorien */
  function MacroRows(p) {
    var t = p.totals || nuZero(), g = p.targets || {}, ready = useReady(p.delay == null ? 300 : p.delay);
    var kc = NU_MACROS.reduce(function (a, m) { return a + (t[m.key] || 0) * m.k; }, 0) || 1;
    return h('div', { className: 'ng-mrows' }, NU_MACROS.map(function (m) {
      var v = t[m.key] || 0, goal = g[m.key] || 1;
      return h('div', { key: m.key, className: 'ng-mrow' },
        h('div', { className: 'ng-mrow-top' },
          h('span', { className: 'ng-vital-label' }, h('span', { 'data-zoom': p.zoom ? p.zoom + '-' + m.key : undefined, 'data-zoom-mode': p.zoom ? 'text' : undefined }, m.label)),
          h('span', { className: 'ng-num ng-mrow-val' }, Math.round(v), h('span', { className: 'ng-mtrio-goal' }, nb(' / ' + goal + ' g')))),
        h('span', { className: 'ng-mtrio-bar is-thick' }, h('span', { style: { background: m.color, transform: 'scaleX(' + (ready ? Math.min(1, v / goal) : 0) + ')' } })),
        h('span', { className: 'meta ng-muted ng-num' }, nb(Math.round(v * m.k / kc * 100) + ' % der Kalorien · ' + (v >= goal ? 'Ziel erreicht' : 'noch ' + Math.round(goal - v) + ' g'))));
    }));
  }

  /* Eine Mahlzeit: was drin ist, Portionen ändern, als Gericht sichern, auf heute kopieren */
  function MealPage(p) {
    var db = p.db, day = p.day, m = p.mealModel, meal = m.meal, items = m.items || [], t = m.total;
    var pct = day.goal ? Math.round(t.kcal / day.goal * 100) : 0;
    var canRecipe = items.length >= 2 && !items.some(function (x) { return x.quick || nuIsRecipe(x); });
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { kicker: [day.isToday ? 'Heute' : day.meta.label, m.time || null], title: meal.label, zoom: 'meal-' + meal.key }),
      items.length ? h('div', { className: 'ng-trhero' },
        h('span', { className: 'numeral-xl ng-num ng-sum-num', 'data-zoom': 'meal-kcal-' + meal.key, 'data-zoom-mode': 'text' }, nuKcal(t.kcal), h('span', { className: 'ng-sleep-unit' }, ' kcal')),
        h('p', { className: 'ng-page-lead ng-num' }, nb(Math.round(t.p) + ' g Eiweiß · ' + pct + ' % vom Tagesziel'))) : null,
      items.length ? h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Makros' }, h(SectionHead, { title: 'Makros' }), h(MacroSplit, { totals: t })) : null,
      h('section', { className: 'ng-material ng-foodlist', 'aria-label': 'Einträge' },
        h(SectionHead, { title: items.length === 1 ? '1 Eintrag' : items.length + ' Einträge' }),
        items.length ? items.map(function (x, i) {
          return h(FoodRow, { key: i + nuName(db, x), name: nuName(db, x), recipe: nuIsRecipe(x), sub: nuPortion(db, x) + (x.photo ? ' · per Foto' : ''), kcal: nuOfItem(db, x).kcal, onOpen: function (el) { if (p.onItem) p.onItem(i, el); } });
        }) : h(EmptyState, { icon: meal.icon, title: 'Noch nichts erfasst', text: 'Mit Foto, Barcode oder Suche hinzufügen.' })),
      h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function (e) { if (p.onAdd) p.onAdd(e.currentTarget); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.4 }), 'Hinzufügen'),
      items.length ? h('div', { className: 'ng-material ng-nulinks' },
        canRecipe ? h('button', { type: 'button', className: 'ng-linkrow', onClick: function (e) { if (p.onRecipe) p.onRecipe(e.currentTarget); } }, h('span', { className: 'ng-vital-label' }, 'Als Gericht sichern'), h(Icon, { name: 'bookmark', size: 16 })) : null,
        day.isPast ? h('button', { type: 'button', className: 'ng-linkrow', onClick: p.onCopy }, h('span', { className: 'ng-vital-label' }, 'Auf heute kopieren'), h(Icon, { name: 'copy', size: 16 })) : null,
        h('button', { type: 'button', className: 'ng-linkrow is-danger', onClick: p.onClear }, h('span', { className: 'ng-vital-label' }, meal.label + ' leeren'), h(Icon, { name: 'trash', size: 16 }))) : null);
  }

  /* Nährwerte des Tages: Eiweiß vorn, Makros, was darüber hinaus zählt */
  function NutrientsPage(p) {
    var day = p.day, t = day.totals, g = day.targets, G = p.goals, d = p.data;
    var pLeft = Math.max(0, Math.round(g.p - t.p));
    var lead = day.isToday ? (pLeft ? 'Von ' + g.p + ' g. Noch ' + pLeft + ' g bis zum Ziel.' : 'Ziel von ' + g.p + ' g erreicht.') : (t.p >= g.p * 0.9 ? 'Ziel von ' + g.p + ' g erreicht.' : 'Ziel war ' + g.p + ' g.');
    var satMax = Math.round(day.goal * 0.1 / 9);
    var waterL = day.water * (d.glassMl || 250) / 1000, waterGoal = G.water || 2.5;
    var rows = [
      { label: 'Ballaststoffe', v: t.fib, goal: 30, min: true, unit: 'g' },
      { label: 'Zucker', v: t.sug, goal: 50, unit: 'g' },
      { label: 'Gesättigte Fettsäuren', v: t.sat, goal: satMax, unit: 'g' },
      { label: 'Salz', v: t.salt, goal: 6, unit: 'g', dec: 1 },
      { label: 'Wasser', v: waterL, goal: waterGoal, min: true, unit: 'l', dec: 1 }
    ];
    var preset = NU_PRESETS.filter(function (x) { return x.key === G.preset; })[0] || NU_PRESETS[1];
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { kicker: [day.isToday ? 'Heute' : day.meta.label], title: 'Nährwerte' }),
      h(TrHero, { value: Math.round(t.p), unit: 'g Eiweiß', lead: nb(lead) }),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Makros' }, h(SectionHead, { title: 'Makros' }), h(MacroRows, { totals: t, targets: g, zoom: 'nutrients' })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Weitere Nährwerte' },
        h(SectionHead, { title: 'Weitere Nährwerte' }),
        h('div', { className: 'ng-nurows' }, rows.map(function (r, i) {
          var q = r.goal ? r.v / r.goal : 0, bad = !r.min && q > 1, good = r.min && q >= 1;
          return h('div', { key: i, className: 'ng-nurow' },
            h('div', { className: 'ng-mrow-top' }, h('span', { className: 'ng-vital-label' }, r.label),
              h('span', { className: cx('ng-num ng-nurow-val', bad && 'ng-copper') }, formatNumber(r.v, r.dec || 0), h('span', { className: 'ng-mtrio-goal' }, nb((r.min ? ' / mind. ' : ' / höchstens ') + formatNumber(r.goal, r.dec || 0) + ' ' + r.unit)))),
            h('span', { className: cx('ng-mtrio-bar', bad && 'is-over', good && 'is-good') }, h('span', { style: { transform: 'scaleX(' + Math.min(1, q) + ')' } })));
        }))),
      h(Disclosure, { title: 'So entstehen deine Ziele' }, h('div', { className: 'ng-nutext' },
        h('p', { className: 'ng-body ng-soft ng-num' }, nb(preset.label + ': ' + preset.sub + '. Bei ' + formatNumber(G.weight, 1) + ' kg und ' + nuKcal(day.goal) + ' kcal ergibt das ' + g.p + ' g Eiweiß, ' + g.c + ' g Kohlenhydrate und ' + g.f + ' g Fett.')),
        h('p', { className: 'ng-body ng-soft' }, 'Zucker, Salz und gesättigte Fette sind Obergrenzen nach den Empfehlungen der DGE, Ballaststoffe und Wasser Mindestmengen.'))),
      h('button', { type: 'button', className: 'ng-linkrow is-card ng-material', onClick: function (e) { if (p.onGoals) p.onGoals(e.currentTarget); } }, h('span', { className: 'ng-vital-label' }, 'Ziele ändern'), h(Icon, { name: 'chevron', size: 16 })),
      h('p', { className: 'meta ng-muted ng-page-foot' }, 'Werte aus der Lebensmitteldatenbank · Richtwerte der DGE'));
  }

  /* Verlauf: Kalorien gegen das Ziel, Makros im Schnitt, Gewicht, Wasser */
  var NU_MONTHS = ['Jan.', 'Feb.', 'März', 'Apr.', 'Mai', 'Juni', 'Juli', 'Aug.', 'Sep.', 'Okt.', 'Nov.', 'Dez.'];
  function nuDateLabel(back) { var dt = new Date(2026, 10, 6 - back); return dt.getDate() + '. ' + NU_MONTHS[dt.getMonth()]; }
  function HistoryPage(p) {
    var per = useState(p.period || '4 W'), P = per[0], H = p.history, n = H.kcal.length, wk = p.week || [];
    var days = { '1 W': 7, '4 W': 28, '3 M': 89 }[P];
    var items, done;
    if (P === '1 W') { items = wk; done = wk.filter(function (x) { return x.state === 'ok' || x.state === 'over' || x.state === 'under'; }); }
    else {
      items = []; for (var i = n - 1 - days; i < n - 1; i++) items.push({ eaten: H.kcal[i], goal: H.goal[i], state: nuDayState(H.kcal[i], H.goal[i], 0, 1) });
      done = items;
    }
    var avg = done.length ? Math.round(done.reduce(function (a, x) { return a + x.eaten; }, 0) / done.length) : 0;
    var avgGoal = done.length ? Math.round(done.reduce(function (a, x) { return a + x.goal; }, 0) / done.length) : 0;
    var inGoal = done.filter(function (x) { return x.state === 'ok'; }).length;
    var shown = useCountUp(avg, 700);
    var from = P === '1 W' ? n - 1 - done.length : n - 1 - days;
    var prot = 0, k = 0; for (var j = from; j < n - 1; j++) { prot += H.protein[j]; k += H.kcal[j]; }
    var cnt = Math.max(1, n - 1 - from); prot /= cnt; k /= cnt;
    var fat = k * 0.3 / 9, carb = (k - prot * 4 - fat * 9) / 4;
    var wN = { '1 W': 7, '4 W': 28, '3 M': 90 }[P], ws = H.weight.slice(-wN), wl = ws.map(function (_, i) { return nuDateLabel(ws.length - 1 - i); });
    var wd = ws[ws.length - 1] - ws[0];
    var wat = H.water.slice(-1 - (P === '1 W' ? done.length : days), -1), watAvg = wat.length ? wat.reduce(function (a, x) { return a + x; }, 0) / wat.length : 0, watHit = wat.filter(function (x) { return x >= (p.waterGoal || 2.5); }).length;
    var perWord = { '1 W': 'diese Woche', '4 W': 'in 4 Wochen', '3 M': 'in 3 Monaten' }[P];
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { kicker: ['Ernährung'], title: 'Verlauf', zoom: 'nuhist' }),
      h(Segmented, { label: 'Zeitraum', value: P, options: ['1 W', '4 W', '3 M'], onChange: per[1] }),
      h(TrHero, { value: nuKcal(shown), unit: 'kcal', lead: nb('Ø am Tag · im Ziel an ' + inGoal + ' von ' + done.length + ' Tagen') }),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Kalorien je Tag' },
        h('div', { className: 'ng-trsec-head' }, h('h2', { className: 'section-title' }, 'Kalorien je Tag'), h('span', { className: 'meta ng-soft ng-num' }, nb('Ziel Ø ' + nuKcal(avgGoal)))),
        h(KcalBars, { key: P, items: items, height: 96, ends: P === '1 W' ? null : [nuDateLabel(days), nuDateLabel(1)], label: 'Kalorien je Tag, gemessen am Ziel des Tages (gestrichelt)' })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Makros im Schnitt' },
        h(SectionHead, { title: 'Makros im Schnitt' }),
        h(MacroSplit, { key: P, totals: { p: prot, c: carb, f: fat } })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Gewicht' },
        h(SectionHead, { title: 'Gewicht', action: 'Eintragen', actionIcon: 'plus', onAction: function (e) { if (p.onWeight) p.onWeight(e.currentTarget); } }),
        h('div', { className: 'ng-nuweight-head' }, h('span', { className: 'metric-l ng-num' }, formatNumber(ws[ws.length - 1], 1), h('span', { className: 'ng-unit' }, ' kg')),
          h('span', { className: 'meta ng-soft ng-num' }, nb((wd <= 0 ? '−' : '+') + formatNumber(Math.abs(wd), 1) + ' kg ' + perWord))),
        h(TrendChart, { key: P, values: ws, labels: wl, unit: ' kg', decimals: 1, tone: 'leaf', width: 322, height: 120 })),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Wasser' },
        h(SectionHead, { title: 'Wasser' }),
        h(KeyStats, { items: [['Ø am Tag', formatNumber(watAvg, 1), 'l'], ['Ziel erreicht', watHit + ' von ' + wat.length, 'Tagen']] })),
      h('p', { className: 'meta ng-muted ng-page-foot' }, 'Ohne den laufenden Tag · Gewicht aus Apple Health und eigenen Einträgen'));
  }

  /* Ziele: Richtung, Tempo, Training, Makros, Wasser */
  function GoalsForm(p) {
    var S = useState(function () { return clone(p.goals); }), G = S[0];
    function set(k, v) { S[1](function (o) { var n = clone(o); n[k] = v; return n; }); }
    var base = nuBase(G), maxTrain = G.training ? base + 450 : base, tg = nuTargets(G, base);
    var paces = G.mode === 'abnehmen' ? [0.25, 0.5, 0.75] : [0.25, 0.5];
    var kc = useTween(base, 500);
    var custom = G.custom, customK = custom.p * 4 + custom.c * 4 + custom.f * 9;
    function stepC(key, dir) { var c = assign({}, G.custom); c[key] = Math.max(0, c[key] + dir * 5); set('custom', c); }
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: !!p.onBack, title: 'Ziele', onBack: p.onBack, onClose: p.onBack ? null : p.onClose }),
      h(Segmented, { label: 'Ziel', value: G.mode, options: [{ value: 'abnehmen', label: 'Abnehmen' }, { value: 'halten', label: 'Halten' }, { value: 'aufbauen', label: 'Aufbauen' }], onChange: function (v) { S[1](function (o) { var n = clone(o); n.mode = v; if (v === 'aufbauen' && n.pace > 0.5) n.pace = 0.25; return n; }); } }),
      h('section', { className: 'ng-material ng-sum-card ng-goalkcal', 'aria-label': 'Kalorien' },
        h('span', { className: 'numeral-l ng-num' }, nuKcal(kc), h('span', { className: 'ng-sleep-unit' }, ' kcal')),
        h('p', { className: 'ng-body ng-soft ng-num' }, nb(G.training ? 'Am Ruhetag. An Trainingstagen bis ' + nuKcal(maxTrain) + ' kcal.' : 'Jeden Tag gleich, Training nicht eingerechnet.')),
        G.mode !== 'halten' ? h('div', { className: 'ng-pace' },
          h('div', { className: 'ng-optrow-text' }, h('span', { className: 'ng-vital-label' }, 'Tempo je Woche'), h('span', { className: 'meta ng-muted' }, G.mode === 'abnehmen' ? 'Langsamer schont die Muskeln' : 'Langsamer baut weniger Fett auf')),
          h(Segmented, { small: true, label: 'Tempo je Woche', value: G.pace, options: paces.map(function (x) { return { value: x, label: formatNumber(x, 2).replace(/0$/, '') + ' kg' }; }), onChange: function (v) { set('pace', v); } })) : null,
        h(OptionRow, { label: 'Training einrechnen', sub: 'Die Hälfte des Verbrauchs kommt dazu' }, h(Toggle, { label: 'Training einrechnen', on: G.training, onChange: function (v) { set('training', v); } }))),
      h(Disclosure, { title: 'So wird gerechnet' },
        h('div', { className: 'ng-nutable' }, [['Grundumsatz', G.bmr], ['Alltag', G.daily], [G.mode === 'abnehmen' ? 'Defizit' : (G.mode === 'aufbauen' ? 'Überschuss' : 'Ziel'), G.mode === 'halten' ? 0 : (G.mode === 'abnehmen' ? -1 : 1) * Math.round(G.pace * 1000)]].map(function (r, i) {
          return h('div', { key: i, className: 'ng-nutable-row' }, h('span', null, r[0]), h('span', { className: 'ng-num' }, nb((r[1] < 0 ? '−' : (i ? '+' : '')) + nuKcal(Math.abs(r[1])) + ' kcal')));
        }), h('div', { className: 'ng-nutable-row is-sum' }, h('span', null, 'Ruhetag'), h('span', { className: 'ng-num' }, nb(nuKcal(base) + ' kcal')))),
        h('p', { className: 'meta ng-muted' }, 'Grundumsatz aus Alter, Größe und Gewicht, Alltag aus deinen Schritten der letzten 30 Tage.')),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Makros' },
        h(SectionHead, { title: 'Makros' }),
        h(ChipRow, { wrap: true, label: 'Verteilung', value: G.preset, options: NU_PRESETS.map(function (x) { return { value: x.key, label: x.label }; }), onChange: function (v) { set('preset', v); } }),
        G.preset === 'eigene' ? h('div', { className: 'ng-opts' }, NU_MACROS.map(function (m) {
          return h(OptionRow, { key: m.key, label: m.label }, h(Stepper, { compact: true, label: m.label, value: custom[m.key], min: 0, onStep: function (dir) { stepC(m.key, dir); } }, h('span', { className: 'ng-num ng-stepper-num' }, nb(custom[m.key] + ' g'))));
        }), h('p', { className: 'meta ng-soft ng-num' }, nb('Ergibt ' + nuKcal(customK) + ' kcal' + (Math.abs(customK - base) > 150 ? ' – ' + nuKcal(Math.abs(customK - base)) + (customK > base ? ' mehr' : ' weniger') + ' als das Kalorienziel' : '')))) :
          h('p', { className: 'meta ng-soft ng-num' }, nb((NU_PRESETS.filter(function (x) { return x.key === G.preset; })[0] || {}).sub + ' · am Ruhetag ' + tg.p + ' g Eiweiß, ' + tg.c + ' g Kohlenhydrate, ' + tg.f + ' g Fett'))),
      h('section', { className: 'ng-material ng-sum-card', 'aria-label': 'Wasser' },
        h(OptionRow, { label: 'Wasser am Tag', sub: 'Ein Glas sind 250 ml' }, h(Stepper, { compact: true, label: 'Wasser', value: G.water, min: 1, max: 5, onStep: function (dir) { set('water', Math.max(1, Math.min(5, G.water + dir * 0.25))); } }, h('span', { className: 'ng-num ng-stepper-num' }, nb(formatNumber(G.water, G.water % 1 ? 2 : 0).replace(/(,\d)0$/, '$1') + ' l'))))),
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () { p.onSave(G); } }, 'Ziele sichern')));
  }

  /* Gewicht eintragen: 0,1 kg genau, heute oder gestern */
  function WeightForm(p) {
    var V = useState(p.value || 77.9), D = useState('heute');
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { small: !!p.onBack, title: 'Gewicht', onBack: p.onBack, onClose: p.onBack ? null : p.onClose }),
      h(Segmented, { label: 'Tag', value: D[0], options: [{ value: 'heute', label: 'Heute' }, { value: 'gestern', label: 'Gestern' }], onChange: D[1] }),
      h('section', { className: 'ng-material ng-sum-card ng-weightform' },
        h(Stepper, { label: 'Gewicht', value: V[0], min: 30, max: 250, onStep: function (dir) { V[1](function (v) { return Math.round((v + dir * 0.1) * 10) / 10; }); vibrate(5); } },
          h('span', { className: 'numeral-l ng-num' }, formatNumber(V[0], 1), h('span', { className: 'ng-sleep-unit' }, ' kg'))),
        h('p', { className: 'meta ng-muted ng-num' }, nb('Zuletzt ' + formatNumber(p.value || 77.9, 1) + ' kg · am besten morgens vor dem Frühstück'))),
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function () { p.onSave(V[0], D[0]); } }, 'Eintragen')));
  }
  /* ========== Ernährung: Bereich ==========
     Hält das Protokoll der Woche, das Fenster (Erfassen, Portion, Kamera, Erkennung, Ziele, Gewicht)
     und die Seiten, die aus dem Tab zoomen (Mahlzeit, Nährwerte, Verlauf). */
  var NU_TIMES = { fruehstueck: '08:00', mittag: '12:30', snack: '16:00', abend: '19:30' };
  function nuModel(st, db, idx) {
    var meta = st.week[idx], log = (st.days || {})[idx] || { water: 0, meals: {}, times: {} };
    var goal = nuDayGoal(st.goals, meta), totals = nuZero();
    var meals = st.meals.map(function (m) { var items = (log.meals || {})[m.key] || [], t = nuSum(db, items); nuAdd(totals, t); return { meal: m, items: items, total: t, time: (log.times || {})[m.key] }; });
    return { idx: idx, meta: meta, isToday: idx === st.today, isPast: idx < st.today, totals: totals, goal: goal, targets: nuTargets(st.goals, goal), meals: meals, water: log.water || 0, state: nuDayState(totals.kcal, goal, idx, st.today) };
  }
  function nuWeek(st, db) { return st.week.map(function (m, i) { var x = nuModel(st, db, i); return { d: m.d, date: m.date, label: m.label, state: x.state, eaten: x.totals.kcal, goal: x.goal }; }); }
  /* Verlauf: die Tage dieser Woche kommen aus dem Protokoll, der laufende Tag zählt nicht mit */
  function nuHistory(st, db) {
    var H = clone(st.history), n = H.kcal.length, t = st.today;
    for (var i = 0; i <= t; i++) { var x = nuModel(st, db, i), k = n - 1 - (t - i); H.kcal[k] = Math.round(x.totals.kcal); H.goal[k] = x.goal; H.protein[k] = Math.round(x.totals.p); H.water[k] = x.water * (st.glassMl || 250) / 1000; }
    return H;
  }
  function nuEntryItem(db, entry, pick) {
    if (entry.recipe) return { food: 'r:' + entry.recipe.id, n: pick ? pick.n : 1, u: 0 };
    var f = entry.food; return { food: f.id, n: pick ? pick.n : f.def.n, u: pick ? pick.u : f.def.u };
  }

  function NutritionArea(p) {
    var S = useState(function () { return clone(p.data || {}); }), st = S[0];
    function upd(fn) { S[1](function (o) { var n = clone(o); fn(n); return n; }); }
    var db = nuDb(st);
    var SEL = useState(st.today), sel = SEL[0];
    var W = useState(null), win = W[0];
    var CL = useState(false), closing = CL[0], clT = useRef(0);
    var ADD = useState([]), added = ADD[0];
    var AI = useState(null);
    var PG = useState([]), pages = PG[0], pid = useRef(0), pageEls = useRef({});
    var DLG = useState(null), dialog = DLG[0];
    var TS = useState(null), toast = TS[0], tsT = useRef(0);
    var tabRef = useRef(null), scrollRef = useRef(null), winRef = useRef(null), sc = useState(false);

    var windowOpen = !!win && !closing, anyPage = pages.some(function (x) { return x.open; });
    useEffect(function () { if (p.onState) p.onState({ windowOpen: windowOpen, pageOpen: anyPage }); }, [windowOpen, anyPage]);
    useEffect(function () { return function () { clearTimeout(clT.current); clearTimeout(tsT.current); }; }, []);

    /* Vorschau: direkt mit einem Fenster oder Tag beginnen */
    useEffect(function () {
      var I = p.initial; if (!I) return;
      if (I.day != null) SEL[1](I.day);
      if (I.window) { if (I.window === 'ai') AI[1](clone(st.photo.items)); open(I.window, assign({ meal: I.meal || nuMealFor(st.meals, st.nowHour), day: I.day != null ? I.day : st.today }, I.extra || {})); }
    }, []);

    function isEl(x) { return !!(x && x.nodeType === 1 && x.isConnected); }
    function relRect(el) { if (!isEl(el) || !winRef.current) return null; var r = rectIn(el, zoomFrame(winRef.current)); r.radius = radiusOf(el, r.w); return r; }
    function curScroll() { var b = winRef.current && winRef.current.querySelector('.ng-trwin-body.is-in'); return b ? b.scrollTop : 0; }
    function open(screen, extra) { clearTimeout(clT.current); CL[1](false); W[1](assign({ screen: screen, stack: [] }, extra || {})); }
    function push(screen, extra, el) {
      var rc = relRect(el), sc0 = curScroll();
      W[1](function (w) { return assign({}, w, { screen: screen, stack: w ? w.stack.concat([assign({}, w, { scrollTop: sc0 })]) : [], from: rc, tr: rc ? { type: 'grow', rect: rc, src: el } : { type: 'push' } }, extra || {}); });
    }
    /* gleicher Platz im Stapel, anderer Bildschirm (Kamera → Ergebnis) */
    function swap(screen, extra, tr) { W[1](function (w) { return assign({}, w, { screen: screen, from: null, tr: tr || { type: 'fade' } }, extra || {}); }); }
    function back() { W[1](function (w) { if (!w || !w.stack.length) return null; var pv = w.stack[w.stack.length - 1]; return assign({}, pv, { tr: w.from ? { type: 'ungrow', rect: w.from, restore: pv.scrollTop } : { type: 'pop', restore: pv.scrollTop } }); }); }
    function close() { clearTimeout(clT.current); CL[1](true); clT.current = setTimeout(function () { W[1](null); CL[1](false); ADD[1]([]); }, prefersReduced() ? 0 : 420); }
    function say(text, undo) { clearTimeout(tsT.current); TS[1]({ text: text, undo: undo, id: Date.now() }); tsT.current = setTimeout(function () { TS[1](null); }, 4600); }
    function snapshot() { var prev = clone(st.days); return function () { upd(function (n) { n.days = prev; }); TS[1](null); }; }

    function pushPage(kind, props, src) { pid.current += 1; var id = pid.current; PG[1](function (a) { return a.concat([{ id: id, kind: kind, props: props || {}, src: src || null, open: true }]); }); }
    function popPage() { PG[1](function (a) { for (var i = a.length - 1; i >= 0; i--) if (a[i].open) { var b = a.slice(); b[i] = assign({}, a[i], { open: false }); return b; } return a; }); }
    function closePage(id) { PG[1](function (a) { return a.map(function (x) { return x.id === id && x.open ? assign({}, x, { open: false }) : x; }); }); }
    function dropPage(id) { PG[1](function (a) { return a.filter(function (x) { return !(x.id === id && !x.open); }); }); delete pageEls.current[id]; }

    function mealLabel(key) { return (st.meals.filter(function (m) { return m.key === key; })[0] || {}).label || ''; }
    function addItems(dayIdx, meal, items) {
      upd(function (n) {
        var d = n.days[dayIdx] = n.days[dayIdx] || { water: 0, meals: {}, times: {} };
        d.meals[meal] = (d.meals[meal] || []).concat(items.map(function (x) { var y = assign({}, x); delete y.sure; return y; }));
        d.times = d.times || {}; if (!d.times[meal]) d.times[meal] = dayIdx === n.today ? '17:54' : NU_TIMES[meal];
        items.forEach(function (x) { if (x.food && !x.quick) { n.recent = [x.food].concat(n.recent.filter(function (r) { return r !== x.food; })).slice(0, 8); } });
      });
    }
    function startLog(meal, dayIdx) {
      var d = dayIdx == null ? sel : dayIdx, m = meal;
      if (!m) { if (d === st.today) m = nuMealFor(st.meals, st.nowHour); else { var md = nuModel(st, db, d); m = (md.meals.filter(function (x) { return !x.items.length; })[0] || md.meals[3]).meal.key; } }
      ADD[1]([]); open('log', { meal: m, day: d, recent: st.recent.slice() });
    }
    function logEntry(entry, pick) {
      var item = nuEntryItem(db, entry, pick), kc = nuOfItem(db, item).kcal;
      addItems(win.day, win.meal, [item]); vibrate(12);
      ADD[1](function (a) { return a.concat([{ id: entry.id, kcal: kc }]); });
    }
    /* Plus in der Liste: übliche Portion; zweites Tippen nimmt sie wieder heraus */
    function quickToggle(entry) {
      var was = added.filter(function (a) { return a.id === entry.id; })[0];
      if (!was) { logEntry(entry); return; }
      var fid = entry.recipe ? 'r:' + entry.recipe.id : entry.food.id;
      upd(function (n) { var arr = n.days[win.day].meals[win.meal] || []; for (var i = arr.length - 1; i >= 0; i--) if (arr[i].food === fid) { arr.splice(i, 1); break; } });
      ADD[1](function (a) { var b = a.slice(), i = b.map(function (x) { return x.id; }).lastIndexOf(entry.id); if (i >= 0) b.splice(i, 1); return b; });
    }
    function addAndClose(items, text) {
      var undo = snapshot(), dayIdx = win.day, meal = win.meal, kc = nuSum(db, items).kcal;
      addItems(dayIdx, meal, items); vibrate([10, 40, 18]); close();
      say(nb((text || (items.length === 1 ? nuName(db, items[0]) : items.length + ' Einträge')) + ' in ' + mealLabel(meal) + ' · ' + nuKcal(kc) + ' kcal'), undo);
    }

    /* --- Fensterinhalt --- */
    var content = null, dark = false;
    if (win) {
      var s = win.screen, dm = nuModel(st, db, win.day != null ? win.day : sel), mLabel = mealLabel(win.meal);
      if (s === 'log') content = h(LogWindow, {
        db: db, meal: win.meal, recent: win.recent, dayLabel: dm.isToday ? 'Heute' : dm.meta.label, added: added, onClose: close, onDone: close,
        onMeal: function (k) { W[1](function (w) { return assign({}, w, { meal: k, tr: null }); }); ADD[1]([]); },
        onOpen: function (entry, el) { push('food', { entry: entry }, el); },
        onQuickAdd: quickToggle,
        onMethod: function (k, el) {
          if (k === 'photo' || k === 'barcode') push('camera', { mode: k }, el);
          else if (k === 'text') push('text', null, el); else push('quick', null, el);
        },
        onNewRecipe: function (el) { push('recipe', { initial: null, fromLog: true }, el); }
      });
      else if (s === 'food') {
        var fav = win.entry.food && (st.favorites || []).indexOf(win.entry.food.id) >= 0;
        content = h(FoodDetail, {
          key: win.entry.id, db: db, entry: win.entry, mealLabel: mLabel, fav: fav, onBack: back,
          onFav: function () { var id = win.entry.food.id; upd(function (n) { n.favorites = fav ? n.favorites.filter(function (x) { return x !== id; }) : [id].concat(n.favorites); }); vibrate(8); },
          onSave: function (pick) { logEntry(win.entry, pick); back(); }
        });
      } else if (s === 'edit') {
        var it0 = ((dm.meals.filter(function (m) { return m.meal.key === win.meal; })[0] || {}).items || [])[win.index];
        var remove = function () {
          var undo = snapshot(), nm = it0 ? nuName(db, it0) : '';
          upd(function (n) { n.days[win.day].meals[win.meal].splice(win.index, 1); }); close(); say(nm + ' entfernt', undo);
        };
        var save = function (val) { upd(function (n) { var arr = n.days[win.day].meals[win.meal]; arr[win.index] = assign({}, arr[win.index], val); }); vibrate(10); close(); };
        if (!it0) content = null;
        else if (it0.quick) content = h(QuickAdd, { mode: 'edit', initial: it0, onBack: close, onRemove: remove, onAdd: function (q) { save(q); } });
        else {
          var entry = nuIsRecipe(it0) ? { id: it0.food, recipe: db.recipes[it0.food.slice(2)], name: nuName(db, it0) } : { id: it0.food, food: db.foods[it0.food], name: nuName(db, it0) };
          content = h(FoodDetail, { key: 'e' + win.index, db: db, entry: entry, mode: 'edit', initial: { n: it0.n, u: it0.u || 0 }, mealLabel: mLabel, onBack: close, onRemove: remove, onSave: function (pick) { save({ n: pick.n, u: pick.u }); },
            fav: entry.food && (st.favorites || []).indexOf(entry.food.id) >= 0, onFav: entry.food ? function () { var id = entry.food.id, f0 = st.favorites.indexOf(id) >= 0; upd(function (n) { n.favorites = f0 ? n.favorites.filter(function (x) { return x !== id; }) : [id].concat(n.favorites); }); } : null });
        }
      } else if (s === 'camera') {
        /* Kamera bringt ihr eigenes dunkles Bild mit; das Fenster bleibt durchscheinend, damit der Wechsel nicht schwarz blitzt */
        content = h(CameraView, {
          key: win.mode, mode: win.mode, auto: !win.hold, onBack: back,
          onCapture: function () { AI[1](clone(st.photo.items)); swap('ai', { source: 'photo', title: st.photo.title }, { type: 'settle' }); },
          onFound: function () { var f = db.foods[st.barcode]; swap('food', { entry: { id: f.id, food: f, name: f.name } }, { type: 'settle' }); },
          onManual: function () { var f = db.foods[st.barcode]; swap('food', { entry: { id: f.id, food: f, name: f.name } }, { type: 'fade' }); }
        });
      } else if (s === 'ai') content = h(AiResult, {
        db: db, source: win.source, title: win.title, input: win.input, items: AI[0] || [], mealLabel: mLabel, onBack: back,
        onChange: function (i, v) { AI[1](function (a) { var b = a.slice(); b[i] = assign({}, b[i], { n: v, sure: true }); return b; }); },
        onRemove: function (i) { AI[1](function (a) { return a.filter(function (_, k) { return k !== i; }); }); },
        onAdd: function () { addAndClose((AI[0] || []).map(function (x) { return assign({}, x, win.source === 'photo' ? { photo: true } : {}); }), win.source === 'photo' ? win.title : null); }
      });
      else if (s === 'text') content = h(TextLog, { sample: st.text.input, onBack: back, onRecognize: function (t) { AI[1](clone(st.text.items)); swap('ai', { source: 'text', input: t }, { type: 'settle' }); } });
      else if (s === 'quick') content = h(QuickAdd, { mealLabel: mLabel, onBack: back, onAdd: function (q) { addAndClose([q], q.name); } });
      else if (s === 'recipe') content = h(RecipeForm, {
        db: db, initial: win.initial, onBack: win.stack.length ? back : close,
        onSave: function (r) {
          upd(function (n) { n.recipes = n.recipes.concat([r]); }); vibrate(12);
          if (win.fromLog) back(); else { close(); say(nb('„' + r.name + '“ in Meine Gerichte gesichert')); }
        }
      });
      else if (s === 'goals') content = h(GoalsForm, { goals: st.goals, onClose: close, onSave: function (G) { upd(function (n) { n.goals = G; }); close(); say('Ziele gesichert · ' + nuKcal(nuBase(G)) + ' kcal am Ruhetag'); } });
      else if (s === 'weight') {
        var wv = st.history.weight[st.history.weight.length - 1];
        content = h(WeightForm, { value: wv, onClose: close, onSave: function (v, when) { upd(function (n) { var a = n.history.weight; a[a.length - (when === 'gestern' ? 2 : 1)] = v; n.goals.weight = v; }); close(); say(nb(formatNumber(v, 1) + ' kg eingetragen')); } });
      }
    }

    /* --- Seiten über dem Tab --- */
    var week = nuWeek(st, db);
    function renderPage(pg, i) {
      var pr = pg.props, c = null, title = '';
      if (pg.kind === 'meal') {
        var md2 = nuModel(st, db, pr.day), mm = md2.meals.filter(function (x) { return x.meal.key === pr.meal; })[0];
        title = mm.meal.label;
        c = h(MealPage, {
          bare: true, db: db, day: md2, mealModel: mm,
          onItem: function (k) { open('edit', { day: pr.day, meal: pr.meal, index: k }); },
          onAdd: function () { startLog(pr.meal, pr.day); },
          onRecipe: function () { open('recipe', { initial: { name: '', servings: 1, parts: mm.items.map(function (x) { return [x.food, Math.round(nuGrams(db.foods[x.food], x.n, x.u))]; }) } }); },
          onCopy: function () { var undo = snapshot(); addItems(st.today, pr.meal, mm.items.map(function (x) { return assign({}, x, { photo: false }); })); vibrate(12); say(nb(mm.meal.label + ' auf heute kopiert · ' + nuKcal(mm.total.kcal) + ' kcal'), undo); },
          onClear: function () { DLG[1]({ kind: 'clear', day: pr.day, meal: pr.meal, label: mm.meal.label, n: mm.items.length, pageId: pg.id }); }
        });
      } else if (pg.kind === 'nutrients') { title = 'Nährwerte'; c = h(NutrientsPage, { bare: true, data: st, goals: st.goals, day: nuModel(st, db, pr.day), onGoals: function () { open('goals'); } }); }
      else if (pg.kind === 'history') { title = 'Verlauf'; c = h(HistoryPage, { bare: true, history: nuHistory(st, db), week: week, waterGoal: st.goals.water, onWeight: function () { open('weight'); } }); }
      var prevId = i > 0 ? pages[i - 1].id : null;
      var behind = i === 0 ? tabRef : { get current() { return pageEls.current[prevId] || null; } };
      return h('div', { key: pg.id, className: 'ng-trzwrap', ref: function (el) { if (el) pageEls.current[pg.id] = el; } },
        h(ZoomTransition, {
          className: 'ng-trzoom', open: pg.open, scroll: true, label: title, title: title, behindRef: behind,
          sourceRef: function () { return pg.src && pg.src.isConnected ? pg.src : null; },
          onClose: function () { closePage(pg.id); }, onClosed: function () { dropPage(pg.id); }
        }, h('div', { className: 'ng-page', 'data-zoom-scroll': '', ref: markZoomIn }, c)));
    }

    var day = nuModel(st, db, sel);
    var tabData = assign({}, st, { waterGoalGlasses: Math.round(st.goals.water * 1000 / (st.glassMl || 250)) });
    return h(React.Fragment, null,
      h('div', { ref: tabRef, className: 'ng-trarea ng-nuarea', style: { display: p.visible === false ? 'none' : undefined } },
        h('div', { ref: scrollRef, className: 'ng-trscroll', onScroll: function (e) { var y = e.currentTarget.scrollTop; sc[1](y > 46); if (p.onScroll) p.onScroll(y); } },
          h('div', { className: 'ng-trcol' },
            h(NutritionTab, { enter: p.enter,
              data: tabData, db: db, day: day, week: week,
              onPickDay: function (i) { if (i !== sel) { SEL[1](i); vibrate(6); } },
              onGoals: function () { open('goals'); },
              onNutrients: function (el) { pushPage('nutrients', { day: sel }, el); },
              onLog: function (k) { startLog(k, sel); },
              onMeal: function (k, el) { pushPage('meal', { day: sel, meal: k }, el); },
              onWater: function (n) { upd(function (x) { x.days[sel] = x.days[sel] || { water: 0, meals: {}, times: {} }; x.days[sel].water = Math.max(0, n); }); vibrate(n > day.water ? 10 : 6); },
              onHistory: function (el) { pushPage('history', {}, el); },
              onWeight: function () { open('weight'); }
            }))),
        h('div', { className: 'ng-tredge', 'aria-hidden': 'true', style: { opacity: sc[0] ? 1 : 0 } }),
        h('span', { className: 'headline ng-trinl', 'aria-hidden': 'true', style: { opacity: sc[0] ? 1 : 0 } }, 'Ernährung')),
      pages.map(renderPage),
      win && content ? h('div', { ref: winRef, className: cx('ng-trwin ng-nuwin', dark && 'is-dark', closing && 'is-closing', 'is-' + win.screen) },
        h(WinStage, { k: win.screen + (win.mode || '') + (win.entry ? win.entry.id : '') + (win.index != null ? win.index : ''), tr: win.tr, dark: dark }, content)) : null,
      toast && p.visible !== false ? h('div', { key: toast.id, className: cx('ng-nutoast ng-glass', (windowOpen || anyPage) && 'is-high'), role: 'status' },
        h(Icon, { name: 'check', size: 16, strokeWidth: 2.4 }), h('span', { className: 'callout ng-nutoast-text' }, toast.text),
        toast.undo ? h('button', { type: 'button', className: 'ng-textbtn callout', onClick: toast.undo }, 'Rückgängig') : null) : null,
      h(ConfirmDialog, {
        open: !!dialog, title: dialog ? dialog.label + ' leeren?' : '', text: dialog ? (dialog.n === 1 ? 'Der Eintrag wird entfernt.' : dialog.n + ' Einträge werden entfernt.') : '', destructive: true, confirmLabel: 'Leeren',
        onCancel: function () { DLG[1](null); },
        onConfirm: function () { var dg = dialog, undo = snapshot(); upd(function (n) { n.days[dg.day].meals[dg.meal] = []; delete n.days[dg.day].times[dg.meal]; }); DLG[1](null); closePage(dg.pageId); say(dg.label + ' geleert', undo); }
      }));
  }
  /* ========== /Ernährung ========== */

  /* ========== Tag (Bereich) ========== */
  /* ========== Tag: Rechnen ========== */
  function tgClock(m) { if (m == null) return ''; m = ((Math.round(m) % 1440) + 1440) % 1440; return Math.floor(m / 60) + ':' + ('0' + (m % 60)).slice(-2); }
  function tgDur(m) { m = Math.max(0, Math.round(m)); return m < 60 ? m + ' min' : Math.floor(m / 60) + ':' + ('0' + (m % 60)).slice(-2) + ' h'; }
  function tgIn(m) { return m <= 0 ? 'jetzt' : 'in ' + tgDur(m); }
  function tgEvents(data, day) {
    return (data.events || []).filter(function (e) { return e.day === day; }).sort(function (a, b) { return (a.allDay ? -1 : a.start) - (b.allDay ? -1 : b.start); });
  }
  function tgTimed(data, day) { return tgEvents(data, day).filter(function (e) { return !e.allDay; }); }
  /* Losgehen: erster Termin außer Haus minus Weg und Puffer */
  function tgLeave(data, day) {
    var R = data.routines || {}, evs = tgTimed(data, day).filter(function (e) { return !e.online && e.travel; });
    if (!evs.length) return null;
    var e = evs[0]; return { at: e.start - e.travel - (R.buffer || 10), ev: e };
  }
  function tgEveningFrom(data, day) {
    var last = tgTimed(data, day).filter(function (e) { return e.start < 20 * 60; }).reduce(function (a, e) { return Math.max(a, e.end || 0); }, 0);
    return Math.max(19 * 60 + 30, last + 30);
  }
  function tgAutoPhase(data, day, now, left) {
    if (day !== data.today) return day < data.today ? 'tag' : 'morgen';
    var lv = tgLeave(data, day), R = data.routines || {};
    var mEnd = lv ? lv.at : (R.wake || 420) + 120;
    if (now < mEnd && !left) return 'morgen';
    return now < tgEveningFrom(data, day) ? 'tag' : 'abend';
  }
  function tgRain(dm) { return !!(dm.weather && dm.weather.icon === 'rain'); }
  function tgWhy(ev) { return 'für ' + ev.title + (ev.allDay ? '' : ' um ' + tgClock(ev.start)); }
  /* Listen eines Tags: Grundliste plus das, was Termine, Training und Wetter verlangen */
  function tgMorningLists(data, day) {
    var R = data.routines || {}, A = R.auto || {}, dm = data.days[day] || {}, evs = tgTimed(data, day), rain = tgRain(dm);
    var todo = (R.morning || []).filter(function (x) { return !x.when || (x.when === 'fr' && dm.d === 'Fr') || (x.when === 'rain' && rain); })
      .map(function (x) { return assign({}, x, { why: x.when === 'fr' ? 'freitags' : (x.when === 'rain' ? 'es soll regnen' : x.why) }); });
    var pack = (R.pack || []).map(function (x) { return assign({}, x); }), seen = {};
    pack.forEach(function (x) { seen[x.text.toLowerCase()] = 1; });
    function add(id, text, why, from) { var k = text.toLowerCase(); if (seen[k]) return; seen[k] = 1; pack.push({ id: id, text: text, why: why, from: from, auto: true }); }
    var work = evs.filter(function (e) { return e.kind === 'arbeit' && !e.online; })[0];
    if (A.work !== false && work) add('d-laptop', 'Laptop & Ladekabel', tgWhy(work), work.id);
    var tr = evs.filter(function (e) { return e.kind === 'training' && e.start > 11 * 60; })[0];
    if (A.training !== false && tr) add('d-sport', 'Sportsachen', tgWhy(tr), tr.id);
    if (A.bring !== false) evs.forEach(function (e) { (e.bring || []).forEach(function (b, i) { add('d-' + e.id + '-' + i, b, tgWhy(e), e.id); }); });
    if (A.rain !== false && rain) add('d-rain', 'Regenjacke', dm.weather.text, null);
    return [{ key: 'todo', title: 'Erledigen', items: todo }, { key: 'pack', title: 'Einpacken', items: pack }];
  }
  function tgEveningLists(data, day) {
    var R = data.routines || {}, next = day + 1, prep = (R.prep || []).map(function (x) { return assign({}, x); }), seen = {};
    prep.forEach(function (x) { seen[x.text.toLowerCase()] = 1; });
    function add(id, text, why, from) { var k = text.toLowerCase(); if (seen[k]) return; seen[k] = 1; prep.unshift({ id: id, text: text, why: why, from: from, auto: true }); }
    if (data.days[next]) tgEvents(data, next).slice().reverse().forEach(function (e) {
      if (e.prep) add('x-' + e.id, e.prep, tgWhy(e), e.id);
      else (e.bring || []).forEach(function (b, i) { add('y-' + e.id + '-' + i, b + ' bereitlegen', tgWhy(e), e.id); });
      if (e.kind === 'training' && !e.prep && e.start < 11 * 60) add('z-' + e.id, 'Laufsachen rauslegen', tgWhy(e), e.id);
    });
    return [{ key: 'todo', title: 'Vor dem Schlafen', items: (R.evening || []).map(function (x) { return assign({}, x); }) }, { key: 'prep', title: data.days[next] ? 'Für ' + data.days[next].short + ' richten' : 'Für morgen richten', items: prep }];
  }
  /* abgehakt? Eigene Haken gehen vor, sonst das Protokoll des Tages bis zur Uhrzeit; vergangene Tage sind erledigt */
  function tgIsDone(data, day, id, now, over) {
    var k = day + ':' + id;
    if (over && over[k] != null) return over[k];
    if (day < data.today) return true;
    if (day > data.today) return false;
    var t = ((data.log || {})[day] || {})[id];
    return t != null && t <= now;
  }
  function tgCount(groups, isDone) { var n = 0, d = 0; groups.forEach(function (g) { g.items.forEach(function (x) { n++; if (isDone(x.id)) d++; }); }); return { n: n, d: d }; }

  /* ========== Tag: Bausteine ========== */
  /* FLIP: Zeilen gleiten an ihren neuen Platz, wenn sich die Reihenfolge ändert */
  function useFlip(ref, dep) {
    var tops = useRef({});
    useLayoutEffect(function () {
      var el = ref.current; if (!el) return;
      var next = {}, items = el.querySelectorAll('[data-flip]');
      Array.prototype.forEach.call(items, function (c) {
        var k = c.getAttribute('data-flip'), t = c.offsetTop; next[k] = t;
        var o = tops.current[k];
        if (o != null && o !== t && !prefersReduced() && c.animate) c.animate([{ transform: 'translateY(' + (o - t) + 'px)' }, { transform: 'none' }], { duration: 460, easing: 'cubic-bezier(.32,.72,0,1)' });
        else if (o == null && Object.keys(tops.current).length && !prefersReduced() && c.animate) c.animate([{ opacity: 0, transform: 'translateY(8px) scale(.98)' }, { opacity: 1, transform: 'none' }], { duration: 420, easing: 'cubic-bezier(.22,1,.36,1)' });
      });
      tops.current = next;
    }, [dep]);
  }
  /* Inhalt tauscht: das Alte gleitet weg, das Neue kommt aus der Richtung, die Höhe gleitet mit */
  function TgSwap(p) {
    var last = useRef(null), out = useState(null), seq = useRef(0), box = useRef(null), inEl = useRef(null), outEl = useRef(null);
    var cur = { k: p.k, node: p.children };
    if (last.current && last.current.k !== p.k) {
      var prev = last.current; last.current = cur;
      if (!prefersReduced()) { seq.current += 1; out[1]({ k: prev.k, node: prev.node, dir: p.dir || 1, seq: seq.current }); }
    } else last.current = cur;
    var o = out[0];
    useLayoutEffect(function () {
      if (!o) return undefined;
      var B = box.current, A = inEl.current, O = outEl.current;
      if (!A || !O || !B) { out[1](null); return undefined; }
      var d = o.dir, h0 = O.offsetHeight, h1 = A.offsetHeight, anims = [], dx = p.dx == null ? 30 : p.dx;
      if (h0 !== h1) anims.push(B.animate([{ height: h0 + 'px' }, { height: h1 + 'px' }], { duration: 520, easing: 'cubic-bezier(.32,.72,0,1)' }));
      anims.push(O.animate([{ opacity: 1, transform: 'none' }, { opacity: 0, transform: 'translateX(' + (-dx * d) + 'px)' }], { duration: 240, easing: 'ease-in', fill: 'forwards' }));
      anims.push(A.animate([{ opacity: 0, transform: 'translateX(' + (dx * d) + 'px)' }, { opacity: 1, transform: 'none' }], { duration: 480, delay: 110, easing: 'cubic-bezier(.22,1,.36,1)', fill: 'backwards' }));
      var my = o.seq, t = setTimeout(function () { if (seq.current === my) out[1](null); }, 620);
      return function () { clearTimeout(t); anims.forEach(function (a) { try { a.cancel(); } catch (e) { } }); };
    }, [o && o.seq]);
    return h('div', { ref: box, className: cx('ng-tg-swap', o && 'is-moving', p.className) },
      o ? h('div', { key: 'o' + o.k, ref: outEl, className: 'ng-tg-swap-out', 'aria-hidden': 'true' }, o.node) : null,
      h('div', { key: 'i' + p.k, ref: inEl, className: 'ng-tg-swap-in' }, p.children));
  }
  /* Abhaken: Kreis füllt sich in Jade, Haken zeichnet sich, der Text tritt zurück */
  function TgCheck(p) {
    return h('button', { type: 'button', role: 'checkbox', 'aria-checked': p.done ? 'true' : 'false', 'data-flip': p.flip, className: cx('ng-tg-check', p.done && 'is-done', p.className), onClick: function (e) { if (p.onToggle) p.onToggle(!p.done, e.currentTarget); } },
      h('span', { className: 'ng-tg-box', 'aria-hidden': 'true' }, h('svg', { viewBox: '0 0 24 24', width: 16, height: 16 }, h('path', { d: 'M6 12.5l4 4 8-9', pathLength: 1, fill: 'none', stroke: 'currentColor', strokeWidth: 2.6, strokeLinecap: 'round', strokeLinejoin: 'round' }))),
      h('span', { className: 'ng-wrow-text' },
        h('span', { className: 'ng-tg-check-text' }, p.text),
        p.why ? h('span', { className: cx('meta ng-tg-why', p.auto && 'is-auto') }, p.auto ? h(Icon, { name: 'bolt', size: 11, strokeWidth: 2.2 }) : null, p.why) : null),
      p.right || null);
  }
  /* Gruppen von Haken; Erledigtes rutscht nach unten */
  function TgChecklist(p) {
    var ref = useRef(null), groups = p.groups || [], sig = groups.map(function (g) { return g.items.map(function (x) { return x.id + (p.isDone(x.id) ? 1 : 0); }).join(); }).join('|');
    useFlip(ref, sig);
    return h('div', { ref: ref, className: 'ng-tg-lists' }, groups.map(function (g) {
      if (!g.items.length) return null;
      var open = g.items.filter(function (x) { return !p.isDone(x.id); }), done = g.items.filter(function (x) { return p.isDone(x.id); });
      return h('div', { key: g.key, className: 'ng-tg-group', role: 'group', 'aria-label': g.title },
        h('div', { className: 'ng-tg-group-head' }, h('span', { className: 'meta ng-soft' }, g.title), h('span', { className: 'meta ng-muted ng-num' }, done.length + ' / ' + g.items.length)),
        open.concat(done).map(function (x) { return h(TgCheck, { key: x.id, flip: x.id, text: x.text, why: x.why, auto: x.auto, done: p.isDone(x.id), onToggle: function (v, el) { p.onToggle(x.id, v, el); } }); }));
    }));
  }
  /* Fortschritt einer Routine: Leiste, Zahl, fertig in Jade */
  function TgProgress(p) {
    var full = p.total > 0 && p.done >= p.total, q = p.total ? p.done / p.total : 0, ready = useReady(150);
    return h('div', { className: cx('ng-tg-prog', full && 'is-full'), role: 'progressbar', 'aria-valuemin': 0, 'aria-valuemax': p.total, 'aria-valuenow': p.done, 'aria-label': p.label || 'Fortschritt' },
      h('div', { className: 'ng-tg-prog-row' },
        h('span', { className: 'callout ng-tg-prog-word' }, h('span', { key: full ? 'f' : 'o', className: 'ng-tg-fadein' }, full ? p.doneText || 'Alles erledigt' : nb(p.done + ' von ' + p.total + ' erledigt'))),
        p.right || null),
      h('div', { className: 'ng-tg-prog-track' }, h('span', { style: { transform: 'scaleX(' + (ready ? q : 0) + ')' } })));
  }
  /* Zwei Wochen als Leiste: Datum, Punkte je Termin */
  function TgDayStrip(p) {
    var ref = useRef(null);
    /* immer eine ganze Woche im Bild: die des gewählten Tags */
    function weekLeft(el) { var k = Math.floor((p.value || 0) / 7) * 7, c = el.children[k]; return c ? Math.max(0, c.offsetLeft - 16) : 0; }
    useEffect(function () { var el = ref.current; if (el) el.scrollLeft = weekLeft(el); }, []);
    useEffect(function () { var el = ref.current; if (!el) return; var x = weekLeft(el); if (Math.abs(el.scrollLeft - x) > 4) el.scrollTo({ left: x, behavior: prefersReduced() ? 'auto' : 'smooth' }); }, [p.value]);
    return h('div', { ref: ref, className: 'ng-tg-strip', role: 'tablist', 'aria-label': 'Tag wählen' }, (p.days || []).map(function (d, i) {
      var n = p.counts ? p.counts[i] || 0 : 0, sel = i === p.value;
      return h('button', { key: i, type: 'button', role: 'tab', 'aria-selected': sel ? 'true' : 'false', 'aria-label': d.label + (n ? ', ' + n + (n === 1 ? ' Termin' : ' Termine') : ''), className: cx('ng-tg-day', sel && 'is-sel', i === p.today && 'is-today', i < p.today && 'is-past', i === 7 && 'is-week'), onClick: function () { if (p.onPick) p.onPick(i); } },
        h('span', { className: 'meta' }, d.d), h('span', { className: 'ng-tg-day-num ng-num' }, d.date),
        h('span', { className: 'ng-tg-day-dots', 'aria-hidden': 'true' }, Array.apply(null, Array(Math.min(3, n))).map(function (_, k) { return h('i', { key: k }); })));
    }));
  }
  var TG_KIND = { arbeit: { label: 'Arbeit' }, privat: { label: 'Privat' }, training: { label: 'Training' } };
  /* Tagesablauf: Zeit, Linie, Termin; jetzt als goldene Linie, Losgehen als eigene Zeile */
  function TgTimeline(p) {
    var ref = useRef(null), evs = p.events || [], now = p.now, today = p.isToday, all = evs.filter(function (e) { return e.allDay; }), timed = evs.filter(function (e) { return !e.allDay; });
    var rows = [], placed = !today, go = today ? timed.filter(function (e) { return e.start > now && e.travel && !e.online; })[0] : null;
    timed.forEach(function (e) {
      var past = today && e.end <= now, cur = today && e.start <= now && now < e.end;
      if (!placed && e.start > now) {
        placed = true; rows.push({ type: 'now' });
      }
      if (go && go.id === e.id) {
        var lv = e.start - e.travel - (p.buffer || 0);
        rows.push({ type: 'leave', id: e.id, at: lv, late: now >= lv, ev: e });
      }
      rows.push({ type: 'ev', ev: e, past: past, cur: cur });
    });
    if (!placed) rows.push({ type: 'now' });
    useFlip(ref, rows.map(function (r) { return r.type + (r.ev ? r.ev.id : '') + (r.past ? 'p' : ''); }).join() + now);
    var next = today ? timed.filter(function (e) { return e.start > now; })[0] : null;
    return h('div', { ref: ref, className: 'ng-tg-tl' },
      all.map(function (e) { return h('button', { key: e.id, type: 'button', className: 'ng-tg-allday', 'data-flip': 'a' + e.id, onClick: function (ev) { if (p.onOpen) p.onOpen(e, ev.currentTarget); } }, h('span', { className: 'meta ng-muted' }, 'Ganztägig'), h('span', { className: 'ng-vital-label' }, h('span', { 'data-zoom': 'ev-' + e.id, 'data-zoom-mode': 'text' }, e.title))); }),
      !timed.length ? h('p', { className: 'ng-body ng-soft ng-tg-free' }, 'Keine Termine. Der Tag gehört dir.') : null,
      rows.map(function (r, i) {
        if (r.type === 'now') return h('div', { key: 'now', 'data-flip': 'now', className: 'ng-tg-now', role: 'presentation' }, h('span', { className: 'meta ng-num' }, tgClock(now)), h('i'));
        if (r.type === 'leave') return h('div', { key: 'l' + r.id, 'data-flip': 'l' + r.id, className: cx('ng-tg-leave', r.late && 'is-late') },
          h(Icon, { name: 'route', size: 14, strokeWidth: 2 }), h('span', { className: 'meta ng-num' }, nb((r.late ? 'Jetzt losgehen' : 'Losgehen ' + tgClock(r.at)) + ' · ' + r.ev.travel + ' min Weg')));
        var e = r.ev, isNext = next && next.id === e.id;
        return h('button', { key: e.id, type: 'button', 'data-flip': e.id, className: cx('ng-tg-ev', 'is-' + e.kind, r.past && 'is-past', r.cur && 'is-now', isNext && 'is-next'), onClick: function (ev) { if (p.onOpen) p.onOpen(e, ev.currentTarget); } },
          h('span', { className: 'ng-tg-ev-time ng-num' }, h('span', null, tgClock(e.start)), h('span', { className: 'meta ng-muted' }, tgClock(e.end))),
          h('span', { className: 'ng-tg-ev-rail', 'aria-hidden': 'true' }, h('i'), r.cur ? h('b', { style: { transform: 'scaleY(' + Math.min(1, (now - e.start) / Math.max(1, e.end - e.start)) + ')' } }) : null),
          h('span', { className: 'ng-wrow-text' },
            h('span', { className: 'ng-wrow-title' }, h('span', { 'data-zoom': 'ev-' + e.id, 'data-zoom-mode': 'text' }, nb(e.title))),
            h('span', { className: 'meta ng-muted ng-tg-ev-sub' }, e.online ? h(Icon, { name: 'video', size: 12, strokeWidth: 2 }) : null, e.place || TG_KIND[e.kind].label)),
          r.cur ? h('span', { className: 'ng-tchip callout is-jade ng-tg-ev-tag' }, 'läuft') : (isNext ? h('span', { className: 'meta ng-num ng-tg-ev-in' }, tgIn(e.start - now)) : null));
      }));
  }
  /* ========== Tag: Tab (geführt) ==========
     Der Tab führt durch die Tageszeit, die gerade dran ist. Oben der Tagesbogen mit der einen Zeit,
     die jetzt zählt; darunter die Schritte dieser Phase, einer nach dem anderen. Nur, was jetzt dran ist. */
  var TG_PHASES = [{ value: 'morgen', label: 'Morgens', tone: 'dawn', icon: 'sunrise' }, { value: 'tag', label: 'Tagsüber', tone: 'gold', icon: 'sun' }, { value: 'abend', label: 'Abends', tone: 'moon', icon: 'moon' }];
  function tgPhaseIdx(v) { for (var i = 0; i < TG_PHASES.length; i++) if (TG_PHASES[i].value === v) return i; return 1; }
  var TG_GREET = { morgen: 'Guten Morgen', tag: 'Dein Tag', abend: 'Guten Abend' };

  /* Die große Zeit einer Phase mit zwei kleinen Zeilen daneben (Termin-Seite) */
  function TgBig(p) {
    return h('div', { className: 'ng-tg-big' },
      h('span', { className: cx('numeral-l ng-num ng-tg-big-num', p.tone && 'is-' + p.tone), 'data-zoom': p.zoom || undefined, 'data-zoom-mode': p.zoom ? 'text' : undefined }, p.value),
      h('span', { className: 'ng-tg-big-label' }, h('span', { className: 'ng-unit' }, p.label), p.sub ? h('span', { className: cx('callout', p.subTone ? 'ng-tg-t-' + p.subTone : 'ng-soft') }, p.sub) : null));
  }
  function TgWeather(p) {
    var w = p.weather; if (!w) return null;
    return h('span', { className: cx('meta ng-soft ng-tg-weather ng-num', p.className) }, h(Icon, { name: w.icon, size: 15, strokeWidth: 2 }), nb(w.temp + ' °C · ' + w.text));
  }

  /* ---------- Tagesring: wie das Zifferblatt auf „Heute“. 270° vom Aufstehen bis ins Bett,
     die Striche leuchten bis jetzt im Ton der Tageszeit, Termine sitzen als Punkte auf dem Ring ---------- */
  var TG_STARS = [[30, 22, 2], [44, 14, 1.4], [58, 20, 2.2], [70, 30, 1.4], [36, 34, 1.2], [64, 12, 1.6]];
  function TgDayDial(p) {
    var d = p.data, R = d.routines || {}, a0 = R.wake || 420, a1 = R.bed || 1380, span = Math.max(60, a1 - a0), now = p.now;
    var u = function (m) { return Math.max(0, Math.min(1, (m - a0) / span)); };
    var lv = tgLeave(d, d.today), b1 = u(lv ? lv.at : a0 + 120), b2 = u(tgEveningFrom(d, d.today));
    var tone = p.phase === 'morgen' ? 'dawn' : (p.phase === 'abend' ? 'moon' : 'gold');
    var evs = tgTimed(d, d.today), nextEv = evs.filter(function (e) { return e.end > now; })[0];
    var pts = evs.map(function (e) { return { at: u(e.start), state: e.end <= now ? 'past' : (nextEv && nextEv.id === e.id ? 'next' : 'up'), tone: e.kind === 'training' ? 'copper' : null, title: tgClock(e.start) + ' ' + e.title }; });
    var hero = p.hero || {};
    return h(TabDial, { tone: tone, fill: p.night ? 1 : u(now), tickTone: function (q) { return q < b1 ? 'dawn' : (q < b2 ? 'gold' : 'moon'); }, markTone: tone,
      points: pts, labels: [{ at: -.075, r: 112, text: tgClock(a0), className: 'is-end' }, { at: 1.075, r: 112, text: tgClock(a1), className: 'is-end' }],
      label: hero.label, labelTone: tone, value: hero.value, numSize: String(hero.value || '').length >= 5 ? 76 : 96, sub: hero.sub, subTone: hero.subTone,
      overlay: p.night ? h('span', { className: 'ng-tg-dialstars', 'aria-hidden': 'true' }, TG_STARS.map(function (s, i) { return h('i', { key: i, style: { left: s[0] + '%', top: s[1] + '%', width: s[2] * 2, height: s[2] * 2, '--i': i } }); })) : null,
      ariaLabel: (hero.label || '') + ' ' + (hero.value || '') + (hero.sub ? ', ' + hero.sub : '') + '. ' + evs.length + ' Termine heute.' });
  }

  /* ---------- Schritte: eine Linie mit Knoten, offen ist immer nur der Schritt, der dran ist ---------- */
  function TgSteps(p) {
    var steps = p.steps || [];
    return h('ol', { className: cx('ng-tg-steps', p.className), 'aria-label': p.label },
      steps.map(function (s, i) {
        var open = s.key === p.focus, st = s.state || 'open', cur = s.key === p.current;
        return h('li', { key: s.key, 'aria-current': cur ? 'step' : undefined, className: cx('ng-tg-step', st !== 'open' && 'is-' + st, open && 'is-open', cur && 'is-cur', p.flash === s.key && 'is-flash', s.tone && 'is-' + s.tone) },
          h('button', { type: 'button', className: 'ng-tg-step-head', 'aria-expanded': open ? 'true' : 'false', onClick: function () { if (p.onFocus) p.onFocus(open ? '-' : s.key); } },
            h('span', { className: 'ng-tg-node', 'aria-hidden': 'true' },
              h('svg', { viewBox: '0 0 24 24', width: 14, height: 14, className: 'ng-tg-node-check' }, h('path', { d: 'M6 12.5l4 4 8-9', pathLength: 1, fill: 'none', stroke: 'currentColor', strokeWidth: 2.8, strokeLinecap: 'round', strokeLinejoin: 'round' })),
              h('span', { className: 'ng-tg-node-mark' }, s.icon ? h(Icon, { name: s.icon, size: 13, strokeWidth: 2.2 }) : h('span', { className: 'ng-num' }, i + 1))),
            h('span', { className: 'ng-tg-step-text' },
              h('span', { className: 'ng-tg-step-title' }, s.zoom ? h('span', { 'data-zoom': s.zoom, 'data-zoom-mode': 'text' }, nb(s.title)) : nb(s.title)),
              s.sub ? h('span', { className: 'meta ng-muted ng-num ng-tg-step-sub' }, s.sub) : null),
            s.tag ? h('span', { className: 'ng-tchip callout is-jade ng-tg-step-tag' }, s.tag) : null,
            s.meta != null ? h('span', { className: cx('meta ng-num ng-tg-step-meta', s.metaTone && 'ng-tg-t-' + s.metaTone) }, s.meta) : null),
          h('div', { className: 'ng-tg-step-body', inert: open ? undefined : '' }, h('div', { className: 'ng-tg-step-inner' }, s.body)));
      }));
  }
  /* Liste eines Schritts: offene oben, erledigte rutschen nach unten */
  function TgStepList(p) {
    var ref = useRef(null), items = p.items || [], open = items.filter(function (x) { return !p.isDone(x.id); }), done = items.filter(function (x) { return p.isDone(x.id); });
    useFlip(ref, items.map(function (x) { return x.id + (p.isDone(x.id) ? 1 : 0); }).join());
    return h('div', { ref: ref, className: 'ng-tg-group ng-tg-steplist' },
      open.concat(done).map(function (x) { return h(TgCheck, { key: x.id, flip: x.id, text: x.text, why: x.why, auto: x.auto, done: p.isDone(x.id), onToggle: function (v, el) { p.onToggle(x.id, v, el); } }); }),
      p.onSkip && open.length ? h('button', { type: 'button', className: 'ng-textbtn callout is-quiet ng-tg-skip', onClick: p.onSkip }, p.skipLabel || 'Weiter, Rest später') : null);
  }
  function tgCnt(items, isDone) { var k = 0; items.forEach(function (x) { if (isDone(x.id)) k++; }); return { n: items.length, d: k }; }
  /* Fokus: was dran ist, außer man hat selbst einen Schritt geöffnet ('-' = alle zu) */
  function useStepFocus(auto) {
    var pk = useState(null), last = useRef(auto);
    useEffect(function () { if (last.current !== auto) { last.current = auto; pk[1](null); } }, [auto]);
    var focus = pk[0] == null ? auto : (pk[0] === '-' ? null : pk[0]);
    return [focus, function (k) { pk[1](k === auto ? null : k); vibrate(5); }];
  }

  /* ---------- Morgens: Erledigen, Einpacken, Losgehen ---------- */
  function TgMorningFlow(p) {
    var d = p.data, day = d.today, lv = tgLeave(d, day), R = d.routines || {}, gs = tgMorningLists(d, day), mk = p.marks || {};
    var todo = gs[0].items, pack = gs[1].items, c1 = tgCnt(todo, p.isDone), c2 = tgCnt(pack, p.isDone);
    var s1 = c1.d >= c1.n ? 'done' : (mk['m:todo'] ? 'skip' : 'open'), s2 = c2.d >= c2.n ? 'done' : (mk['m:pack'] ? 'skip' : 'open');
    var s3 = p.left ? 'done' : 'open', auto = s1 === 'open' ? 'todo' : (s2 === 'open' ? 'pack' : 'go');
    var F = useStepFocus(auto);
    var openN = (c1.n - c1.d) + (c2.n - c2.d), late = lv && p.now >= lv.at - 5;
    var first = tgTimed(d, day)[0];
    var steps = [
      { key: 'todo', title: 'Erledigen', state: s1, meta: c1.d + '/' + c1.n, sub: s1 === 'skip' ? (c1.n - c1.d) + ' offen, später' : null,
        body: h(TgStepList, { items: todo, isDone: p.isDone, onToggle: p.onToggle, onSkip: function () { p.onMark('m:todo'); } }) },
      { key: 'pack', title: 'Einpacken', state: s2, meta: c2.d + '/' + c2.n, sub: s2 === 'skip' ? (c2.n - c2.d) + ' offen, später' : null,
        body: h(TgStepList, { items: pack, isDone: p.isDone, onToggle: p.onToggle, onSkip: function () { p.onMark('m:pack'); } }) },
      { key: 'go', title: lv ? 'Losgehen' : 'In den Tag', icon: lv ? 'route' : 'sun', state: s3, meta: lv ? tgClock(lv.at) : null, metaTone: late ? 'copper' : null,
        body: h('div', { className: 'ng-tg-go' },
          h('p', { className: 'ng-body ng-num ng-tg-go-lead' }, nb(lv ? 'Um ' + tgClock(lv.ev.start) + ' ' + lv.ev.title + ' · ' + lv.ev.place + ', ' + lv.ev.travel + ' min Weg.' : (first ? 'Erster Termin um ' + tgClock(first.start) + ': ' + first.title + '. Kein Weg nötig.' : 'Kein Termin außer Haus. Kein Grund zur Eile.'))),
          openN ? h('p', { className: 'meta ng-tg-t-copper ng-tg-go-open' }, nb(openN === 1 ? 'Eine Sache ist noch offen.' : openN + ' Dinge sind noch offen.')) : h('p', { className: 'meta ng-tg-t-jade ng-tg-go-open' }, h(Icon, { name: 'check', size: 13, strokeWidth: 2.6 }), 'Alles erledigt und eingepackt'),
          !p.left ? h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: function (e) { p.onLeave(openN, e.currentTarget); } }, h(Icon, { name: lv ? 'arrow' : 'sun', size: 18, strokeWidth: 2.4 }), lv ? 'Losgehen' : 'Tag beginnen') : null) }
    ];
    return h(TgSteps, { label: 'Morgens', steps: steps, focus: F[0], current: auto, onFocus: F[1], flash: p.flash });
  }

  /* ---------- Tagsüber: die Termine als Schritte, der nächste offen ---------- */
  function tgAct(e, p) {
    if (e.kind === 'training') return { label: 'Training öffnen', icon: 'run', fn: p.onTraining };
    if (e.online) return { label: 'Beitreten', icon: 'video', fn: function () { p.onAction('join', e); } };
    return { label: 'Route starten', icon: 'route', fn: function () { p.onAction('route', e); } };
  }
  function TgDayFlow(p) {
    var d = p.data, day = d.today, evs = tgTimed(d, day), now = p.now, buf = (d.routines || {}).buffer || 0;
    var cur = evs.filter(function (e) { return e.start <= now && now < e.end; })[0], nx = evs.filter(function (e) { return e.start > now; })[0];
    var focusEv = cur || nx, auto = focusEv ? focusEv.id : 'free';
    var F = useStepFocus(auto);
    var packItems = tgMorningLists(d, day)[1].items;
    function packed(txt) { var m = packItems.filter(function (x) { return x.text === txt; })[0]; return m ? p.isDone(m.id) : false; }
    var steps = evs.map(function (e) {
      var past = e.end <= now, running = e.start <= now && now < e.end, lv = e.travel && !e.online ? e.start - e.travel - buf : null;
      var gone = lv != null && p.left != null && p.left >= lv - 60 && p.left < e.start, late = lv != null && !gone && !running && !past && now >= lv;
      var bring = (e.bring || []).concat(e.kind === 'training' ? ['Sportsachen'] : []).filter(function (x, i, a) { return a.indexOf(x) === i; });
      var act = tgAct(e, p);
      var body = past ? h('div', { className: 'ng-tg-evbody' },
        h('p', { className: 'meta ng-muted ng-num' }, nb(tgClock(e.start) + '–' + tgClock(e.end) + ' · ' + (e.place || ''))),
        h('button', { type: 'button', className: 'ng-textbtn callout is-quiet', onClick: function (ev) { p.onOpenEvent(e, ev.currentTarget.closest('li')); } }, 'Details')) :
        h('div', { className: 'ng-tg-evbody' },
          h('p', { className: 'ng-body ng-soft ng-num' }, nb(tgClock(e.start) + '–' + tgClock(e.end) + ' · ' + (e.online ? e.place + ', Link im Termin' : (e.place || '') + (e.travel ? ', ' + e.travel + ' min Weg' : '')))),
          running ? h('div', { className: 'ng-tg-runbar', role: 'progressbar', 'aria-valuemin': 0, 'aria-valuemax': 100, 'aria-valuenow': Math.round((now - e.start) / (e.end - e.start) * 100), 'aria-label': 'Verlauf' }, h('span', { style: { transform: 'scaleX(' + Math.min(1, (now - e.start) / Math.max(1, e.end - e.start)) + ')' } })) : null,
          lv != null && !running ? h('p', { className: cx('callout ng-tg-leaverow ng-num', gone ? 'ng-tg-t-jade' : (late ? 'ng-tg-t-copper' : 'ng-soft')) }, h(Icon, { name: gone ? 'check' : 'route', size: 15, strokeWidth: 2.1 }), nb(gone ? 'Unterwegs seit ' + tgClock(p.left) : late ? (now > e.start - e.travel ? 'Jetzt los, es wird knapp' : 'Jetzt losgehen, dann bist du pünktlich') : 'Losgehen ' + tgClock(lv) + ' · ' + tgIn(lv - now))) : null,
          bring.length ? h('div', { className: 'ng-tg-bring' }, bring.map(function (b) { var ok = packed(b); return h('span', { key: b, className: cx('ng-tchip callout', ok ? 'is-jade' : 'is-muted') }, h(Icon, { name: ok ? 'check' : 'bag', size: 14, strokeWidth: 2.2 }), ok ? b + ' eingepackt' : b); })) : null,
          running ? (function () {
            var after = evs.filter(function (x) { return x.start >= e.end; })[0], alv = after && after.travel && !after.online ? after.start - after.travel - buf : null;
            return h('p', { className: 'meta ng-soft ng-num' }, nb(after ? 'Danach ' + tgClock(after.start) + ' ' + after.title + (alv != null ? ' · losgehen ' + tgClock(alv) : '') : 'Danach frei'));
          })() : null,
          h('div', { className: 'ng-tg-evacts' },
            running ? null : h('button', { type: 'button', className: 'ng-goldbtn', onClick: act.fn }, h(Icon, { name: act.icon, size: 17, strokeWidth: 2.2 }), act.label),
            h('button', { type: 'button', className: cx('ng-textbtn callout is-quiet', running && 'ng-tg-evdetails'), onClick: function (ev) { p.onOpenEvent(e, ev.currentTarget.closest('li')); } }, 'Details')));
      return { key: e.id, title: e.title, zoom: 'ev-' + e.id, state: past ? 'done' : 'open', tone: e.kind === 'training' ? 'copper' : null,
        meta: running ? null : (past ? tgClock(e.start) : (e.id === (nx && nx.id) ? tgIn(e.start - now) : tgClock(e.start))), metaTone: late ? 'copper' : null,
        tag: running ? 'läuft' : null, sub: past ? null : tgClock(e.start) + (e.place ? ' · ' + e.place : ''), body: body };
    });
    var eve = tgEveningFrom(d, day);
    steps.push({ key: 'free', title: 'Feierabend', icon: 'moon', state: 'open', meta: tgClock(eve), sub: 'Danach Abendroutine', body: h('p', { className: 'ng-body ng-soft' }, nb(nx || cur ? 'Danach ist der Tag frei.' : 'Keine Termine mehr. Der Rest des Tages gehört dir.')) });
    var all = tgEvents(d, day).filter(function (e) { return e.allDay; });
    return h(React.Fragment, null,
      all.length ? h('div', { className: 'ng-tg-allrow' }, all.map(function (e) { return h('button', { key: e.id, type: 'button', className: 'ng-tchip callout', onClick: function (ev) { p.onOpenEvent(e, ev.currentTarget); } }, h(Icon, { name: 'star', size: 13 }), e.title); })) : null,
      h(TgSteps, { label: 'Termine heute', steps: steps, focus: F[0], current: auto, onFocus: F[1] }));
  }

  /* ---------- Abends: Tag abschließen, richten, runterkommen, schlafen ---------- */
  function TgDayDone(p) {
    var d = p.data, day = d.today, evs = tgTimed(d, day).filter(function (e) { return e.end <= p.now; }), tr = evs.filter(function (e) { return e.kind === 'training'; });
    var tasks = (d.tasks || []).filter(function (t) { return !t.later; }), tDone = tasks.filter(function (t) { return p.isTaskDone(t.id); }).length, ready = useReady(160);
    var tiles = [[evs.length, evs.length === 1 ? 'Termin' : 'Termine', 'kalender'], [tr.length, tr.length ? tr[0].title.split(' ')[0] : 'Training', 'run'], [tDone, tDone === 1 ? 'Aufgabe' : 'Aufgaben', 'check']];
    var C = 2 * Math.PI * 21;
    return h('div', { className: cx('ng-tg-donerow', ready && 'is-ready'), role: 'list', 'aria-label': 'Heute geschafft' }, tiles.map(function (t, i) {
      return h('div', { key: i, role: 'listitem', className: cx('ng-tg-doneitem', !t[0] && 'is-zero'), style: { '--i': i } },
        h('span', { className: 'ng-tg-donering' },
          h('svg', { viewBox: '0 0 48 48', width: 48, height: 48, 'aria-hidden': 'true' }, h('circle', { cx: 24, cy: 24, r: 21, className: 'ng-tg-donering-track' }), h('circle', { cx: 24, cy: 24, r: 21, className: 'ng-tg-donering-arc', style: { strokeDasharray: C, strokeDashoffset: ready && t[0] ? 0 : C } })),
          h('span', { className: 'ng-num ng-tg-donering-n' }, t[0])),
        h('span', { className: 'meta ng-soft' }, t[1]));
    }));
  }
  function TgEveningFlow(p) {
    var d = p.data, day = d.today, R = d.routines || {}, mk = p.marks || {}, nextDay = d.days[day + 1], gs = tgEveningLists(d, day);
    var routine = gs[0].items, prep = gs[1].items, c2 = tgCnt(prep, p.isDone), c3 = tgCnt(routine, p.isDone);
    var openTasks = (d.tasks || []).filter(function (t) { return !t.later && !p.isTaskDone(t.id); });
    var alarm = p.alarm && p.alarm.at != null ? p.alarm.at : R.alarm, sleepH = (alarm + 1440 - R.bed) % 1440;
    var s1 = mk['a:close'] ? 'done' : 'open', s2 = c2.d >= c2.n ? 'done' : (mk['a:prep'] ? 'skip' : 'open'), s3 = c3.d >= c3.n ? 'done' : (mk['a:routine'] ? 'skip' : 'open'), s4 = p.alarm && p.alarm.set ? 'done' : 'open';
    var auto = s1 === 'open' ? 'close' : (s2 === 'open' ? 'prep' : (s3 === 'open' ? 'routine' : 'sleep'));
    var F = useStepFocus(auto);
    var tm = nextDay ? tgEvents(d, day + 1) : [], tmAll = tm.filter(function (e) { return e.allDay; }), tmFirst = tm.filter(function (e) { return !e.allDay; })[0];
    var steps = [
      { key: 'close', title: 'Tag abschließen', icon: 'star', state: s1, sub: s1 === 'done' ? 'Heute geschafft' : null,
        body: h('div', { className: 'ng-tg-close' },
          h(TgDayDone, { data: d, now: p.now, isTaskDone: p.isTaskDone }),
          openTasks.length ? h('div', { className: 'ng-tg-group' },
            h('span', { className: 'meta ng-soft' }, openTasks.length === 1 ? 'Noch offen' : 'Noch offen · ' + openTasks.length),
            openTasks.map(function (t) {
              return h('div', { key: t.id, className: 'ng-tg-openrow' },
                h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-tg-check-text' }, t.text), t.due != null ? h('span', { className: 'meta ng-muted ng-num' }, 'war bis ' + tgClock(t.due)) : null),
                h('button', { type: 'button', className: 'ng-tg-softbtn callout', onClick: function () { p.onTaskDone(t.id); } }, 'Erledigt'),
                h('button', { type: 'button', className: 'ng-tg-softbtn callout', onClick: function () { p.onTaskLater(t); } }, nextDay ? 'Auf ' + nextDay.d : 'Morgen'));
            })) : null,
          s1 !== 'done' ? h('button', { type: 'button', className: 'ng-tg-softbtn is-wide callout', onClick: function () { p.onMark('a:close'); } }, h(Icon, { name: 'check', size: 15, strokeWidth: 2.4 }), 'Tag abschließen') : null) },
      { key: 'prep', title: nextDay ? 'Für ' + nextDay.short + ' richten' : 'Für morgen richten', state: s2, meta: c2.d + '/' + c2.n,
        sub: s2 === 'skip' ? (c2.n - c2.d) + ' offen, später' : (tmFirst ? 'Morgen ' + tgClock(tmFirst.start) + ' ' + tmFirst.title : null),
        body: h('div', { className: 'ng-tg-prepbody' },
          nextDay ? h('div', { className: 'ng-tg-tomorrow-line' }, h(TgWeather, { weather: nextDay.weather }), tmAll.length ? h('span', { className: 'meta ng-soft' }, tmAll.map(function (e) { return e.title; }).join(', ')) : null) : null,
          h(TgStepList, { items: prep, isDone: p.isDone, onToggle: p.onToggle, onSkip: function () { p.onMark('a:prep'); } })) },
      { key: 'routine', title: 'Vor dem Schlafen', state: s3, meta: c3.d + '/' + c3.n, sub: s3 === 'skip' ? (c3.n - c3.d) + ' offen, später' : null,
        body: h(TgStepList, { items: routine, isDone: p.isDone, onToggle: p.onToggle, onSkip: function () { p.onMark('a:routine'); } }) },
      { key: 'sleep', title: s4 === 'done' ? 'Gute Nacht' : 'Schlafen gehen', icon: 'bed', state: s4, meta: tgClock(R.bed),
        body: h(TgSwap, { k: s4, dir: 1, dx: 0, className: 'ng-tg-alarmswap' },
          s4 === 'done' ? h('div', { className: 'ng-tg-alarm' },
            h('span', { className: 'ng-tg-alarm-icon' }, h(Icon, { name: 'alarm', size: 20 })),
            h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title ng-num' }, nb('Wecker ' + tgClock(alarm))), h('span', { className: 'meta ng-tg-t-jade' }, 'gestellt für ' + (nextDay ? nextDay.short : 'morgen'))),
            h(Stepper, { compact: true, label: 'Weckzeit', value: alarm, onStep: function (dir) { p.onAlarmStep(dir); } }, h('span', { className: 'ng-num ng-stepper-num' }, tgClock(alarm)))) :
            h('div', { className: 'ng-tg-go' },
              h('p', { className: 'ng-body ng-soft ng-num' }, nb('Ins Bett um ' + tgClock(R.bed) + ', Wecker ' + tgClock(alarm) + '. Das sind ' + tgDur(sleepH) + ' Schlaf.')),
              h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: p.onAlarm }, h(Icon, { name: 'alarm', size: 18, strokeWidth: 2.2 }), nb('Wecker stellen · ' + tgClock(alarm))))) }
    ];
    return h(TgSteps, { label: 'Abends', steps: steps, focus: F[0], current: auto, onFocus: F[1], flash: p.flash });
  }

  /* ---------- Aufgaben (tagsüber) ---------- */
  function TgTasks(p) {
    var ref = useRef(null), add = useState(false), txt = useState(''), inp = useRef(null), tasks = (p.tasks || []).filter(function (t) { return !t.later; });
    var open = tasks.filter(function (t) { return !p.isDone(t.id); }), done = tasks.filter(function (t) { return p.isDone(t.id); });
    useFlip(ref, tasks.map(function (t) { return t.id + (p.isDone(t.id) ? 1 : 0); }).join());
    useEffect(function () { if (add[0] && inp.current) inp.current.focus(); }, [add[0]]);
    function submit() { var v = txt[0].trim(); if (v) { p.onAdd(v); txt[1](''); } else add[1](false); }
    return h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Aufgaben' },
      h('div', { className: 'ng-trsec-head' }, h('h2', { className: 'section-title' }, 'Aufgaben'),
        h('span', { className: 'ng-tg-head-actions' }, h('span', { className: 'meta ng-muted ng-num' }, done.length + ' / ' + tasks.length),
          h('button', { type: 'button', className: 'ng-round ng-glass ng-tg-plus', 'aria-label': 'Aufgabe hinzufügen', 'aria-expanded': add[0] ? 'true' : 'false', onClick: function () { add[1](!add[0]); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.2, className: cx('ng-tg-plus-i', add[0] && 'is-x') })))),
      h('div', { className: 'ng-fold', style: { gridTemplateRows: add[0] ? '1fr' : '0fr' } }, h('div', { className: 'ng-fold-inner' },
        h('form', { className: 'ng-tg-addrow', onSubmit: function (e) { e.preventDefault(); submit(); } },
          h('input', { ref: inp, className: 'ng-input', placeholder: 'Was steht an?', value: txt[0], onChange: function (e) { txt[1](e.target.value); }, 'aria-label': 'Neue Aufgabe', tabIndex: add[0] ? 0 : -1 }),
          h('button', { type: 'submit', className: 'ng-textbtn callout', tabIndex: add[0] ? 0 : -1 }, 'Hinzufügen')))),
      h('div', { ref: ref, className: 'ng-tg-group' }, open.concat(done).map(function (t) {
        var soon = t.due != null && !p.isDone(t.id) && t.due - p.now <= 45;
        return h(TgCheck, { key: t.id, flip: t.id, text: t.text, done: p.isDone(t.id), why: t.due != null ? (soon ? (t.due > p.now ? 'bis ' + tgClock(t.due) + ' · ' + tgIn(t.due - p.now) : 'fällig seit ' + tgClock(t.due)) : 'bis ' + tgClock(t.due)) : null, className: soon ? 'is-soon' : '', onToggle: function (v) { p.onToggle(t.id, v); } });
      }), !tasks.length ? h('p', { className: 'meta ng-muted ng-tg-empty' }, 'Nichts offen.') : null));
  }

  /* Heute im Kalender (morgens): kurz, was der Tag bringt */
  function TgAgenda(p) {
    var d = p.data, evs = tgEvents(d, d.today);
    return h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Heute' },
      h('div', { className: 'ng-trsec-head' }, h('h2', { className: 'section-title' }, 'Heute'), h('span', { className: 'meta ng-muted ng-num' }, evs.length + (evs.length === 1 ? ' Termin' : ' Termine'))),
      h('div', { className: 'ng-tg-agenda' }, evs.map(function (e) {
        return h('button', { key: e.id, type: 'button', className: cx('ng-tg-agrow', 'is-' + e.kind), onClick: function (ev) { p.onOpenEvent(e, ev.currentTarget); } },
          h('span', { className: 'ng-num ng-tg-agrow-t' }, e.allDay ? 'ganzt.' : tgClock(e.start)), h('i', { 'aria-hidden': 'true' }),
          h('span', { className: 'ng-tg-agrow-title' }, h('span', { 'data-zoom': 'ev-' + e.id, 'data-zoom-mode': 'text' }, nb(e.title))));
      })));
  }

  /* Vorschau auf morgen (Kalender und Abend) */
  function TgTomorrow(p) {
    var d = p.data, i = p.day + 1, dm = d.days[i]; if (!dm) return null;
    var evs = tgEvents(d, i), timed = evs.filter(function (e) { return !e.allDay; }), all = evs.filter(function (e) { return e.allDay; }), prep = tgEveningLists(d, p.day)[1].items.length;
    return h('button', { type: 'button', className: 'ng-material ng-tg-card ng-tg-tomorrow ng-press', onClick: function () { if (p.onPick) p.onPick(i); } },
      h('div', { className: 'ng-trsec-head' }, h('h2', { className: 'section-title' }, dm.short), h(Icon, { name: 'chevron', size: 16 })),
      h(TgWeather, { weather: dm.weather }),
      h('span', { className: 'ng-body ng-num' }, nb((all.length ? all.map(function (e) { return e.title; }).join(', ') + '. ' : '') + (timed.length ? timed.length + (timed.length === 1 ? ' Termin, ' : ' Termine, der erste um ') + tgClock(timed[0].start) + '.' : 'Keine Termine.'))),
      h('span', { className: 'meta ng-soft ng-num' }, nb(prep + (prep === 1 ? ' Sache' : ' Dinge') + ' heute Abend zu richten')));
  }

  /* Was die große Zeit im Bogen sagt */
  function tgHero(p) {
    var d = p.data, day = d.today, now = p.now, R = d.routines || {}, buf = R.buffer || 0;
    if (p.phase === 'morgen') {
      var lv = tgLeave(d, day);
      if (!lv) return { value: tgClock(R.wake), label: 'aufstehen', sub: 'Kein Weg heute', lead: null };
      return { value: tgClock(lv.at), label: 'losgehen', sub: now < lv.at ? tgIn(lv.at - now) : 'jetzt', subTone: lv.at - now <= 10 ? 'copper' : 'dawn', lead: lv.ev.title + ' um ' + tgClock(lv.ev.start) };
    }
    if (p.phase === 'abend') {
      var alarm = p.alarm && p.alarm.at != null ? p.alarm.at : R.alarm, first = tgTimed(d, day + 1)[0];
      if (p.alarm && p.alarm.set) return { value: tgClock(alarm), label: 'Wecker', sub: 'Schlaf gut', subTone: 'moon', lead: first ? 'Morgen ' + tgClock(first.start) + ' ' + first.title : null };
      return { value: tgClock(R.bed), label: 'ins Bett', sub: now < R.bed ? tgIn(R.bed - now) : 'jetzt', subTone: R.bed - now <= 30 ? 'moon' : null, lead: 'Wecker ' + tgClock(alarm) + ' · ' + tgDur((alarm + 1440 - R.bed) % 1440) + ' Schlaf' };
    }
    var evs = tgTimed(d, day), cur = evs.filter(function (e) { return e.start <= now && now < e.end; })[0], nx = evs.filter(function (e) { return e.start > now; })[0];
    if (cur) return { value: tgClock(cur.end), label: 'läuft bis', sub: 'noch ' + tgDur(cur.end - now), subTone: 'jade', lead: cur.title };
    if (!nx) return { value: tgClock(tgEveningFrom(d, day)), label: 'Feierabend', sub: 'ab da frei', lead: null };
    var lvx = nx.travel && !nx.online ? nx.start - nx.travel - buf : null;
    if (lvx != null && p.left != null && p.left >= lvx - 60 && p.left < nx.start) return { value: tgClock(nx.start), label: 'unterwegs', sub: tgIn(nx.start - now), subTone: 'jade', lead: nx.title + ' · ' + (nx.place || '').split(' · ')[0] };
    if (lvx != null && now < lvx) return { value: tgClock(lvx), label: 'losgehen', sub: tgIn(lvx - now), subTone: lvx - now <= 10 ? 'copper' : null, lead: nx.title + ' um ' + tgClock(nx.start) };
    if (lvx != null) return { value: tgClock(nx.start), label: 'beginnt', sub: 'Jetzt losgehen', subTone: 'copper', lead: nx.title + ' · ' + nx.travel + ' min Weg' };
    return { value: tgClock(nx.start), label: nx.online ? 'beitreten' : 'beginnt', sub: tgIn(nx.start - now), lead: nx.title };
  }

  function DayTab(p) {
    var d = p.data, day = d.today, dm = d.days[day], phase = p.phase, ph = TG_PHASES[tgPhaseIdx(phase)];
    var prevPhase = useRef(phase), dirP = tgPhaseIdx(phase) >= tgPhaseIdx(prevPhase.current) ? 1 : -1;
    useEffect(function () { prevPhase.current = phase; });
    var night = phase === 'abend' && p.alarm && p.alarm.set;
    var hero = tgHero(p);
    var flow = phase === 'morgen' ? h(TgMorningFlow, p) : (phase === 'abend' ? h(TgEveningFlow, p) : h(TgDayFlow, p));
    var stepsTitle = phase === 'morgen' ? 'Bevor du losgehst' : (phase === 'abend' ? 'Bis zur Nacht' : 'Termine heute');
    var greet = night ? 'Gute Nacht' : TG_GREET[phase];
    return h('div', { className: 'ng-trtab ng-tg' },
      h('header', { className: 'ng-trtab-head ng-tg-head' },
        h('span', { className: 'meta ng-soft ng-num ng-tg-kicker' }, h('span', null, dm.label), h('span', { className: 'ng-tg-sep', 'aria-hidden': 'true' }, '·'),
          p.simulate ? h('button', { type: 'button', className: 'ng-tg-clock', 'aria-label': 'Uhrzeit ' + tgClock(p.now) + ', im Prototyp ändern', 'aria-expanded': p.simOpen ? 'true' : 'false', onClick: p.onSim }, tgClock(p.now)) : h('span', null, tgClock(p.now))),
        h('h1', { className: 'title-large ng-tg-greet' }, h('span', { key: greet, className: 'ng-tg-fadein' }, greet))),
      p.simOpen ? h('div', { className: 'ng-tg-simwrap' }, h('div', { className: 'ng-tg-sim ng-glass', role: 'menu', 'aria-label': 'Uhrzeit im Prototyp' },
        h('span', { className: 'meta ng-soft' }, 'Uhrzeit im Prototyp'),
        h('div', { className: 'ng-tg-sim-row' }, (d.sim || []).map(function (s) { return h('button', { key: s.t, type: 'button', role: 'menuitemradio', 'aria-checked': s.t === p.now ? 'true' : 'false', className: cx('ng-tg-sim-btn', s.t === p.now && 'is-on'), onClick: function () { p.onSimPick(s.t); } }, h('span', { className: 'ng-num' }, tgClock(s.t)), h('span', { className: 'meta' }, s.label)); })))) : null,
      h('section', { className: cx('ng-tg-ring', 'is-' + phase, p.glow && 'is-glow', night && 'is-night'), 'aria-label': ph.label },
        h(TgDayDial, { key: phase + (night ? 'n' : '') + (p.enter || 0), data: d, now: p.now, phase: phase, night: night, hero: hero }),
        hero.lead || dm.weather ? h('div', { className: 'ng-tg-ringrow' },
          hero.lead ? h('span', { key: hero.lead, className: 'ng-dialpill callout ng-num ng-tg-fadein' }, nb(hero.lead)) : null,
          phase !== 'abend' && dm.weather ? h('span', { className: 'ng-dialpill callout ng-num' }, h(Icon, { name: dm.weather.icon, size: 15, strokeWidth: 2 }), nb(dm.weather.temp + ' °C')) : null) : null),
      h(TgSwap, { k: phase, dir: dirP },
        h('section', { className: cx('ng-material ng-tg-card ng-tg-flow', 'is-' + phase), 'aria-label': stepsTitle },
          h('div', { className: 'ng-trsec-head' }, h('h2', { className: 'section-title' }, stepsTitle),
            phase === 'tag' ? h('button', { type: 'button', className: 'ng-round ng-glass ng-tg-plus', 'aria-label': 'Termin anlegen', onClick: function (e) { p.onNew('termin', e.currentTarget); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.2 })) : null),
          flow)),
      phase === 'morgen' ? h(TgAgenda, { data: d, onOpenEvent: p.onOpenEvent }) : null,
      phase === 'tag' ? h(TgTasks, { tasks: d.tasks, now: p.now, isDone: p.isTaskDone, onToggle: p.onTask, onAdd: p.onAddTask }) : null,
      h('div', { className: 'ng-material ng-nulinks ng-tg-links' },
        h('button', { type: 'button', className: 'ng-linkrow', onClick: function (e) { p.onCalendar(e.currentTarget); } }, h('span', { className: 'ng-vital-label' }, h('span', { 'data-zoom': 'cal', 'data-zoom-mode': 'text' }, 'Kalender')), h('span', { className: 'meta ng-muted' }, 'Termine verschieben'), h(Icon, { name: 'chevron', size: 16 })),
        h('button', { type: 'button', className: 'ng-linkrow', onClick: function (e) { p.onRoutines(e.currentTarget); } }, h('span', { className: 'ng-vital-label', 'data-zoom': 'routines', 'data-zoom-mode': 'text' }, 'Routinen'), h(Icon, { name: 'chevron', size: 16 }))),
      h('p', { className: 'meta ng-muted ng-page-foot' }, 'Termine aus deinem Kalender · Wetter aus Apple Wetter · Wege mit dem Rad oder zu Fuß'));
  }
  /* ========== Tag: Seiten ========== */
  /* Ort als ruhige Skizze: Straßen, Grün, Wasser, der Weg als Strichlinie, das Ziel als Punkt */
  function TgMap(p) {
    var s = 0; String(p.seed || 'x').split('').forEach(function (c) { s = (s * 31 + c.charCodeAt(0)) % 997; });
    var r = function (k) { return ((s * (k + 7) * 37) % 100) / 100; };
    var W = 342, H = 150, px = 200 + r(1) * 70, py = 46 + r(2) * 40;
    return h('svg', { className: 'ng-tg-map', viewBox: '0 0 ' + W + ' ' + H, preserveAspectRatio: 'xMidYMid slice', role: 'img', 'aria-label': p.label || 'Karte' },
      h('rect', { x: 0, y: 0, width: W, height: H, className: 'ng-tg-map-ground' }),
      h('path', { d: 'M' + (20 + r(3) * 60) + ' 0 C ' + (90 + r(4) * 40) + ' 60, ' + (40 + r(5) * 50) + ' 100, ' + (110 + r(6) * 30) + ' ' + H, className: 'ng-tg-map-water' }),
      h('rect', { x: 230 + r(7) * 40, y: 92, width: 70, height: 46, rx: 12, className: 'ng-tg-map-park' }),
      [18, 54, 96, 132].map(function (y, i) { return h('path', { key: 'h' + i, d: 'M0 ' + (y + r(i + 8) * 8) + ' H' + W, className: 'ng-tg-map-street' + (i === 1 ? ' is-main' : '') }); }),
      [40, 120, 186, 262, 318].map(function (x, i) { return h('path', { key: 'v' + i, d: 'M' + (x + r(i + 12) * 10) + ' 0 V' + H, className: 'ng-tg-map-street' + (i === 2 ? ' is-main' : '') }); }),
      p.route ? h('path', { d: 'M24 ' + (H - 18) + ' L 24 ' + (py + 8) + ' L ' + px + ' ' + (py + 8), pathLength: 1, className: 'ng-tg-map-route' }) : null,
      p.route ? h('circle', { cx: 24, cy: H - 18, r: 5, className: 'ng-tg-map-me' }) : null,
      h('circle', { cx: px, cy: py + 8, r: 14, className: 'ng-tg-map-halo' }),
      h('circle', { cx: px, cy: py + 8, r: 6.5, className: 'ng-tg-map-pin' }));
  }

  function TgEventPage(p) {
    var d = p.data, e = p.ev, dm = d.days[e.day], today = e.day === d.today, past = (e.day < d.today) || (today && !e.allDay && e.end <= p.now), cur = today && !e.allDay && e.start <= p.now && p.now < e.end;
    var packs = tgMorningLists(d, e.day)[1].items.filter(function (x) { return x.from === e.id; });
    var lead = e.allDay ? 'Ganztägig' : (cur ? 'läuft, noch ' + tgDur(e.end - p.now) : (today && !past ? tgIn(e.start - p.now) : tgDur(e.end - e.start)));
    var act = past || e.allDay ? null : (e.kind === 'training' ? { label: 'Training öffnen', icon: 'run', fn: p.onTraining } : (e.online ? { label: 'Beitreten', icon: 'video', fn: function () { p.onAction('join', e); } } : { label: 'Route starten', icon: 'route', fn: function () { p.onAction('route', e); } }));
    var rem = useState(e.remind == null ? 10 : e.remind);
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { kicker: [today ? 'Heute' : dm.label, TG_KIND[e.kind] ? TG_KIND[e.kind].label : ''], title: e.title, zoom: 'ev-' + e.id }),
      e.allDay ? h('p', { className: 'ng-page-lead' }, 'Ganztägig, ' + dm.label + '.') : h('div', { className: 'ng-trhero' }, h(TgBig, { value: tgClock(e.start), label: 'bis ' + tgClock(e.end), sub: lead, subTone: cur ? 'jade' : null })),
      e.place ? h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Ort' },
        h(SectionHead, { title: e.online ? 'Online' : 'Ort' }),
        e.online ? h('div', { className: 'ng-tg-place' }, h('span', { className: 'ng-tg-place-icon' }, h(Icon, { name: 'video', size: 18 })), h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, e.place), h('span', { className: 'meta ng-muted' }, 'Link im Termin')), h('button', { type: 'button', className: 'ng-textbtn callout', onClick: function () { p.onAction('copy', e); } }, 'Link kopieren')) :
          [h(TgMap, { key: 'm', seed: e.id, route: !!e.travel, label: 'Karte: ' + e.place }),
            h('div', { key: 'p', className: 'ng-tg-place' }, h('span', { className: 'ng-tg-place-icon' }, h(Icon, { name: 'pin', size: 18 })), h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-wrow-title' }, e.place), e.travel ? h('span', { className: 'meta ng-muted ng-num' }, nb(e.travel + ' min Weg · losgehen ' + tgClock(e.start - e.travel - (d.routines.buffer || 0)))) : null))]) : null,
      packs.length ? h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Mitbringen' },
        h(SectionHead, { title: 'Mitbringen' }),
        h('div', { className: 'ng-tg-group' }, packs.map(function (x) { return h(TgCheck, { key: x.id, flip: x.id, text: x.text, why: 'steht morgens in der Packliste', done: p.isDone(x.id), onToggle: function (v, el) { p.onToggle(x.id, v, el); } }); }))) : null,
      e.note ? h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Notiz' }, h(SectionHead, { title: 'Notiz' }), h('p', { className: 'ng-body' }, e.note)) : null,
      e.people ? h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Dabei' }, h(SectionHead, { title: 'Dabei' }),
        h('div', { className: 'ng-tg-people' }, e.people.map(function (x) { return h('span', { key: x, className: 'ng-tg-avatar callout' }, x); }), h('span', { className: 'meta ng-muted' }, e.people.length + ' Personen'))) : null,
      !past && !e.allDay ? h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Erinnerung' },
        h(SectionHead, { title: 'Erinnerung' }),
        h(ChipRow, { wrap: true, label: 'Erinnerung', value: rem[0], options: [{ value: 0, label: 'Keine' }, { value: 10, label: '10 min' }, { value: 30, label: '30 min' }, { value: 60, label: '1 h' }], onChange: function (v) { rem[1](v); if (p.onRemind) p.onRemind(e, v); } }),
        e.travel ? h('p', { className: 'meta ng-soft ng-num' }, nb('Dazu ein Hinweis zum Losgehen um ' + tgClock(e.start - e.travel - (d.routines.buffer || 0)) + '.')) : null) : null,
      act ? h('button', { type: 'button', className: 'ng-goldbtn is-big', onClick: act.fn }, h(Icon, { name: act.icon, size: 18, strokeWidth: 2.2 }), act.label) : null,
      h('div', { className: 'ng-material ng-nulinks' },
        h('button', { type: 'button', className: 'ng-linkrow', onClick: function (ev) { p.onEdit(e, ev.currentTarget); } }, h('span', { className: 'ng-vital-label' }, 'Bearbeiten'), h(Icon, { name: 'edit', size: 16 })),
        h('button', { type: 'button', className: 'ng-linkrow is-danger', onClick: function () { p.onDelete(e); } }, h('span', { className: 'ng-vital-label' }, 'Termin löschen'), h(Icon, { name: 'trash', size: 16 }))),
      h('p', { className: 'meta ng-muted ng-page-foot' }, 'Aus deinem Kalender · Wege aus Apple Karten'));
  }

  /* ---------- Planer: drei Tage nebeneinander, Termine halten und ziehen ----------
     Ziehen verschiebt in 15-min-Schritten und über die Tage, der untere Rand ändert die Dauer.
     Maus: sofort nach 4 px; Finger: nach kurzem Halten (260 ms), dann scrollt die Seite nicht mehr mit. */
  var TG_H0 = 7, TG_H1 = 24, TG_PX = 46;
  function tgLanes(evs) {
    var sorted = evs.slice().sort(function (a, b) { return a.start - b.start || b.end - a.end; }), out = {}, cluster = [], cEnd = -1;
    function flush() { var lanes = []; cluster.forEach(function (e) { var l = 0; while (lanes[l] != null && lanes[l] > e.start) l++; lanes[l] = e.end; out[e.id] = { lane: l }; }); cluster.forEach(function (e) { out[e.id].of = lanes.length; }); cluster = []; }
    sorted.forEach(function (e) { if (cluster.length && e.start >= cEnd) flush(); cluster.push(e); cEnd = Math.max(cEnd, e.end); });
    flush(); return out;
  }
  function tgScroller(el) { while (el && el !== document.body) { var o = getComputedStyle(el).overflowY; if ((o === 'auto' || o === 'scroll') && el.scrollHeight > el.clientHeight) return el; el = el.parentElement; } return null; }
  function TgPlanner(p) {
    var d = p.data, s0 = Math.max(0, Math.min(d.days.length - 3, p.start || 0)), cols = [s0, s0 + 1, s0 + 2].filter(function (i) { return d.days[i]; });
    var G = useState(null), ghost = G[0], drag = useRef(null), gridRef = useRef(null), live = useState(''), lastTick = useRef(null);
    var minM = TG_H0 * 60, maxM = TG_H1 * 60;
    function y(m) { return (m - minM) / 60 * TG_PX; }
    function colAt(x) { var g = gridRef.current; if (!g) return null; var r = g.getBoundingClientRect(), left = r.left + 30, w = (r.width - 30) / cols.length; return cols[Math.max(0, Math.min(cols.length - 1, Math.floor((x - left) / w)))]; }
    function stop() { var D = drag.current; if (!D) return; clearTimeout(D.hold); cancelAnimationFrame(D.raf); document.removeEventListener('touchmove', D.block, { passive: false }); drag.current = null; }
    useEffect(function () { return stop; }, []);
    function compute(D) {
      var sc = D.sc ? D.sc.scrollTop - D.st0 : 0, dm = Math.round(((D.y - D.y0 + sc) / TG_PX * 60) / 15) * 15, dur = D.e0 - D.s0;
      if (D.mode === 'size') return { id: D.id, day: D.day0, start: D.s0, end: Math.max(D.s0 + 15, Math.min(maxM, D.e0 + dm)) };
      var st = Math.max(minM, Math.min(maxM - dur, D.s0 + dm));
      return { id: D.id, day: colAt(D.x), start: st, end: st + dur };
    }
    function apply(D) { var g = compute(D), key = g.day + ':' + g.start + ':' + g.end; if (lastTick.current !== key) { lastTick.current = key; vibrate(3); } G[1](g); }
    function begin(D) {
      D.on = true; vibrate(10);
      D.sc = tgScroller(gridRef.current); D.st0 = D.sc ? D.sc.scrollTop : 0;
      D.block = function (e) { e.preventDefault(); };
      document.addEventListener('touchmove', D.block, { passive: false });
      var loop = function () {
        if (drag.current !== D) return;
        if (D.sc) { var r = D.sc.getBoundingClientRect(), v = D.y < r.top + 90 ? -(r.top + 90 - D.y) / 6 : (D.y > r.bottom - 120 ? (D.y - r.bottom + 120) / 6 : 0); if (v) { D.sc.scrollTop += Math.max(-14, Math.min(14, v)); apply(D); } }
        D.raf = requestAnimationFrame(loop);
      };
      D.raf = requestAnimationFrame(loop); apply(D);
    }
    function down(e, ev, mode) {
      if (e.button != null && e.button !== 0) return;
      stop();
      var D = { id: ev.id, mode: mode, x: e.clientX, y: e.clientY, x0: e.clientX, y0: e.clientY, day0: ev.day, s0: ev.start, e0: ev.end, touch: e.pointerType === 'touch', on: false, el: e.currentTarget, pid: e.pointerId };
      drag.current = D; lastTick.current = null;
      if (mode === 'size') { e.stopPropagation(); try { e.currentTarget.setPointerCapture(e.pointerId); } catch (x) { } begin(D); return; }
      if (D.touch) D.hold = setTimeout(function () { if (drag.current === D) { try { D.el.setPointerCapture(D.pid); } catch (x) { } begin(D); } }, 260);
    }
    function move(e) {
      var D = drag.current; if (!D) return;
      D.x = e.clientX; D.y = e.clientY;
      if (!D.on) {
        var dist = Math.hypot(D.x - D.x0, D.y - D.y0);
        if (D.touch) { if (dist > 8) stop(); return; }
        if (dist > 4) { try { D.el.setPointerCapture(D.pid); } catch (x) { } begin(D); }
        return;
      }
      apply(D);
    }
    function up() {
      var D = drag.current; if (!D) return;
      var was = D.on, g = was ? compute(D) : null; stop(); G[1](null);
      if (was) { var btn = D.el.closest('.ng-tg-plan-ev') || D.el; btn.dataset.dragged = '1'; setTimeout(function () { delete btn.dataset.dragged; }, 0); if (g && p.onMove) { p.onMove(g.id, g.day, g.start, g.end); vibrate([8, 40, 14]); } }
    }
    function key(e, ev) {
      var dur = ev.end - ev.start, k = e.key, st = ev.start, day = ev.day;
      if (k === 'ArrowUp' || k === 'ArrowDown') st = Math.max(minM, Math.min(maxM - dur, st + (k === 'ArrowUp' ? -15 : 15)));
      else if (k === 'ArrowLeft' || k === 'ArrowRight') day = Math.max(0, Math.min(d.days.length - 1, day + (k === 'ArrowLeft' ? -1 : 1)));
      else return;
      e.preventDefault();
      if (p.onMove) p.onMove(ev.id, day, st, st + dur);
      live[1](ev.title + ', ' + d.days[day].short + ' ' + tgClock(st) + ' bis ' + tgClock(st + dur));
      if (day < s0 || day > s0 + 2) { if (p.onShift) p.onShift(day < s0 ? -1 : 1); }
    }
    var hours = []; for (var hh = TG_H0; hh <= TG_H1; hh++) hours.push(hh);
    var today = d.today, nowM = p.now;
    return h('section', { className: 'ng-material ng-tg-card ng-tg-plan', 'aria-label': 'Planer' },
      h('div', { className: 'ng-tg-plan-head' },
        h('button', { type: 'button', className: 'ng-round ng-tg-plan-nav', 'aria-label': 'Früher', disabled: s0 <= 0, onClick: function () { p.onShift(-1); } }, h(Icon, { name: 'back', size: 16, strokeWidth: 2.2 })),
        cols.map(function (i) { var dm = d.days[i]; return h('span', { key: i, className: cx('ng-tg-plan-day', i === today && 'is-today', i < today && 'is-past', ghost && ghost.day === i && 'is-target') }, h('span', { className: 'meta' }, dm.d), h('span', { className: 'ng-num ng-tg-plan-date' }, dm.date)); }),
        h('button', { type: 'button', className: 'ng-round ng-tg-plan-nav', 'aria-label': 'Später', disabled: s0 >= d.days.length - 3, onClick: function () { p.onShift(1); } }, h(Icon, { name: 'chevron', size: 16, strokeWidth: 2.2 }))),
      h('div', { className: 'ng-tg-plan-all' }, h('span'), cols.map(function (i) {
        return h('span', { key: i, className: 'ng-tg-plan-allcell' }, tgEvents(d, i).filter(function (e) { return e.allDay; }).map(function (e) { return h('button', { key: e.id, type: 'button', className: 'ng-tg-plan-allev', onClick: function (ev) { p.onOpen(e, ev.currentTarget); } }, e.title); }));
      })),
      h('div', { ref: gridRef, className: cx('ng-tg-plan-grid', ghost && 'is-dragging'), style: { height: (TG_H1 - TG_H0) * TG_PX + 'px' }, onPointerMove: move, onPointerUp: up, onPointerCancel: function () { stop(); G[1](null); } },
        hours.map(function (hh) { return h('div', { key: hh, className: 'ng-tg-plan-hour', style: { top: (hh - TG_H0) * TG_PX + 'px' } }, hh < TG_H1 ? h('span', { className: 'ng-num' }, hh + ':00') : null); }),
        cols.map(function (i, ci) {
          var evs = tgTimed(d, i).filter(function (e) { return e.end > minM && e.start < maxM; }), lanes = tgLanes(evs);
          return h('div', { key: i, className: cx('ng-tg-plan-col', i < today && 'is-past', ghost && ghost.day === i && 'is-target'), style: { left: 'calc(30px + (100% - 30px) * ' + ci + ' / ' + cols.length + ')', width: 'calc((100% - 30px) / ' + cols.length + ')' } },
            i === today && nowM >= minM && nowM <= maxM ? h('div', { className: 'ng-tg-plan-now', style: { top: y(nowM) + 'px' } }) : null,
            evs.map(function (e) {
              var L = lanes[e.id] || { lane: 0, of: 1 }, isG = ghost && ghost.id === e.id, past = i < today || (i === today && e.end <= nowM), hgt = Math.max(22, y(e.end) - y(e.start) - 2);
              return h('button', { key: e.id, type: 'button', className: cx('ng-tg-plan-ev', 'is-' + e.kind, past && 'is-past', L.of > 1 && 'is-clash', isG && 'is-origin', hgt < 34 && 'is-short', hgt >= 34 && hgt < 56 && 'is-mid'),
                style: { top: y(e.start) + 1 + 'px', height: hgt + 'px', left: 'calc(' + (L.lane * 100 / L.of) + '% + 2px)', width: 'calc(' + (100 / L.of) + '% - 4px)' },
                'aria-label': e.title + ', ' + tgClock(e.start) + ' bis ' + tgClock(e.end) + '. Pfeiltasten verschieben',
                onPointerDown: function (ev) { down(ev, e, 'move'); },
                onClick: function (ev) { if (ev.currentTarget.dataset.dragged) return; p.onOpen(e, ev.currentTarget); },
                onKeyDown: function (ev) { key(ev, e); }, onContextMenu: function (ev) { ev.preventDefault(); } },
                h('span', { className: 'ng-tg-plan-evtitle' }, h('span', { 'data-zoom': 'ev-' + e.id, 'data-zoom-mode': 'text' }, e.title)),
                hgt >= 34 ? h('span', { className: 'ng-num ng-tg-plan-evtime' }, tgClock(e.start) + '–' + tgClock(e.end)) : null,
                hgt >= 28 && !past ? h('span', { className: 'ng-tg-plan-handle', 'aria-hidden': 'true', onPointerDown: function (ev) { down(ev, e, 'size'); } }) : null);
            }),
            ghost && ghost.day === i ? (function () {
              var e = evById(ghost.id); if (!e) return null;
              var hgt = Math.max(22, y(ghost.end) - y(ghost.start) - 2);
              return h('div', { className: cx('ng-tg-plan-ev is-ghost', 'is-' + e.kind, hgt < 34 && 'is-short'), 'aria-hidden': 'true', style: { top: y(ghost.start) + 1 + 'px', height: hgt + 'px', left: '2px', width: 'calc(100% - 4px)' } },
                hgt < 34 ? h('span', { className: 'ng-num ng-tg-plan-evtime' }, tgClock(ghost.start) + ' ' + e.title) : [h('span', { key: 't', className: 'ng-tg-plan-evtitle' }, e.title), h('span', { key: 'z', className: 'ng-num ng-tg-plan-evtime' }, tgClock(ghost.start) + '–' + tgClock(ghost.end))]);
            })() : null);
        })),
      h('span', { className: 'ng-tg-sr', 'aria-live': 'polite' }, live[0]));
    function evById(id) { return d.events.filter(function (x) { return x.id === id; })[0]; }
  }

  /* Kalender: Planen (drei Tage zum Verschieben) oder Monat mit dem gewählten Tag */
  function TgCalendarPage(p) {
    var d = p.data, first = d.days[0].date, V = useState(p.view || 'plan'), view = V[0];
    var sel = useState(p.day != null ? p.day : d.today), S = sel[0], prev = useRef(S);
    var ST = useState(Math.max(0, Math.min(d.days.length - 3, (p.day != null ? p.day : d.today)))), start = ST[0], prevStart = useRef(start);
    var dir = S >= prev.current ? 1 : -1, dirS = start >= prevStart.current ? 1 : -1; useEffect(function () { prev.current = S; prevStart.current = start; });
    var cells = [], lead = 6; /* 1. November 2026 ist ein Sonntag */
    for (var i = 0; i < lead; i++) cells.push(null);
    for (var k = 1; k <= 30; k++) cells.push(k);
    var idxOf = function (date) { var i = date - first; return i >= 0 && i < d.days.length ? i : null; };
    var selDate = d.days[S].date;
    function shift(n) { ST[1](function (s) { return Math.max(0, Math.min(d.days.length - 3, s + n)); }); vibrate(5); }
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { kicker: ['November 2026'], title: 'Kalender', zoom: 'cal', right: h('button', { type: 'button', className: 'ng-round ng-glass ng-tg-plus', 'aria-label': 'Termin anlegen', onClick: function (e) { p.onNew(view === 'plan' ? start : S, e.currentTarget); } }, h(Icon, { name: 'plus', size: 18, strokeWidth: 2.2 })) }),
      h(Segmented, { label: 'Ansicht', value: view, options: [{ value: 'plan', label: 'Planen' }, { value: 'month', label: 'Monat' }], onChange: function (v) { V[1](v); vibrate(6); } }),
      h(TgSwap, { k: view, dir: view === 'plan' ? -1 : 1 },
        view === 'plan' ? h(TgSwap, { k: 'p' + start, dir: dirS, dx: 40 }, h(TgPlanner, { data: d, start: start, now: p.now, onShift: shift, onOpen: p.onOpenEvent, onMove: p.onMove })) :
          h('div', { className: 'ng-tg-monthwrap' },
            h('section', { className: 'ng-material ng-tg-card ng-tg-month', 'aria-label': 'November' },
              h('div', { className: 'ng-tg-month-head meta ng-muted' }, ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'].map(function (w) { return h('span', { key: w }, w); })),
              h('div', { className: 'ng-tg-month-grid' }, cells.map(function (c, i) {
                if (c == null) return h('span', { key: 'x' + i });
                var ix = idxOf(c), n = ix != null ? tgEvents(d, ix).length : 0, isSel = c === selDate, isT = ix === d.today;
                return h('button', { key: c, type: 'button', disabled: ix == null, className: cx('ng-tg-mday', isSel && 'is-sel', isT && 'is-today', ix != null && ix < d.today && 'is-past'), 'aria-label': c + '. November' + (n ? ', ' + n + ' Termine' : ''), onClick: function () { if (ix != null) { sel[1](ix); ST[1](Math.max(0, Math.min(d.days.length - 3, ix))); } } },
                  h('span', { className: 'ng-num' }, c), h('span', { className: 'ng-tg-day-dots' }, Array.apply(null, Array(Math.min(3, n))).map(function (_, j) { return h('i', { key: j }); })));
              }))),
            h('section', { className: 'ng-material ng-tg-card', 'aria-label': d.days[S].label },
              h('div', { className: 'ng-trsec-head' }, h('h2', { className: 'section-title' }, d.days[S].label), h('button', { type: 'button', className: 'ng-textbtn callout', onClick: function () { V[1]('plan'); } }, 'Planen')),
              h(TgSwap, { k: 's' + S, dir: dir }, h(TgTimeline, { events: tgEvents(d, S), now: p.now, isToday: S === d.today, buffer: d.routines.buffer, onOpen: p.onOpenEvent }))))),
      h('p', { className: 'meta ng-muted ng-page-foot' }, view === 'plan' ? 'Termin halten und ziehen verschiebt ihn, der untere Rand ändert die Dauer. Mit der Tastatur: Pfeiltasten.' : 'Kalender: Arbeit, Privat, Training · Training aus deinem Plan'));
  }

  /* Liste zum Bearbeiten: Text, Bedingung, Entfernen; neue Zeile unten */
  var TG_WHEN = { fr: 'freitags', rain: 'bei Regen' };
  function TgEditList(p) {
    var ref = useRef(null), txt = useState(''), items = p.items || [];
    useFlip(ref, items.map(function (x) { return x.id; }).join());
    return h('div', { ref: ref, className: 'ng-tg-edit' },
      items.map(function (x) {
        return h('div', { key: x.id, 'data-flip': x.id, className: 'ng-tg-edit-row' },
          h('span', { className: 'ng-wrow-text' }, h('span', { className: 'ng-tg-check-text' }, x.text), x.when || x.why ? h('span', { className: 'meta ng-muted' }, TG_WHEN[x.when] || x.why) : null),
          h('button', { type: 'button', className: 'ng-round ng-airow-x', 'aria-label': x.text + ' entfernen', onClick: function () { p.onChange(items.filter(function (y) { return y.id !== x.id; })); } }, h(Icon, { name: 'close', size: 15, strokeWidth: 2.2 })));
      }),
      h('form', { className: 'ng-tg-addrow', onSubmit: function (e) { e.preventDefault(); var v = txt[0].trim(); if (!v) return; p.onChange(items.concat([{ id: 'u' + Date.now(), text: v }])); txt[1](''); } },
        h('input', { className: 'ng-input', placeholder: p.addLabel || 'Hinzufügen', value: txt[0], onChange: function (e) { txt[1](e.target.value); }, 'aria-label': p.addLabel || 'Hinzufügen' }),
        h('button', { type: 'submit', className: 'ng-textbtn callout', disabled: !txt[0].trim() }, 'Hinzufügen')));
  }
  function TgRoutinesPage(p) {
    var R = p.routines, ph = useState(p.phase === 'abend' ? 'abend' : 'morgen'), A = R.auto || {};
    function set(k, v) { var n = assign({}, R); n[k] = v; p.onChange(n); }
    function setAuto(k, v) { var a = assign({}, A); a[k] = v; set('auto', a); }
    function stepT(k, dir, step) { set(k, (R[k] + dir * (step || 15) + 1440) % 1440); vibrate(5); }
    return h('div', { className: 'ng-win-col' },
      p.bare ? null : h(WinHead, { small: true, title: '', onBack: p.onBack }),
      h(TrHead, { kicker: ['Tag'], title: 'Routinen', zoom: 'routines' }),
      h(Segmented, { label: 'Routine', value: ph[0], options: [{ value: 'morgen', label: 'Morgens' }, { value: 'abend', label: 'Abends' }], onChange: ph[1] }),
      h(TgSwap, { k: ph[0], dir: ph[0] === 'abend' ? 1 : -1 }, ph[0] === 'morgen' ? h('div', { className: 'ng-tg-stack' },
        h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Zeiten' }, h(SectionHead, { title: 'Zeiten' }),
          h('div', { className: 'ng-opts' },
            h(OptionRow, { label: 'Aufstehen', sub: 'Gilt, wenn kein Termin früher ruft' }, h(Stepper, { compact: true, label: 'Aufstehen', value: R.wake, onStep: function (dir) { stepT('wake', dir); } }, h('span', { className: 'ng-num ng-stepper-num' }, tgClock(R.wake)))),
            h(OptionRow, { label: 'Puffer', sub: 'Vor dem Weg zum ersten Termin' }, h(Stepper, { compact: true, label: 'Puffer', value: R.buffer, min: 0, onStep: function (dir) { set('buffer', Math.max(0, R.buffer + dir * 5)); } }, h('span', { className: 'ng-num ng-stepper-num' }, nb(R.buffer + ' min')))))),
        h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Erledigen' }, h(SectionHead, { title: 'Erledigen' }), h(TgEditList, { items: R.morning, addLabel: 'Neue Gewohnheit', onChange: function (v) { set('morning', v); } })),
        h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Einpacken' }, h(SectionHead, { title: 'Einpacken' }), h(TgEditList, { items: R.pack, addLabel: 'Immer dabei', onChange: function (v) { set('pack', v); } })),
        h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Ergänzt die App' }, h(SectionHead, { title: 'Ergänzt die App' }),
          h('div', { className: 'ng-opts' }, [['work', 'Laptop an Bürotagen', 'Bei Arbeitsterminen vor Ort'], ['training', 'Sportsachen', 'Wenn nachmittags Training ansteht'], ['rain', 'Regenjacke', 'Wenn es regnen soll'], ['bring', 'Mitbringen aus Terminen', 'Was im Termin steht']].map(function (r) {
            return h(OptionRow, { key: r[0], label: r[1], sub: r[2] }, h(Toggle, { label: r[1], on: A[r[0]] !== false, onChange: function (v) { setAuto(r[0], v); } }));
          })))) : h('div', { className: 'ng-tg-stack' },
        h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Zeiten' }, h(SectionHead, { title: 'Zeiten' }),
          h('div', { className: 'ng-opts' },
            h(OptionRow, { label: 'Ins Bett', sub: 'Passend zu deinem Schlafziel' }, h(Stepper, { compact: true, label: 'Ins Bett', value: R.bed, onStep: function (dir) { stepT('bed', dir); } }, h('span', { className: 'ng-num ng-stepper-num' }, tgClock(R.bed)))),
            h(OptionRow, { label: 'Wecker', sub: 'Vorschlag für den nächsten Morgen' }, h(Stepper, { compact: true, label: 'Wecker', value: R.alarm, onStep: function (dir) { stepT('alarm', dir); } }, h('span', { className: 'ng-num ng-stepper-num' }, tgClock(R.alarm)))))),
        h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Vor dem Schlafen' }, h(SectionHead, { title: 'Vor dem Schlafen' }), h(TgEditList, { items: R.evening, addLabel: 'Neue Gewohnheit', onChange: function (v) { set('evening', v); } })),
        h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Richten' }, h(SectionHead, { title: 'Richten' }), h(TgEditList, { items: R.prep, addLabel: 'Jeden Abend richten', onChange: function (v) { set('prep', v); } }),
          h('p', { className: 'meta ng-soft' }, 'Dazu kommt, was die Termine am nächsten Tag verlangen.')))),
      h('p', { className: 'meta ng-muted ng-page-foot' }, 'Schlafenszeit und Wecker passend zu deinem Schlafziel'));
  }

  /* Neu: Termin oder Aufgabe; Sprechen füllt die Felder */
  function TgNew(p) {
    var d = p.data, I = p.initial || null, K = useState(I ? 'termin' : (p.kind || 'termin')), kind = K[0];
    var base = I || { title: '', day: p.day != null ? p.day : d.today, start: 10 * 60, end: 11 * 60, place: '', bring: '' };
    var F = useState({ title: base.title, day: base.day, start: base.start, end: base.end, place: base.place || '', online: !!base.online, bring: (base.bring || []).join ? (base.bring || []).join(', ') : (base.bring || ''), remind: base.remind == null ? 10 : base.remind, timed: true, routine: false, when: 'morgen' }), f = F[0];
    var say = useState(''), rec = useState(false), fl = useState({});
    function set(k, v) { F[1](function (o) { var n = assign({}, o); n[k] = v; return n; }); }
    function flash(k) { fl[1](function (o) { var n = assign({}, o); n[k] = Date.now(); return n; }); }
    function listen() {
      if (rec[0]) return; rec[1](true); vibrate(10);
      var full = d.parse.input, i = 0;
      var iv = setInterval(function () {
        i += 3; say[1](full.slice(0, i));
        if (i >= full.length) {
          clearInterval(iv); rec[1](false);
          var r = d.parse.result, steps = [['title', r.title], ['day', r.day], ['start', r.start], ['end', r.end], ['place', r.place], ['bring', r.bring]];
          steps.forEach(function (s, k) { setTimeout(function () { set(s[0], s[1]); flash(s[0]); }, prefersReduced() ? 0 : 160 + k * 140); });
        }
      }, prefersReduced() ? 1 : 32);
    }
    var days = []; for (var j = d.today; j < Math.min(d.days.length, d.today + 7); j++) days.push({ value: j, label: j === d.today ? 'Heute' : (j === d.today + 1 ? 'Morgen' : d.days[j].d + ' ' + d.days[j].date + '.') });
    if (f.day < d.today) days.unshift({ value: f.day, label: d.days[f.day].d + ' ' + d.days[f.day].date + '.' });
    function fc(k) { return cx('ng-field', fl[0][k] && 'is-filled'); }
    var ok = f.title.trim().length > 0;
    return h('div', { className: 'ng-win-col has-dock' },
      h(WinHead, { title: I ? 'Termin ändern' : 'Neu', onClose: p.onClose }),
      I ? null : h(Segmented, { label: 'Art', value: kind, options: [{ value: 'termin', label: 'Termin' }, { value: 'aufgabe', label: 'Aufgabe' }], onChange: K[1] }),
      I ? null : h('div', { className: 'ng-tg-say' },
        h('input', { className: 'ng-input', placeholder: 'Sag oder schreib es einfach', value: say[0], onChange: function (e) { say[1](e.target.value); }, 'aria-label': 'Freitext' }),
        h('button', { type: 'button', className: cx('ng-round ng-glass ng-tg-mic', rec[0] && 'is-rec'), 'aria-label': rec[0] ? 'Hört zu' : 'Sprechen', onClick: listen }, h(Icon, { name: 'mic', size: 19 }))),
      h('label', { className: fc('title') }, h('span', { className: 'meta ng-muted' }, 'Titel'), h('input', { className: 'ng-input', placeholder: kind === 'termin' ? 'Zum Beispiel: Zahnarzt' : 'Zum Beispiel: Paket zur Post', value: f.title, onChange: function (e) { set('title', e.target.value); } })),
      h('div', { className: fc('day') }, h('span', { className: 'meta ng-muted' }, 'Tag'), h(ChipRow, { label: 'Tag', value: f.day, options: days, onChange: function (v) { set('day', v); } })),
      kind === 'termin' ? h('section', { className: 'ng-material ng-tg-card ng-tg-times', 'aria-label': 'Zeit' },
        h(OptionRow, { label: 'Beginn', className: fl[0].start ? 'is-filled' : '' }, h(Stepper, { compact: true, label: 'Beginn', value: f.start, onStep: function (dir) { var s = Math.max(0, Math.min(1425, f.start + dir * 15)); F[1](function (o) { return assign({}, o, { start: s, end: Math.max(o.end + (s - o.start), s + 15) }); }); } }, h('span', { className: 'ng-num ng-stepper-num' }, tgClock(f.start)))),
        h(OptionRow, { label: 'Ende', sub: tgDur(f.end - f.start), className: fl[0].end ? 'is-filled' : '' }, h(Stepper, { compact: true, label: 'Ende', value: f.end, min: f.start + 15, onStep: function (dir) { set('end', Math.max(f.start + 15, Math.min(1439, f.end + dir * 15))); } }, h('span', { className: 'ng-num ng-stepper-num' }, tgClock(f.end))))) :
        h('section', { className: 'ng-material ng-tg-card', 'aria-label': 'Wann' },
          h(OptionRow, { label: 'Jeden Tag', sub: 'Wird Teil einer Routine' }, h(Toggle, { label: 'Jeden Tag', on: f.routine, onChange: function (v) { set('routine', v); } })),
          f.routine ? h(Segmented, { small: true, label: 'Routine', value: f.when, options: [{ value: 'morgen', label: 'Morgens' }, { value: 'abend', label: 'Abends' }], onChange: function (v) { set('when', v); } }) : null),
      kind === 'termin' ? h('label', { className: fc('place') }, h('span', { className: 'meta ng-muted' }, 'Ort'), h('input', { className: 'ng-input', placeholder: 'Adresse, Ort oder Link', value: f.place, onChange: function (e) { set('place', e.target.value); } })) : null,
      kind === 'termin' ? h('label', { className: fc('bring') }, h('span', { className: 'meta ng-muted' }, 'Mitbringen'), h('input', { className: 'ng-input', placeholder: 'Landet morgens in der Packliste', value: f.bring, onChange: function (e) { set('bring', e.target.value); } })) : null,
      kind === 'termin' ? h('div', { className: 'ng-field' }, h('span', { className: 'meta ng-muted' }, 'Erinnerung'), h(ChipRow, { label: 'Erinnerung', value: f.remind, options: [{ value: 0, label: 'Keine' }, { value: 10, label: '10 min' }, { value: 30, label: '30 min' }, { value: 60, label: '1 h' }], onChange: function (v) { set('remind', v); } })) : null,
      h('div', { className: 'ng-dock' }, h('button', { type: 'button', className: 'ng-goldbtn is-big', disabled: !ok, onClick: function () { p.onSave(kind, f); } }, kind === 'termin' ? 'Termin sichern' : 'Aufgabe sichern')));
  }
  /* ========== Tag: Bereich ==========
     Hält Termine, Haken, Aufgaben und Routinen, die Uhrzeit (im Prototyp simulierbar), das Fenster „Neu“
     und die Seiten Termin, Kalender, Routinen. Meldet die Tageszeit als Ton fürs Plasma. */
  var TG_TONE = { morgen: 'dawn', tag: 'gold', abend: 'moon' };
  function DayArea(p) {
    var S = useState(function () { return clone(p.data || {}); }), st = S[0];
    function upd(fn) { S[1](function (o) { var n = clone(o); fn(n); return n; }); }
    var NOW = useState(st.now), now = NOW[0];
    var PH = useState(null);
    var OV = useState({}), over = OV[0];
    var LEFT = useState(null), left = LEFT[0];
    var AL = useState({ set: false, at: null }), alarm = AL[0];
    var GLOW = useState(false);
    var MK = useState({}), marks = MK[0], FL = useState(null), flT = useRef(0);
    var SIM = useState(false);
    var W = useState(null), win = W[0];
    var CL = useState(false), closing = CL[0], clT = useRef(0);
    var PG = useState([]), pages = PG[0], pid = useRef(0), pageEls = useRef({});
    var DLG = useState(null), dialog = DLG[0];
    var TS = useState(null), toast = TS[0], tsT = useRef(0);
    var tabRef = useRef(null), sc = useState(false), winRef = useRef(null);

    var autoPhase = tgAutoPhase(st, st.today, now, left);
    var nowPhase = tgAutoPhase(st, st.today, now, left);
    var phase = PH[0] || autoPhase;
    var windowOpen = !!win && !closing, anyPage = pages.some(function (x) { return x.open; });
    useEffect(function () { if (p.onState) p.onState({ windowOpen: windowOpen, pageOpen: anyPage, tone: TG_TONE[phase] }); }, [windowOpen, anyPage, phase]);
    useEffect(function () { return function () { clearTimeout(clT.current); clearTimeout(tsT.current); clearTimeout(flT.current); }; }, []);
    useEffect(function () { if (p.initial && p.initial.window) open(p.initial.window, p.initial.extra || {}); if (p.initial && p.initial.phase) PH[1](p.initial.phase); if (p.initial && p.initial.now != null) NOW[1](p.initial.now); }, []);

    function isDone(id) { return tgIsDone(st, st.today, id, now, over); }
    /* Ein Schritt ist fertig: der Knoten leuchtet in Jade, ist die ganze Phase fertig, die Karte oben */
    function flash(key, all) { clearTimeout(flT.current); FL[1](key); vibrate(all ? [10, 50, 22] : [8, 30, 8]); if (all) GLOW[1](true); flT.current = setTimeout(function () { FL[1](null); GLOW[1](false); }, 1400); }
    function say(text, undo) { clearTimeout(tsT.current); TS[1]({ text: text, undo: undo, id: Date.now() }); tsT.current = setTimeout(function () { TS[1](null); }, 4600); }
    function open(screen, extra) { clearTimeout(clT.current); CL[1](false); W[1](assign({ screen: screen, stack: [] }, extra || {})); }
    function close() { clearTimeout(clT.current); CL[1](true); clT.current = setTimeout(function () { W[1](null); CL[1](false); }, prefersReduced() ? 0 : 420); }
    function pushPage(kind, props, src) { pid.current += 1; var id = pid.current; PG[1](function (a) { return a.concat([{ id: id, kind: kind, props: props || {}, src: src || null, open: true }]); }); }
    function closePage(id) { PG[1](function (a) { return a.map(function (x) { return x.id === id && x.open ? assign({}, x, { open: false }) : x; }); }); }
    function closeAllPages() { PG[1](function (a) { return a.map(function (x) { return x.open ? assign({}, x, { open: false }) : x; }); }); }
    function dropPage(id) { PG[1](function (a) { return a.filter(function (x) { return !(x.id === id && !x.open); }); }); delete pageEls.current[id]; }

    /* Haken setzen; ist damit eine Liste fertig, schließt sich ihr Schritt und der nächste öffnet sich */
    var STEPKEY = { morgen: { todo: 'todo', pack: 'pack' }, abend: { todo: 'routine', prep: 'prep' } };
    function toggle(day, groups, map) {
      return function (id, v) {
        var k = day + ':' + id, nextOver = assign({}, over); nextOver[k] = v; OV[1](nextOver);
        vibrate(v ? 12 : 6);
        if (v && groups) {
          var dn = function (x) { return tgIsDone(st, day, x, now, nextOver); }, g = groups.filter(function (g) { return g.items.some(function (x) { return x.id === id; }); })[0];
          var c = tgCount(groups, dn);
          if (g && g.items.every(function (x) { return dn(x.id); })) flash(map ? map[g.key] : g.key, c.n && c.d === c.n);
        }
      };
    }
    function simPick(t) { SIM[1](false); NOW[1](t); OV[1]({}); MK[1]({}); LEFT[1](null); AL[1]({ set: false, at: null }); PH[1](null); vibrate(8); }
    function mark(k) {
      MK[1](function (m) { var n = assign({}, m); n[k] = true; return n; });
      if (k === 'a:close') { flash('close', false); say('Tag abgeschlossen'); } else vibrate(6);
    }
    /* Termin verschieben (Planer): neuer Tag, neue Zeit, Rückgängig */
    function moveEvent(id, day, start, end) {
      var old = evById(id); if (!old) return;
      if (old.day === day && old.start === start && old.end === end) return;
      var snap = { day: old.day, start: old.start, end: old.end };
      upd(function (n) { n.events.forEach(function (x) { if (x.id === id) { x.day = day; x.start = start; x.end = end; } }); });
      var same = old.day === day, dur = old.end - old.start !== end - start && old.start === start;
      say(nb(old.title + (dur ? ' endet jetzt ' + tgClock(end) : ' · ' + (same ? '' : (day === st.today ? 'heute ' : st.days[day].short + ' ')) + tgClock(start))), function () {
        upd(function (n) { n.events.forEach(function (x) { if (x.id === id) assign(x, snap); }); }); TS[1](null);
      });
    }
    function onLeave(openN) {
      var go = function () {
        DLG[1](null); LEFT[1](now); PH[1](null); vibrate([12, 40, 12]);
        var lv = tgLeave(st, st.today);
        say(lv ? nb('Gute Fahrt · ' + lv.ev.travel + ' min bis ' + lv.ev.place.split(' · ')[0]) : 'Schönen Tag');
      };
      if (openN > 0) {
        var gs = tgMorningLists(st, st.today), names = [];
        gs.forEach(function (g) { g.items.forEach(function (x) { if (!isDone(x.id)) names.push(x.text); }); });
        DLG[1]({ kind: 'leave', title: openN === 1 ? 'Eine Sache ist noch offen' : openN + ' Dinge sind noch offen', text: (names.length > 4 ? names.slice(0, 3).join(', ') + ' und ' + (names.length - 3) + ' weitere' : names.join(', ')) + '.', go: go });
      } else go();
    }
    function onAction(kind, e) {
      if (kind === 'route') say(nb('Route zu ' + e.place.split(',')[0] + ' in Karten geöffnet'));
      else if (kind === 'join') say(nb(e.place + ' wird geöffnet'));
      else if (kind === 'copy') say('Link kopiert');
    }
    function saveNew(kind, f, I) {
      if (kind === 'termin') {
        var e = I ? assign({}, I) : { id: 'n' + Date.now(), kind: 'privat' };
        e = assign(e, { day: f.day, start: f.start, end: f.end, title: f.title.trim(), place: f.place.trim() || null, online: /teams|zoom|meet|link|telefon/i.test(f.place), remind: f.remind, bring: f.bring.trim() ? f.bring.split(',').map(function (x) { return x.trim(); }).filter(Boolean) : null });
        if (e.place && !e.online && e.travel == null) e.travel = 15;
        upd(function (n) { if (I) n.events = n.events.map(function (x) { return x.id === I.id ? e : x; }); else n.events.push(e); });
        close();
        say(nb((I ? 'Geändert: ' : '') + e.title + ' · ' + (e.day === st.today ? 'heute' : st.days[e.day].short) + ' ' + tgClock(e.start)), I ? null : function () { upd(function (n) { n.events = n.events.filter(function (x) { return x.id !== e.id; }); }); TS[1](null); });
      } else {
        var t = f.title.trim();
        if (f.routine) {
          upd(function (n) { var key = f.when === 'abend' ? 'evening' : 'morning'; n.routines[key] = n.routines[key].concat([{ id: 'u' + Date.now(), text: t }]); });
          close(); say(nb(t + ' ist jetzt Teil der ' + (f.when === 'abend' ? 'Abendroutine' : 'Morgenroutine')));
        } else {
          var id = 'tn' + Date.now();
          upd(function (n) { n.tasks = [{ id: id, text: t }].concat(n.tasks); });
          close(); say(nb('Aufgabe: ' + t), function () { upd(function (n) { n.tasks = n.tasks.filter(function (x) { return x.id !== id; }); }); TS[1](null); });
        }
      }
    }

    /* --- Fenster --- */
    var content = null;
    if (win) {
      if (win.screen === 'new') content = h(TgNew, { key: win.initial ? 'e' + win.initial.id : 'n', data: st, kind: win.kind, day: win.day, initial: win.initial, onClose: close, onSave: function (k, f) { saveNew(k, f, win.initial); } });
    }

    /* --- Seiten --- */
    function evById(id) { return st.events.filter(function (e) { return e.id === id; })[0]; }
    function openEvent(e, el) { pushPage('event', { id: e.id, ev: e }, el); }
    function toTraining() { closeAllPages(); if (p.onTraining) p.onTraining(); else say('Öffnet den Tab Training'); }
    function renderPage(pg, i) {
      var pr = pg.props, c = null, title = '';
      if (pg.kind === 'event') {
        var e = evById(pr.id) || pr.ev;
        title = e.title;
        c = h(TgEventPage, {
          bare: true, data: st, ev: e, now: now, isDone: function (id) { return tgIsDone(st, e.day, id, now, over); }, onToggle: toggle(e.day, null),
          onAction: onAction, onTraining: toTraining,
          onEdit: function () { open('new', { initial: e }); },
          onDelete: function () { DLG[1]({ kind: 'delete', title: e.title + ' löschen?', text: 'Der Termin verschwindet aus dem Kalender.', ev: e, pageId: pg.id }); },
          onRemind: function (ev, v) { upd(function (n) { n.events.forEach(function (x) { if (x.id === ev.id) x.remind = v; }); }); }
        });
      } else if (pg.kind === 'calendar') { title = 'Kalender'; c = h(TgCalendarPage, { bare: true, data: st, day: st.today, now: now, onOpenEvent: openEvent, onMove: moveEvent, onNew: function (d) { open('new', { kind: 'termin', day: d }); } }); }
      else if (pg.kind === 'routines') { title = 'Routinen'; c = h(TgRoutinesPage, { bare: true, routines: st.routines, phase: phase, onChange: function (r) { upd(function (n) { n.routines = r; }); } }); }
      var prevId = i > 0 ? pages[i - 1].id : null;
      var behind = i === 0 ? tabRef : { get current() { return pageEls.current[prevId] || null; } };
      return h('div', { key: pg.id, className: 'ng-trzwrap', ref: function (el) { if (el) pageEls.current[pg.id] = el; } },
        h(ZoomTransition, {
          className: 'ng-trzoom', open: pg.open, scroll: true, label: title, title: title, behindRef: behind,
          sourceRef: function () { return pg.src && pg.src.isConnected ? pg.src : null; },
          onClose: function () { closePage(pg.id); }, onClosed: function () { dropPage(pg.id); }
        }, h('div', { className: 'ng-page', 'data-zoom-scroll': '', ref: markZoomIn }, c)));
    }

    var tabP = {
      data: st, now: now, phase: phase, enter: p.enter, isDone: isDone, left: left, alarm: alarm, glow: GLOW[0], simulate: !!p.simulate, simOpen: SIM[0], marks: marks, flash: FL[0],
      onToggle: phase === 'morgen' ? toggle(st.today, tgMorningLists(st, st.today), STEPKEY.morgen) : (phase === 'abend' ? toggle(st.today, tgEveningLists(st, st.today), STEPKEY.abend) : toggle(st.today, null)),
      onMark: mark, onLeave: onLeave, onAction: onAction, onTraining: toTraining,
      onAlarm: function () { var at = alarm.at != null ? alarm.at : st.routines.alarm; AL[1]({ set: true, at: at }); flash('sleep', true); say(nb('Wecker ' + tgClock(at) + ' für ' + (st.days[st.today + 1] ? st.days[st.today + 1].short : 'morgen') + ' gestellt')); },
      onAlarmStep: function (dir) { AL[1](function (a) { return { set: a.set, at: ((a.at != null ? a.at : st.routines.alarm) + dir * 15 + 1440) % 1440 }; }); vibrate(5); },
      onOpenEvent: openEvent, onCalendar: function (el) { pushPage('calendar', {}, el); }, onRoutines: function (el) { pushPage('routines', {}, el); },
      onNew: function (kind) { open('new', { kind: kind, day: st.today }); },
      onSim: function () { SIM[1](!SIM[0]); }, onSimPick: simPick,
      isTaskDone: taskDone,
      onTask: function (id, v) { var n = assign({}, over); n[st.today + ':' + id] = v; OV[1](n); vibrate(v ? 12 : 6); },
      onTaskDone: function (id) { var n = assign({}, over); n[st.today + ':' + id] = true; OV[1](n); vibrate(12); },
      onTaskLater: function (t) {
        upd(function (n) { n.tasks.forEach(function (x) { if (x.id === t.id) x.later = true; }); }); vibrate(8);
        say(nb(t.text + ' · auf ' + (st.days[st.today + 1] ? st.days[st.today + 1].short : 'morgen')), function () { upd(function (n) { n.tasks.forEach(function (x) { if (x.id === t.id) x.later = false; }); }); TS[1](null); });
      },
      onAddTask: function (t) { upd(function (n) { n.tasks = [{ id: 'tn' + Date.now(), text: t }].concat(n.tasks); }); vibrate(8); }
    };
    function taskDone(id) { var k = st.today + ':' + id; if (over[k] != null) return over[k]; var t = st.tasks.filter(function (x) { return x.id === id; })[0]; return !!(t && t.doneAt != null && t.doneAt <= now); }

    return h(React.Fragment, null,
      h('div', { ref: tabRef, className: 'ng-trarea ng-tgarea', style: { display: p.visible === false ? 'none' : undefined } },
        h('div', { className: 'ng-trscroll', onScroll: function (e) { var y = e.currentTarget.scrollTop; sc[1](y > 46); if (p.onScroll) p.onScroll(y); } },
          h('div', { className: 'ng-trcol' }, h(DayTab, tabP))),
        h('div', { className: 'ng-tredge', 'aria-hidden': 'true', style: { opacity: sc[0] ? 1 : 0 } }),
        h('span', { className: 'headline ng-trinl', 'aria-hidden': 'true', style: { opacity: sc[0] ? 1 : 0 } }, 'Tag'),
        SIM[0] ? h('div', { className: 'ng-tg-simscrim', onClick: function () { SIM[1](false); } }) : null),
      pages.map(renderPage),
      win && content ? h('div', { ref: winRef, className: cx('ng-trwin ng-tgwin', closing && 'is-closing') }, h(WinStage, { k: win.screen, tr: win.tr }, content)) : null,
      toast && p.visible !== false ? h('div', { key: toast.id, className: cx('ng-nutoast ng-glass', (windowOpen || anyPage) && 'is-high'), role: 'status' },
        h(Icon, { name: 'check', size: 16, strokeWidth: 2.4 }), h('span', { className: 'callout ng-nutoast-text' }, toast.text),
        toast.undo ? h('button', { type: 'button', className: 'ng-textbtn callout', onClick: toast.undo }, 'Rückgängig') : null) : null,
      h(ConfirmDialog, {
        open: !!dialog, title: dialog ? dialog.title : '', text: dialog ? dialog.text : '', destructive: dialog && dialog.kind === 'delete',
        cancelLabel: dialog && dialog.kind === 'leave' ? 'Zurück' : 'Abbrechen', confirmLabel: dialog && dialog.kind === 'leave' ? 'Trotzdem los' : 'Löschen',
        onCancel: function () { DLG[1](null); },
        onConfirm: function () {
          var dg = dialog;
          if (dg.kind === 'leave') dg.go();
          else if (dg.kind === 'delete') {
            var snap = clone(st.events);
            upd(function (n) { n.events = n.events.filter(function (x) { return x.id !== dg.ev.id; }); });
            DLG[1](null); closePage(dg.pageId);
            say(dg.ev.title + ' gelöscht', function () { upd(function (n) { n.events = snap; }); TS[1](null); });
          }
        }
      }));
  }
  /* ========== /Tag ========== */

  var api = {
    Plasma: Plasma, Icon: Icon, AiOrb: AiOrb, Eyebrow: Eyebrow, MetricCard: MetricCard, LoadBars: LoadBars,
    StageBar: StageBar, HourBars: HourBars, GoalCurve: GoalCurve, TrendChart: TrendChart, RecoveryDial: RecoveryDial, StatusPill: StatusPill,
    InsightRow: InsightRow, PlayButton: PlayButton, SlideToConfirm: SlideToConfirm, SessionCard: SessionCard, FactorRow: FactorRow,
    GlassButton: GlassButton, GlassGroup: GlassGroup, TabBar: TabBar, LiveActivity: LiveActivity, Sheet: Sheet,
    RangeIndicator: RangeIndicator, VitalsCard: VitalsCard, DetailHeader: DetailHeader, ZoomTransition: ZoomTransition,
    ZoneScale: ZoneScale, ScoreComposition: ScoreComposition, DeviationGauge: DeviationGauge, ScoreBreakdown: ScoreBreakdown,
    ScoreHistory: ScoreHistory, ScoreCurve: ScoreCurve, InfoList: InfoList, RecoveryPage: RecoveryPage, recoveryZones: RECOVERY_ZONES,
    NightCurve: NightCurve, SleepWindows: SleepWindows, Disclosure: Disclosure, SleepPage: SleepPage, sleepZones: SLEEP_ZONES,
    TrainingArea: TrainingArea, TrainingTab: TrainingTab, TodayCard: TodayCard, TodayStage: TodayStage, SessionShape: SessionShape, WeekMedals: WeekMedals, GoalJourney: GoalJourney, MomentCard: MomentCard, TabStage: TabStage, AyriButton: AyriButton, AyriChat: AyriChat, LaunchSequence: LaunchSequence, MorningTour: MorningTour, FeelScale: FeelScale, SayLine: SayLine, TourQuestion: TourQuestion, TourChips: TourChips, HeadNote: HeadNote, Settings: Settings, SetGroup: SetGroup, SetRow: SetRow, TabDial: TabDial, WeekDial: WeekDial, WeekCard: WeekCard, TodayFold: TodayFold, DetectedNote: DetectedNote, WeekStrip: WeekStrip, GoalCard: GoalCard, PhaseBar: PhaseBar, DetectedBanner: DetectedBanner, WorkoutRow: WorkoutRow, TypeIcon: TypeIcon, Segmented: Segmented, ChipRow: ChipRow, Stepper: Stepper, Toggle: Toggle, OptionRow: OptionRow, HoldButton: HoldButton, SensorPill: SensorPill, StartPicker: StartPicker, CardioSetup: CardioSetup, MapPreview: MapPreview, GoalBanner: GoalBanner, Countdown: Countdown, CardioLive: CardioLive, ZoneMeter: ZoneMeter, ZoneTimes: ZoneTimes, RouteMap: RouteMap, SplitList: SplitList, HeartBeat: HeartBeat, LiveTile: LiveTile, Spark: Spark, StrengthLive: StrengthLive, SetTable: SetTable, ExercisePicker: ExercisePicker, WorkoutSummary: WorkoutSummary, RpeScale: RpeScale, KeyStats: KeyStats, ConfirmDialog: ConfirmDialog, AiNote: AiNote, GoalReview: GoalReview, UnitRow: UnitRow, GoalForm: GoalForm, MonthGrid: MonthGrid, GoalPlanLoading: GoalPlanLoading, GoalPlan: GoalPlan, PlanWeeks: PlanWeeks, EventDayCard: EventDayCard, GoalResultCard: GoalResultCard, WeekPrompt: WeekPrompt, WorkoutsPage: WorkoutsPage, WeekSummary: WeekSummary, WorkoutDetail: WorkoutDetail, EffectMeter: EffectMeter, ExerciseDetail: ExerciseDetail, DevelopmentPage: DevelopmentPage, StackBars: StackBars, TemplatesPage: TemplatesPage, AdoptSheet: AdoptSheet, LogPage: LogPage, SectionHead: SectionHead, EmptyState: EmptyState, WinHead: WinHead,
    workoutTypes: TYPE_META, hrZoneNames: HR_ZONE_NAMES, formatSeconds: fmtSec, formatPace: fmtPace,
    LoadDay: LoadDay, LoadZones: LoadZones, LoadSplit: LoadSplit, LoadHistory: LoadHistory, LoadCurve: LoadCurve, LoadPage: LoadPage,
    strainFromLoad: strainFromLoad, zonesLoad: zonesLoad, loadTarget: loadTarget, heartZones: HR_ZONES,
    formatDuration: fmtDur, formatClock: fmtClock,
    NutritionArea: NutritionArea, NutritionTab: NutritionTab, EnergyBar: EnergyBar, MacroTrio: MacroTrio, MacroSplit: MacroSplit, MacroRows: MacroRows, WaterGlasses: WaterGlasses, MealRow: MealRow, DayStrip: DayStrip, WeekBars: WeekBars, KcalBars: KcalBars, FoodRow: FoodRow, LogWindow: LogWindow, FoodDetail: FoodDetail, CameraView: CameraView, AiResult: AiResult, TextLog: TextLog, QuickAdd: QuickAdd, RecipeForm: RecipeForm, MealPage: MealPage, NutrientsPage: NutrientsPage, HistoryPage: HistoryPage, GoalsForm: GoalsForm, WeightForm: WeightForm,
    nutrition: { db: nuDb, sum: nuSum, ofItem: nuOfItem, name: nuName, portion: nuPortion, base: nuBase, dayGoal: nuDayGoal, targets: nuTargets, model: nuModel, week: nuWeek, history: nuHistory, macros: NU_MACROS, presets: NU_PRESETS },
    DayArea: DayArea, DayTab: DayTab, CheckRow: TgCheck, Checklist: TgChecklist, RoutineProgress: TgProgress, WeekScroller: TgDayStrip, DayTimeline: TgTimeline, SwapStage: TgSwap, PlaceMap: TgMap, EventPage: TgEventPage, CalendarPage: TgCalendarPage, RoutinesPage: TgRoutinesPage, NewEntry: TgNew, EditList: TgEditList, TaskList: TgTasks, TomorrowCard: TgTomorrow, DayDial: TgDayDial, DaySteps: TgSteps, Planner: TgPlanner, AgendaCard: TgAgenda, DayDone: TgDayDone,
    day: { clock: tgClock, duration: tgDur, events: tgEvents, leave: tgLeave, phase: tgAutoPhase, morning: tgMorningLists, evening: tgEveningLists, isDone: tgIsDone },
    tones: { gold: TONES.gold.plasma, jade: TONES.jade.plasma, copper: TONES.copper.plasma, moon: TONES.moon.plasma, leaf: TONES.leaf.plasma, dawn: TONES.dawn.plasma, alert: TONES.alert.plasma }
  };
  window.Nachtgold = assign(window.Nachtgold || {}, api);
})();
