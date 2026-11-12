import type * as React from 'react';

/** Die Tonfarben (jede Messgröße hat genau eine; leaf ist Ernährung, dawn der Morgen im Tab Tag) und alert für Werte außerhalb des Normalbereichs. */
export type Tone = 'gold' | 'jade' | 'copper' | 'moon' | 'leaf' | 'dawn' | 'alert';

export type IconName =
  | 'heute' | 'koerper' | 'training' | 'ernaehrung' | 'tag' | 'kalender' | 'plus' | 'chevron' | 'chevron-down'
  | 'close' | 'check' | 'clock' | 'search' | 'back' | 'info' | 'play' | 'pause' | 'stop'
  | 'run' | 'bike' | 'walk' | 'swim' | 'bolt' | 'lotus' | 'dots' | 'heart' | 'heart-fill' | 'lock' | 'minus' | 'flag'
  | 'swap' | 'mic' | 'trash' | 'edit' | 'repeat' | 'trophy' | 'pin' | 'grip'
  | 'camera' | 'barcode' | 'glass' | 'star' | 'star-fill' | 'sunrise' | 'sun' | 'moon' | 'apple' | 'scale' | 'sliders' | 'copy' | 'bookmark'
  | 'rain' | 'bag' | 'alarm' | 'bed' | 'video' | 'bell' | 'route' | 'list' | 'arrow';

export interface PlasmaProps {
  /** Grundfarbe als #rrggbb; wechselt weich (ca. 1 s). Vorrang vor tone. */
  color?: string;
  /** Kurzform für die Plasma-Töne: gold (Ruhe), jade, copper (Training), moon. */
  tone?: Tone;
  /** Fließgeschwindigkeit, 1 = Ruhe, 2.3 = laufendes Training, 0.55 = Blatt offen. */
  speed?: number;
  /** Helligkeit, 1 = Standard. */
  intensity?: number;
  /** Deckkraft 0–1, z. B. beim Scrollen auf 0.5 senken. */
  opacity?: number;
  /** Kippt und glüht unter dem Zeiger. Standard true. */
  interactive?: boolean;
  /** Herzschlag-Puls (beim laufenden Training). */
  pulse?: boolean;
  /** Zusätzliche Neigung (Radiant), z. B. scrollY * 0.00045. */
  tilt?: number;
  /** Render-Auflösung 0.3–1, Standard 0.62. */
  quality?: number;
  className?: string;
  style?: React.CSSProperties;
}
export declare function Plasma(props: PlasmaProps): React.ReactElement;

export interface IconProps { name: IconName; size?: number; strokeWidth?: number; label?: string; className?: string; style?: React.CSSProperties }
export declare function Icon(props: IconProps): React.ReactElement;

export interface AiOrbProps { size?: number; className?: string; style?: React.CSSProperties }
export declare function AiOrb(props: AiOrbProps): React.ReactElement;

export interface EyebrowProps { tone?: Tone; /** Name im Zoom-Übergang. */ zoom?: string; children?: React.ReactNode; className?: string; style?: React.CSSProperties }
export declare function Eyebrow(props: EyebrowProps): React.ReactElement;

export interface MetricCardProps {
  tone?: Tone;
  label: string;
  value: React.ReactNode;
  unit?: string;
  caption?: React.ReactNode;
  /** 'l' für breite Karten (metric-l), sonst metric. */
  size?: 'm' | 'l';
  height?: number;
  /** Macht die Karte zum Knopf (öffnet ein Blatt oder eine Bereichsseite); event.currentTarget ist die Quelle. */
  onPress?: (event: React.MouseEvent<HTMLButtonElement>) => void;
  /** Karte als Quelle eines Zoom-Übergangs: Label, Wert und Untertitel fliegen (title, value, caption). */
  zoom?: boolean;
  ariaLabel?: string;
  /** Visualisierung unten in der Karte: LoadBars, StageBar, TrendChart. */
  children?: React.ReactNode;
  className?: string;
  style?: React.CSSProperties;
}
export declare function MetricCard(props: MetricCardProps): React.ReactElement;

export interface LoadBarsProps { values: number[]; target?: [number, number]; max?: number; height?: number; tone?: Tone; delay?: number; label?: string; className?: string }
export declare function LoadBars(props: LoadBarsProps): React.ReactElement;

export interface Stage { label: string; value: number; duration?: string; color?: string }
/** Der Tag in Stunden bis jetzt; die letzte Zahl ist die laufende Stunde. */
export interface HourBarsProps { values: number[]; hours?: number; max?: number; height?: number; tone?: Tone; delay?: number; label?: string; className?: string }
export declare function HourBars(props: HourBarsProps): React.ReactElement;
/** Tagessumme bis jetzt gegen eine Ziellinie (z. B. Schritte). */
export interface GoalCurveProps { values: number[]; goal?: number; nowHour?: number; hours?: number; height?: number; tone?: Tone; delay?: number; label?: string; className?: string }
export declare function GoalCurve(props: GoalCurveProps): React.ReactElement;
export interface StageBarProps { stages: Stage[]; legend?: boolean; height?: number; delay?: number; /** Sofort gefüllt. */ instant?: boolean; /** Name im Zoom-Übergang (auf der Leiste). */ zoom?: string; className?: string }
export declare function StageBar(props: StageBarProps): React.ReactElement;

export interface TrendChartProps {
  values: number[];
  labels?: string[];
  average?: number;
  unit?: string;
  tone?: Tone;
  width?: number;
  height?: number;
  min?: number;
  max?: number;
  /** Nachkommastellen für Schild, Ø-Label und aria-label (deutsches Komma). */
  decimals?: number;
  /** Eigene Formatierung, z. B. mit Vorzeichen. Vorrang vor decimals. */
  format?: (value: number) => string;
  /** Normalbereich [unten, oben]: helles Band; Linienteile außerhalb werden alert-light. */
  band?: [number, number];
  /** Schild beim Abfahren zeigen (Standard true). Aus, wenn die Karte den Wert selbst spiegelt. */
  tooltip?: boolean;
  /** Sofort fertig gezeichnet, ohne Eintritt (Ziel eines Zoom-Übergangs). */
  instant?: boolean;
  delay?: number;
  /** Dauer des Zeichnens in ms (Standard 1700 = dur-draw). */
  drawMs?: number;
  /** Index beim Scrubben, -1 beim Loslassen. */
  onScrub?: (index: number) => void;
  /** Name im Zoom-Übergang (data-zoom). */
  zoom?: string;
  label?: string;
  className?: string;
  style?: React.CSSProperties;
}
export declare function TrendChart(props: TrendChartProps): React.ReactElement;

export interface RecoveryDialProps {
  value?: number; max?: number; tone?: Tone; label?: string; delta?: string; size?: number;
  /** Klick-Ereignis; event.currentTarget ist die Quelle für ZoomTransition. */
  onPress?: (event: React.MouseEvent<HTMLButtonElement>) => void;
  /** Sofort fertig ohne Aufleuchten und Hochzählen (Ziel eines Übergangs). */
  instant?: boolean;
  /** Name im Zoom-Übergang, z. B. "dial". */
  zoom?: string;
  className?: string; style?: React.CSSProperties;
}
export declare function RecoveryDial(props: RecoveryDialProps): React.ReactElement;

export interface StatusPillProps { tone?: Tone; icon?: 'bars' | 'none'; children?: React.ReactNode; className?: string; style?: React.CSSProperties }
export declare function StatusPill(props: StatusPillProps): React.ReactElement;

export interface InsightRowProps { title?: string; text: string; detail: React.ReactNode; open?: boolean; defaultOpen?: boolean; onToggle?: (open: boolean) => void; className?: string; style?: React.CSSProperties }
export declare function InsightRow(props: InsightRowProps): React.ReactElement;

export interface PlayButtonProps { playing?: boolean; onPress?: () => void; size?: number; label?: string; className?: string; style?: React.CSSProperties }
export declare function PlayButton(props: PlayButtonProps): React.ReactElement;

export interface SessionPhase { name: string; detail: string; minutes: number; main?: boolean }
export interface SessionTick { phase: number; rep: number; elapsed: number; progress: number }
export interface SessionCardProps {
  label?: string;
  title?: string;
  meta?: string;
  phases?: SessionPhase[];
  reps?: number;
  /** Zeitraffer im Prototyp: 30 = eine Sekunde zeigt 30 Sekunden. */
  timeScale?: number;
  paused?: boolean;
  onStart?: () => void;
  onStop?: (finished: boolean) => void;
  onTick?: (tick: SessionTick) => void;
  /** Wie weit der Schieber gezogen ist (0–1), z. B. um das Plasma aufzuheizen. */
  onSlide?: (progress: number) => void;
  startLabel?: string;
  stopLabel?: string;
  className?: string;
  style?: React.CSSProperties;
}
export declare function SessionCard(props: SessionCardProps): React.ReactElement;

export interface SlideToConfirmProps {
  /** start: Knopf links, nach rechts schieben. end: Knopf rechts, nach links schieben. */
  side?: 'start' | 'end';
  label?: string;
  /** Icon am Startende (Standard play) und am anderen Ende (Standard stop). */
  icon?: IconName;
  endIcon?: IconName;
  ariaLabel?: string;
  onConfirm?: () => void;
  /** 0–1 während des Ziehens, 0 nach Loslassen oder Bestätigen. */
  onProgress?: (progress: number) => void;
  /** Anteil des Wegs, ab dem der Knopf einrastet (Standard 0,86). */
  threshold?: number;
  disabled?: boolean;
  className?: string;
  style?: React.CSSProperties;
}
export declare function SlideToConfirm(props: SlideToConfirmProps): React.ReactElement;

export interface FactorRowProps { name: string; value: string; ratio: number; tone?: Tone; active?: boolean; delay?: number; stagger?: number; className?: string; style?: React.CSSProperties }
export declare function FactorRow(props: FactorRowProps): React.ReactElement;

export interface GlassButtonProps { label: string; icon?: IconName; size?: number; onPress?: () => void; children?: React.ReactNode; className?: string; style?: React.CSSProperties }
export declare function GlassButton(props: GlassButtonProps): React.ReactElement;

export interface GlassGroupItem { label: string; icon?: IconName; content?: React.ReactNode; onPress?: () => void }
export interface GlassGroupProps { items: GlassGroupItem[]; label?: string; children?: React.ReactNode; className?: string; style?: React.CSSProperties }
export declare function GlassGroup(props: GlassGroupProps): React.ReactElement;

export interface Tab { label: string; icon: IconName }
export interface TabBarProps { tabs?: Tab[]; value?: number; defaultValue?: number; onChange?: (index: number) => void; /** Tabs mit Punkt, z. B. [1] (Training), solange ein erkanntes Training offen ist. Tabs: 0 Heute, 1 Training, 2 Ernährung, 3 Tag. */ dots?: number[]; label?: string; className?: string; style?: React.CSSProperties }
export declare function TabBar(props: TabBarProps): React.ReactElement;

export interface LiveActivityProps { visible?: boolean; title: string; subtitle?: string; progress?: number; badge?: string; paused?: boolean; onTogglePause?: () => void; className?: string; style?: React.CSSProperties }
export declare function LiveActivity(props: LiveActivityProps): React.ReactElement;

export interface SheetProps {
  open: boolean;
  onClose: () => void;
  tone?: Tone;
  label: string;
  title?: string;
  value?: React.ReactNode;
  unit?: string;
  /** AyriAI-Satz im Hinweisblock. */
  note?: React.ReactNode;
  height?: number;
  children?: React.ReactNode;
  className?: string;
  style?: React.CSSProperties;
}
export declare function Sheet(props: SheetProps): React.ReactElement;

export interface RangeIndicatorProps {
  value: number;
  /** Normalbereich. Außerhalb wird der Punkt alert und pulsiert. */
  low: number;
  high: number;
  /** Skala der Rille. */
  min: number;
  max: number;
  /** 's' (6 px, Listenzeile) oder 'l' (8 px, Detailseite). */
  size?: 's' | 'l';
  /** Grenzwerte unter dem Balken. */
  labels?: boolean;
  decimals?: number;
  format?: (value: number) => string;
  /** Punktfarbe im Bereich; Standard ink. */
  tone?: Tone;
  unit?: string;
  /** Name der Messgröße fürs aria-label. */
  name?: string;
  instant?: boolean;
  delay?: number;
  /** Versatz in einer Liste (ms). */
  stagger?: number;
  zoom?: string;
  label?: string;
  className?: string;
  style?: React.CSSProperties;
}
export declare function RangeIndicator(props: RangeIndicatorProps): React.ReactElement;

/** Ein Vitalwert, wie VitalsCard und DetailHeader ihn erwarten. */
export interface VitalItem {
  key: string;
  label: string;
  value: number;
  unit?: string;
  decimals?: number;
  /** Mit Vorzeichen (+0,2, −0,1, ±0,0), z. B. Abweichungen. */
  signed?: boolean;
  format?: (value: number) => string;
  low: number;
  high: number;
  min: number;
  max: number;
  /** Ton der Grafik; außerhalb des Bereichs übernimmt alert. */
  tone?: Tone;
  /** Verlauf, letzter Wert = value. */
  series?: number[];
  labels?: string[];
  average?: number;
  /** Zeitraum über dem Graphen, Standard „Letzte 12 Nächte“. */
  period?: string;
  statusHigh?: string;
  statusLow?: string;
}
export interface VitalsCardProps {
  items: VitalItem[];
  title?: string;
  /** Standard: „5 von 6 im Normalbereich“, aus den Werten gezählt. */
  caption?: string;
  /** Rechts oben, z. B. „Letzte Nacht“. */
  meta?: string;
  /** Offene Zeile (key) oder null; gesetzt = kontrolliert. */
  open?: string | null;
  defaultOpen?: string | null;
  onToggle?: (key: string | null) => void;
  /** Das i einer offenen Zeile: key und die Zeile als Quelle für ZoomTransition. */
  onInfo?: (key: string, row: HTMLElement, event: React.MouseEvent) => void;
  delay?: number;
  className?: string;
  style?: React.CSSProperties;
}
export declare function VitalsCard(props: VitalsCardProps): React.ReactElement;

export interface DetailHeaderProps {
  item: VitalItem;
  /** Kleine Zeile über dem Titel, z. B. „Vitalwerte · letzte Nacht“. */
  kicker?: string;
  /** AyriAI-Satz unter dem Graphen. */
  note?: React.ReactNode;
  okLabel?: string;
  width?: number;
  children?: React.ReactNode;
  className?: string;
  style?: React.CSSProperties;
}
export declare function DetailHeader(props: DetailHeaderProps): React.ReactElement;

export type ZoomPhase = 'closed' | 'opening' | 'open' | 'closing';
export interface ZoomTransitionProps {
  open: boolean;
  /** Element, aus dem die Seite wächst (Ref oder Getter). Kinder mit data-zoom fliegen zu ihren Partnern. */
  sourceRef: React.RefObject<HTMLElement> | (() => HTMLElement | null);
  /** Ebene, die zurückweicht (auf 0,95 und rund). */
  behindRef?: React.RefObject<HTMLElement>;
  /** Zurück, Esc oder Wischen: der Aufrufer setzt open auf false. */
  onClose: () => void;
  onPhase?: (phase: ZoomPhase) => void;
  onClosed?: () => void;
  /** aria-label der Seite. */
  label?: string;
  backLabel?: string;
  bodyStyle?: React.CSSProperties;
  /** Titel, der beim Scrollen in die Leiste einblendet (mit Scroll-Kante). */
  title?: string;
  /** Seite scrollt selbst (Scrollbereich mit data-zoom-scroll), kein Innenabstand. */
  scroll?: boolean;
  /** Inhalt der Detailseite. Elemente mit .ng-zoom-in blenden gestaffelt ein. */
  children?: React.ReactNode;
  className?: string;
}
export declare function ZoomTransition(props: ZoomTransitionProps): React.ReactElement | null;

export interface Zone { from: number; to: number; label: string; range?: string; tone?: 'low' | 'mid' | 'high'; color?: string }
export interface ZoneScaleProps { value: number; zones?: Zone[]; normal?: number; normalLabel?: string; max?: number; instant?: boolean; delay?: number; label?: string; className?: string; style?: React.CSSProperties }
export declare function ZoneScale(props: ZoneScaleProps): React.ReactElement;

export interface ScorePart {
  key: string;
  label: string;
  tone?: Tone;
  /** Gewicht 0–1 (HRV 0.5, Schlaf 0.3, Ruhepuls 0.2). */
  weight?: number;
  /** Teilwert 0–100 aus der S-Kurve. */
  score?: number;
  /** Punkte = Teilwert × Gewicht; ScoreBreakdown rechnet sie selbst. */
  points?: number;
  /** Abweichung in üblichen Schwankungen, ausgerichtet auf „gut“. Ohne z zeigt die Zeile value als Score. */
  z?: number;
  value?: number;
  unit?: string;
  decimals?: number;
  /** Zeile unter dem Namen, z. B. „71 ms · Basis 62 ms“. */
  sub?: string;
  /** Urteil in Worten rechts in der ruhigen Zeile, z. B. „etwas besser als üblich“. */
  verdict?: string;
  /** Ton des Urteils, wenn es auffallen soll (z. B. copper für „später als sonst“); sonst ink-soft. */
  verdictTone?: Tone;
  detail?: string;
  series?: number[];
  labels?: string[];
  /** Band „üblich“ im Graphen: Basis ± Streuung. */
  band?: [number, number];
  bandLabel?: string;
  average?: number;
  period?: string;
  /** Heute keine Daten: Zeile ohne Punkte, Gewichte der anderen werden hochgerechnet. */
  missing?: boolean;
  /** Eigene Farbe statt Ton (Punkt, Abschnitt, Skala). */
  color?: string;
  /** Marke in der Skala (Score-Modus), z. B. üblicher Teilwert. */
  normal?: number;
  /** Anzeige im Graphen, z. B. Minuten als 7:42. */
  format?: (value: number) => string;
}
export interface ScoreDeduction {
  key: string;
  label: string;
  /** Negativ, z. B. -5. */
  points: number;
  /** Wie weit über dem Schnitt, Schwelle und Skalenende. */
  over: number;
  threshold: number;
  scaleMax?: number;
  tone?: Tone;
  sub?: string;
  detail?: string;
  series?: number[];
  labels?: string[];
  band?: [number, number];
  bandLabel?: string;
  average?: number;
  unit?: string;
  decimals?: number;
}
export interface ScoreCheck { label: string; value: string }

export interface ScoreCompositionProps { parts: ScorePart[]; deductions?: ScoreDeduction[]; total?: number; normal?: number; normalLabel?: string; max?: number; /** Ohne 0 und 100 unter dem Balken. */ quiet?: boolean; focus?: string | null; instant?: boolean; delay?: number; className?: string; style?: React.CSSProperties }
export declare function ScoreComposition(props: ScoreCompositionProps): React.ReactElement;

export interface DeviationGaugeProps {
  mode?: 'z' | 'score' | 'threshold';
  value: number;
  tone?: Tone;
  /** z: halbe Breite der Skala in Schwankungen (Standard 2,5). */
  span?: number;
  /** score: Marke (Standard 70). */
  normal?: number;
  /** Füllfarbe statt Ton. */
  color?: string;
  /** threshold: Schwelle und Skalenende. */
  threshold?: number;
  max?: number;
  instant?: boolean;
  delay?: number;
  label?: string;
  zoom?: string;
  className?: string;
  style?: React.CSSProperties;
}
export declare function DeviationGauge(props: DeviationGaugeProps): React.ReactElement;

export interface ScoreBreakdownProps {
  parts: ScorePart[];
  deductions?: ScoreDeduction[];
  checks?: ScoreCheck[];
  checksLabel?: string;
  /** Ergebnis aus der App; ohne Angabe Summe der Punkte plus Abzüge, ohne Daten 50. */
  total?: number;
  title?: string;
  caption?: string;
  summary?: React.ReactNode;
  totalLabel?: string;
  tone?: Tone;
  normal?: number;
  normalLabel?: string;
  /** Standard true: Zeilen mit Urteil in Worten, Zahlen erst aufgeklappt, keine Rechenzeile. false zeigt Gewicht, Teilwert, Punkte und die Rechnung. */
  quiet?: boolean;
  defaultOpen?: string | null;
  delay?: number;
  className?: string;
  style?: React.CSSProperties;
}
export declare function ScoreBreakdown(props: ScoreBreakdownProps): React.ReactElement;

export interface ScoreHistoryProps { values: number[]; labels?: string[]; zones?: Zone[]; normal?: number; normalLabel?: string; avgLabel?: string; /** Nur „22 von 30 Tagen hoch“; Datum und Wert erst beim Abfahren. */ quiet?: boolean; /** Zähleinheit im ruhigen Kopf, Standard „Tagen“. */ unitLabel?: string; height?: number; title?: string; caption?: string; instant?: boolean; delay?: number; className?: string; style?: React.CSSProperties }
export declare function ScoreHistory(props: ScoreHistoryProps): React.ReactElement;

export interface CurveMarker { label: string; z: number; score?: number; tone?: Tone; place?: 'nw' | 'se' | 'n' | 's' }
export interface ScoreCurveProps {
  markers?: CurveMarker[];
  /** Punkte [Abweichung, Teilwert], durch die die Kurve monoton läuft. */
  anchors?: [number, number][];
  span?: number; height?: number; normal?: number;
  worseLabel?: string; usualLabel?: string; betterLabel?: string;
  instant?: boolean; delay?: number; label?: string; className?: string; style?: React.CSSProperties;
}
export declare function ScoreCurve(props: ScoreCurveProps): React.ReactElement;

export interface InfoListProps { items: { label: string; value: React.ReactNode }[]; title?: string; note?: React.ReactNode; className?: string; style?: React.CSSProperties }
export declare function InfoList(props: InfoListProps): React.ReactElement;

export interface RecoveryData {
  title?: string;
  kicker?: string;
  score: number;
  normal?: number;
  delta?: string;
  summary?: string;
  parts: ScorePart[];
  deductions?: ScoreDeduction[];
  checks?: ScoreCheck[];
  history?: number[];
  historyLabels?: string[];
  curveMarkers?: CurveMarker[];
  /** Ein Satz unter dem Zifferblatt: was der Wert heute bedeutet. */
  lead?: string;
  curveLead?: string;
  explainTitle?: string;
  rules?: string[];
  /** Eine Fußzeile: Quelle, Basis, Zeitpunkt. */
  foot?: string;
}
export interface RecoveryPageProps { data: RecoveryData; dialSize?: number; delay?: number; className?: string; style?: React.CSSProperties }
export declare function RecoveryPage(props: RecoveryPageProps): React.ReactElement;

/** Phase und Minuten, in Reihenfolge der Nacht. */
export type SleepSegment = ['wach' | 'kern' | 'tief' | 'rem', number];
export interface NightCurveProps { bed: string; segments: SleepSegment[]; height?: number; zoom?: string; instant?: boolean; delay?: number; className?: string; style?: React.CSSProperties }
export declare function NightCurve(props: NightCurveProps): React.ReactElement;
export interface DisclosureProps { title: string; defaultOpen?: boolean; children?: React.ReactNode; className?: string; style?: React.CSSProperties }
export declare function Disclosure(props: DisclosureProps): React.ReactElement;
export interface SleepNight { label: string; bed: string; wake: string }
export interface SleepWindowsProps { nights: SleepNight[]; from?: string; hours?: number; rowHeight?: number; title?: string; /** Ersetzt den Satz „Meist gehst du um 22:44 ins Bett. Heute 28 Minuten später.“ */ sentence?: string; instant?: boolean; delay?: number; className?: string; style?: React.CSSProperties }
export declare function SleepWindows(props: SleepWindowsProps): React.ReactElement;
export interface SleepData {
  title?: string; kicker?: string; score: number; normal?: number; zones?: Zone[];
  bed: string; segments: SleepSegment[]; stages: Stage[];
  /** Ein Satz unter der Schlafdauer: wie die Nacht war. */
  lead?: string;
  summary?: string; parts: ScorePart[]; deductions?: ScoreDeduction[]; checks?: ScoreCheck[];
  windows?: SleepNight[]; history?: number[]; historyLabels?: string[];
  explainTitle?: string; explainLead?: string; rules?: string[];
  /** Eine Fußzeile: Quelle und Zeitpunkt. */
  foot?: string;
}
/** Pulszone 1–5 und Zeitspanne, z. B. ['8:24', '8:29', 3]. */
export type LoadSegment = [string, string, 1 | 2 | 3 | 4 | 5];
export interface LoadWorkout { label: string; from: string; to: string; /** Minuten je Zone 1–5. */ zones: number[]; /** Eigene Belastung; ohne Angabe aus zones gerechnet. */ strain?: number }
export interface LoadDayProps { segments: LoadSegment[]; now?: string; target?: [number, number]; workouts?: LoadWorkout[]; max?: number; height?: number; zoom?: string; instant?: boolean; delay?: number; className?: string; style?: React.CSSProperties }
export declare function LoadDay(props: LoadDayProps): React.ReactElement;
export interface LoadZonesProps { minutes: number[]; maxHr: number; estimated?: boolean; lead?: React.ReactNode; title?: string; onAdjust?: () => void; adjustLabel?: string; delay?: number; className?: string; style?: React.CSSProperties }
export declare function LoadZones(props: LoadZonesProps): React.ReactElement;
export interface LoadSplitProps { minutes: number[]; workouts: LoadWorkout[]; lead?: React.ReactNode; title?: string; delay?: number; className?: string; style?: React.CSSProperties }
export declare function LoadSplit(props: LoadSplitProps): React.ReactElement;
export interface LoadHistoryProps { values: number[]; targets?: [number, number][]; target?: [number, number]; labels?: string[]; partial?: boolean; max?: number; height?: number; title?: string; caption?: string; unitLabel?: string; instant?: boolean; delay?: number; className?: string; style?: React.CSSProperties }
export declare function LoadHistory(props: LoadHistoryProps): React.ReactElement;
export interface LoadCurveProps { load: number; target?: [number, number]; maxLoad?: number; height?: number; instant?: boolean; delay?: number }
export declare function LoadCurve(props: LoadCurveProps): React.ReactElement;
export interface LoadData {
  title?: string; kicker?: string;
  /** Belastung 0–21; ohne Angabe aus zones gerechnet. */
  value?: number;
  /** Erholung des Tages: bestimmt Zielbereich und Kapsel. */
  recovery?: number; target?: [number, number];
  lead?: string; now?: string;
  segments: LoadSegment[];
  /** Minuten je Zone 1–5 für den Tag. */
  zones: number[];
  workouts?: LoadWorkout[];
  maxHr: number; maxHrEstimated?: boolean;
  zonesLead?: string; splitLead?: string;
  history?: number[]; historyTargets?: [number, number][]; historyLabels?: string[]; partialToday?: boolean;
  explainTitle?: string; explainLead?: string; rules?: string[]; foot?: string;
}
export interface LoadPageProps { data: LoadData; onAdjustMaxHr?: () => void; curveHeight?: number; delay?: number; className?: string; style?: React.CSSProperties }
export declare function LoadPage(props: LoadPageProps): React.ReactElement;
export interface SleepPageProps { data: SleepData; curveHeight?: number; delay?: number; className?: string; style?: React.CSSProperties }
export declare function SleepPage(props: SleepPageProps): React.ReactElement;

/* ========== Training (siehe Training.md) ========== */
type Base = { className?: string; style?: React.CSSProperties };
export type WorkoutType = 'run' | 'bike' | 'walk' | 'swim' | 'hiit' | 'mobility' | 'strength' | 'other';
export type SensorState = 'connected' | 'connecting' | 'lost' | 'none' | 'ready' | 'weak' | 'searching' | 'off';
export interface WeekDay { d: string; state: 'done' | 'missed' | 'planned' | 'today' | 'free'; title?: string; /** Ziel-Einheit (Punkt) */ key?: boolean }
export interface TrainingWeek { label: string; done: number; goal: number; paused?: boolean; streak?: number; days: WeekDay[] }
export interface Phase { name: string; weeks: number }
export interface TrainingGoal { key: 'run' | 'strength' | 'custom'; kind: 'run' | 'strength' | 'custom'; event?: string; date?: string; dateLong?: string; days?: number; title: string; target?: string; start?: string; phases?: Phase[]; week?: number; weeks?: number; phase?: string; forecastLabel?: string; forecast?: string; status?: string; [k: string]: unknown }
export interface WorkoutItem { id: string; type: WorkoutType; title: string; when: string; meta?: string; duration?: string; source?: 'app' | 'import' | 'log' | 'detected' | 'manual'; pr?: boolean; week?: number; weekLabel?: string }
export interface TemplateExercise { name: string; sets: number; reps: number; kg: number; last?: string; bodyweight?: boolean }
export interface WorkoutTemplate { name: string; kind?: 'Kraft' | 'Cardio' | 'Mobility'; last?: string; exercises: TemplateExercise[] }
/** Zustand der Heute-Karte; der erste zutreffende gilt. */
export type TodayState = 'running' | 'sick' | 'done' | 'goal' | 'template' | 'free' | 'free-empty';
export interface TodayPlan { state: TodayState; type?: WorkoutType; title?: string; time?: string; minutes?: number; detail?: string; key?: boolean; action?: string; after?: string; info?: string; rule?: string; swap?: boolean; meta?: string; unit?: Record<string, unknown> }
export interface DetectedWorkout { type: WorkoutType; when: string; day?: string; time: string; from: string; to: string; minutes: number; place?: string; more?: number; suggestion?: WorkoutType; confidence?: number; template?: string; data?: string[]; hr?: number[] }
export interface TrainingData {
  now: string; recovery?: number; maxHr?: number;
  sensors?: { hr: SensorState; bpm?: number; gps: SensorState; gpsAcc?: number };
  week: TrainingWeek; today: TodayPlan; detected?: DetectedWorkout | null;
  /** Höchstens ein Lauf-Ziel und ein Kraft- oder eigenes Ziel. */ goals: TrainingGoal[];
  recent: WorkoutItem[]; templates: WorkoutTemplate[];
  /** der jüngste Moment (Bestwert) – steht in „Zuletzt“ als MomentCard über der Liste */ moment?: { icon?: IconName; kicker: string; title: string; value?: string; sub?: string; workout?: string };
  plan?: Record<string, unknown>; history?: WorkoutItem[]; workoutDetails?: Record<string, Record<string, unknown>>; exerciseDetail?: Record<string, unknown>; dev?: Record<string, unknown>;
  [k: string]: unknown;
}
export interface TrainingState { windowOpen: boolean; pageOpen: boolean; running: boolean; paused: boolean; detected: boolean }
/** Der ganze Bereich: Tab, Trainingsfenster (Auswahl → Einrichtung → Countdown → Live → Abschluss), Ziele, Verlauf, Live-Leiste. */
export interface TrainingAreaProps { data: TrainingData; visible?: boolean; /** zählt jedes Betreten des Tabs (TabStage), baut den Ring neu auf */ enter?: number; onState?: (s: TrainingState) => void; onScroll?: (y: number) => void; onSlide?: (progress: number) => void }
export declare function TrainingArea(props: TrainingAreaProps): React.ReactElement;
export interface TrainingTabProps extends Base { data: TrainingData; /** Heute in „Diese Woche“ aufgeklappt beginnen */ todayOpen?: boolean; onStart?: () => void; onSlide?: (progress: number) => void; onOther?: () => void; onSwap?: () => void; onResume?: () => void; onInfo?: (text: string) => void; onGoal?: (g: TrainingGoal) => void; onCreateGoal?: () => void; onDetected?: () => void; onPlanWeek?: () => void; onWorkout?: (w: WorkoutItem) => void; onAll?: () => void; onDevelopment?: () => void; renderEvent?: () => React.ReactNode; renderPrompt?: () => React.ReactNode }
export declare function TrainingTab(props: TrainingTabProps): React.ReactElement;
export interface TodayCardProps extends Base { today: TodayPlan; recovery?: number; onStart?: () => void; onSlide?: (progress: number) => void; onOther?: () => void; onSwap?: () => void; onResume?: () => void; onInfo?: (text: string) => void }
export declare function TodayCard(props: TodayCardProps): React.ReactElement;
/** Heute als Bühne (Plan, Vorlage, Vorschlag): Name, Zahl, Form der Einheit, Kennzahlen, Bereitschaft, Schieber. TodayCard gibt diese Zustände an TodayStage weiter. */
export declare function TodayStage(props: TodayCardProps): React.ReactElement;
/** Die Form einer Einheit als Balken: Einlaufen, Belastung, Pausen, Auslaufen; charge 0–1 lässt die Belastungen nacheinander aufglühen. */
export declare function SessionShape(props: { today: TodayPlan; charge?: number; width?: number; height?: number; label?: string; className?: string }): React.ReactElement;
/** Die Woche als Medaillen mit Zahl und Serie. head: false blendet die Kopfzeile aus. */
export declare function WeekMedals(props: { week: TrainingWeek; head?: boolean }): React.ReactElement;
/** Das Ziel als Weg von der Start- zur Zielzeit mit Meilensteinen und „du bist hier“. */
export declare function GoalJourney(props: { goal: TrainingGoal; milestones?: { week: number; title: string; target?: string; done?: boolean; race?: boolean }[]; accept?: boolean; width?: number; height?: number; className?: string }): React.ReactElement;
/** „Diese Woche“ ganz oben im Tab: Ring (WeekDial) mit Kapseln, darunter Heute zum Aufklappen (TodayFold) in einer Karte. Laufend, krank, erledigt und Event-Tag stehen als eigene Karte darunter. */
export declare function WeekCard(props: TodayCardProps & { week: TrainingWeek; defaultOpen?: boolean; onPlanWeek?: () => void }): React.ReactElement;
/** Heute zugeklappt: Art, Name, Zahl, Zeit · Dauer · Pace; aufgeklappt Form der Einheit, Kennzahlen, Bereitschaft und Schieber. Die Zahl wächst beim Öffnen von 34 auf 58 px. */
export declare function TodayFold(props: TodayCardProps & { defaultOpen?: boolean; onToggle?: (open: boolean) => void }): React.ReactElement;
/** Mitteilung oben links neben dem Schnellzugriff („Training erkannt · gestern · 45 min“), Glas; gehört nicht zur Übersicht. */
export declare function DetectedNote(props: { item: DetectedWorkout | null | undefined; onPress?: () => void; className?: string }): React.ReactElement | null;
/** Tab-Bühne: eine Ebene je Tab. Wechsel: alter Bereich gleitet gegen die Richtung und blendet aus (300 ms), neuer kommt aus der Richtung (560 ms), Blöcke steigen nacheinander auf. render bekommt visible (auch während des Ausblendens), active und enter (zählt jedes Betreten, z. B. als key für den Ring). */
export declare function TabStage(props: { value: number; panes: ((state: { visible: boolean; active: boolean; enter: number }) => React.ReactNode)[]; className?: string }): React.ReactElement;
/** AyriAI-Orb für den Schnellzugriff; unread zeigt einen goldenen Punkt. */
export declare function AyriButton(props: { unread?: boolean; size?: number }): React.ReactElement;
/**
 * AyriAI als Ebene im Stil von Siri (kein Blatt): Lichtrand um den ganzen Schirm, Seite dahinter dunkel und unscharf,
 * unten das Eingabefeld aus Glas (Text oder Sprechen), darüber Fragen groß und Antworten als Karten. Zustände
 * ruhig · hört zu · denkt nach · antwortet zeigt der Lichtrand. Die erste Nachricht ist meist die Einschätzung (`isNew`).
 * `reply` liefert im Prototyp die Antwort, `heard` den Satz, den „Sprechen“ versteht.
 */
export declare function AyriChat(props: { open: boolean; onClose: () => void; messages?: { from: 'ai' | 'me'; text: string; title?: string; kicker?: string; isNew?: boolean }[]; suggestions?: string[]; reply?: (question: string) => string; heard?: string; thinkMs?: number; className?: string }): React.ReactElement | null;
/** Ein Satz, den der Auftakt einmal zeigt. In Worten, nie mit Zahl oder Einheit. */
export interface LaunchBeat {
  /** eindeutig; jeder Schlüssel wird höchstens einmal gezeigt */
  key: string;
  /** kurzer Satz mit Punkt, höchstens etwa 32 Zeichen, z. B. „Deine Nacht war ruhig.“ */
  text: string;
  /** Wort oder Wörter aus `text`, die im Ton leuchten, z. B. „ruhig“ */
  accent?: string;
  /** färbt das betonte Wort, das Lichtband und (über `onTone`) das Plasma */
  tone?: Tone;
}
/**
 * Auftakt: die Animation beim Start der App. Sie spielt, bis `ready` wahr ist (meist 5–10 s), und ist keine Ladeanzeige:
 * keine Werte, keine Ringe, kein Fortschritt, keine Schleife. Ein Lichtband zieht mit Schwung durch den Schirm, auf einer Bahn,
 * die sich nicht wiederholt. Dazu erscheinen große Sätze, jeder einmal: nach 0,7 s der Gruß, dann je Eintrag aus `facts`
 * (frisch geladen) ein Satz, mindestens 1,5 s; kommt 2,1 s nichts, füllt ein Satz aus `moments` (lokal, sofort da).
 * Mit jedem Satz holt das Band Schwung und wechselt den Ton. Bei `ready` fegt ein Lichtstreif quer über den Schirm,
 * `onReveal` baut die Startseite darunter auf, nach 1 s folgt `onDone` und der Auftakt wird entfernt.
 */
export declare function LaunchSequence(props: {
  /** wahr, sobald alle Daten geladen sind; frühestens nach 2,2 s wird übergeben */
  ready: boolean;
  /** je frisch geladener Quelle ein Satz, in der Reihenfolge des Ankommens (Liste wächst) */
  facts?: LaunchBeat[];
  /** Sätze aus lokalen Daten für Lücken: Ziel rückt näher, Serie, nächste Einheit */
  moments?: LaunchBeat[];
  /** Gruß nach Tageszeit mit Namen und Punkt, z. B. „Guten Abend, Aaron.“ */
  greeting?: string;
  /** der Name im Gruß; er leuchtet in Gold */
  name?: string;
  /** Standard „VELA“, klein unten in der Mitte */
  wordmark?: string;
  /** Ton des gezeigten Satzes für das Plasma; `null` bei der Übergabe */
  onTone?: (tone: Tone | null) => void;
  /** Beginn der Übergabe: jetzt die Startseite einblenden */
  onReveal?: () => void;
  /** Auftakt ist fertig und kann entfernt werden */
  onDone?: () => void;
  className?: string; style?: React.CSSProperties;
}): React.ReactElement | null;
/** Ring wie das Zifferblatt auf „Heute“: 270°-Skala aus 60 Strichen, Bezel, Marke mit Schein. fill 0–1 lässt die Striche aufleuchten, tickTone färbt je Strich (Tonname), points sitzen auf dem Bezel, labels innen (r 97) oder außen (r 152). */
/** Großer Satz eines Ablaufs: Wörter kommen nacheinander mit Schwung, `accent` leuchtet im Ton. */
export declare function SayLine(props: { text: string; accent?: string; tone?: Tone; /** Verzögerung in ms */ delay?: number; as?: string; className?: string; style?: React.CSSProperties }): React.ReactElement;
/** Gefühls-Skala: 3–5 Wörter von schlecht nach gut, eine Glas-Linse gleitet auf die Wahl. `value` = Index oder `null`. */
export declare function FeelScale(props: { options: string[]; value?: number | null; onChange?: (index: number) => void; tone?: Tone; label?: string; className?: string; style?: React.CSSProperties }): React.ReactElement;
/** Frage-Karte: kleine Zeile (Standard „Und gefühlt?“), Frage, Skala, darunter `children` (meist TourChips). */
export declare function TourQuestion(props: { title: string; kicker?: string; tone?: Tone; options?: string[]; value?: number | null; onChange?: (index: number) => void; children?: React.ReactNode; className?: string }): React.ReactElement;
/** Chips zur Mehrfachauswahl mit optionalem Titel. */
export declare function TourChips(props: { options: string[]; value?: string[]; onToggle: (tag: string) => void; title?: string; label?: string }): React.ReactElement;
/** Mitteilungs-Kapsel im Kopf eines Tabs (neben dem Titel, höchstens eine). */
export declare function HeadNote(props: { title: string; sub?: string; icon?: IconName; tone?: Tone; /** goldener Punkt, Standard an */ dot?: boolean; onPress?: () => void; className?: string }): React.ReactElement;
/** Zeile einer Einstellungs-Karte. Rechts genau eines: `value` (mit Pfeil, wenn `onPress`), `toggle` oder `children` (z. B. Stepper). */
export declare function SetRow(props: { title: string; sub?: string; icon?: IconName; /** AyriAI-Orb statt Symbol */ orb?: boolean; tone?: Tone; value?: React.ReactNode; /** Wert in Jade (verbunden, hinterlegt) */ good?: boolean; danger?: boolean; toggle?: { on: boolean; onChange: (on: boolean) => void }; onPress?: () => void; children?: React.ReactNode; className?: string }): React.ReactElement;
/** Karte mit Zeilen; kleine Überschrift darüber, Erklärung darunter. */
export declare function SetGroup(props: { title?: string; footnote?: string; children?: React.ReactNode; className?: string }): React.ReactElement;
/** Werte der Einstellungen (Beispiel-Schlüssel der Referenz). */
export interface SettingsValues { workouts: number; steps: number; weight: number; kcal: number; goalsActive: number; goalsReached: number; wakeAuto: boolean; wake: string; sleepNeed: number; tourAuto: boolean; gratitude: boolean; weekend: boolean; pause: string | null; detect: boolean; screenOn: boolean; maxHr: number; nLeave: boolean; nEvening: boolean; nWeek: boolean; sounds: boolean; haptics: boolean; calendar: boolean; titles: boolean; focus: boolean; gemini: boolean; claude: boolean; google: boolean; apple: boolean }
/**
 * Einstellungen: Fenster über dem Tab. Startseite mit Profil, Pause und acht Bereichen (je mit Kurzfassung der Werte);
 * ein Bereich öffnet als eigene Seite von rechts. Jede Änderung gilt sofort. Siehe Seite „Abläufe“.
 */
export declare function Settings(props: {
  open: boolean; onClose: () => void;
  profile?: { name: string; initials: string; sub?: string };
  values?: Partial<SettingsValues>;
  /** direkt in einen Bereich springen */
  focus?: 'ziele' | 'schlaf' | 'tag' | 'training' | 'mitteilungen' | 'ayri' | 'daten' | 'hilfe';
  onChange?: (key: keyof SettingsValues, value: unknown, all: SettingsValues) => void;
  /** Zeilen, die woandershin führen: profil, pause, ernaehrung, trainingsziele, weckzeit, gemini, claude, tour, tipps */
  onAction?: (key: string) => void;
  version?: string; className?: string;
}): React.ReactElement | null;
/** Antworten der Morgen-Tour. Skalen als Index (0 = erstes Wort), Chips als Wörter. */
export interface TourAnswers { sleepFeel?: number; sleepNotes?: string[]; fit?: number; sore?: string[]; mood?: number; tension?: number; yesterday?: string[] }
export interface MorningTourData {
  /** kleine Zeile über dem ersten Satz, z. B. „Guten Morgen, Aaron“ */
  greeting?: string;
  /** fehlt, wenn keine Nacht aufgezeichnet wurde */
  sleep?: { line: string; accent?: string; duration: string; badge?: string; stages: Stage[]; facts?: { label: string; value: string }[]; hint?: string };
  recovery?: { line: string; accent?: string; score: number; status: string; factors?: { name: string; value: string; ratio: number; tone?: Tone }[]; vitals?: { text: string; note?: string } };
  day?: { line: string; accent?: string; target?: string; targetNote?: string; rows?: { icon?: IconName; tone?: Tone; title: string; sub?: string }[] };
  /** Einschätzung von AyriAI: Satz, Text und Punkte für den Tag */
  ai?: { title: string; accent?: string; text: string; points?: { icon?: IconName; tone?: Tone; text: string }[] };
}
/**
 * Morgen-Tour: Fenster mit sechs Blicken (Nacht, Körper, Kopf, Gestern, Heute, AyriAI). Nichts läuft von selbst weiter.
 * Siehe Seite „Abläufe“.
 */
export declare function MorningTour(props: {
  open: boolean; data: MorningTourData;
  /** schon gespeicherte Antworten von heute */
  answers?: TourAnswers;
  /** Urlaub: ohne Fragen und ohne die Blicke Kopf und Gestern */
  skipQuestions?: boolean;
  /** bei jeder Änderung */
  onAnswers?: (a: TourAnswers) => void;
  /** completed = bis zum Ende gesehen; action 'ask' = danach den AyriAI-Chat öffnen */
  onClose?: (completed: boolean, answers: TourAnswers, action: 'ask' | null) => void;
  /** Ton des aktuellen Blicks, `null` beim Schließen */
  onTone?: (tone: Tone | null) => void;
  /** nur Prototyp: so lange „schreibt“ AyriAI (ms) */
  thinkMs?: number;
  className?: string;
}): React.ReactElement | null;
export declare function TabDial(props: { fill: number; tone?: Tone; tickTone?: ((q: number) => string) | null; markTone?: Tone; mark?: boolean; points?: { at: number; state?: string; tone?: string | null; key?: boolean; title?: string }[]; labels?: { at: number; text: string; r?: number; className?: string }[]; label?: string; labelTone?: Tone; value: React.ReactNode; unit?: string; numSize?: number; sub?: React.ReactNode; subTone?: Tone | null; size?: number; overlay?: React.ReactNode; ariaLabel?: string; onPress?: () => void; instant?: boolean; className?: string }): React.ReactElement;
/** Die Woche als Ring: Mo–So, Striche bis heute in Kupfer, Einheiten als Punkte (erledigt, verpasst, geplant, Schlüssel), Mitte „2/4“. */
export declare function WeekDial(props: { week: TrainingWeek }): React.ReactElement;
/** Ein Moment (Bestwert, Ziel erreicht) mit goldener Medaille und einmaligem Lichtschein. */
export declare function MomentCard(props: { moment: { icon?: IconName; kicker: string; title: string; value?: string | null; sub?: string | null; workout?: string }; onPress?: (el: HTMLElement) => void; className?: string }): React.ReactElement;
export declare function WeekStrip(props: Base & { days: WeekDay[]; /** Zeile darunter, Standard an */ summary?: boolean }): React.ReactElement;
export declare function PhaseBar(props: { phases: Phase[]; week: number; className?: string }): React.ReactElement;
export declare function GoalCard(props: Base & { goal: TrainingGoal | null; onPress?: () => void; onCreate?: () => void; /** data-zoom-Schlüssel für ZoomTransition */ zoom?: string }): React.ReactElement;
export declare function DetectedBanner(props: Base & { item: DetectedWorkout; onPress?: () => void }): React.ReactElement;
export declare function WorkoutRow(props: Base & { workout: WorkoutItem; onPress?: () => void }): React.ReactElement;
export declare function TypeIcon(props: Base & { type: WorkoutType; size?: number }): React.ReactElement;
export declare function Segmented(props: Base & { label: string; value: string; options: string[]; onChange: (v: string) => void; small?: boolean }): React.ReactElement;
export declare function ChipRow(props: Base & { label: string; value: string | string[]; options: string[]; onChange: (v: string) => void; multi?: boolean; wrap?: boolean }): React.ReactElement;
/** ± mit Wiederholen beim Halten. */
export declare function Stepper(props: Base & { label?: string; value: React.ReactNode; onStep: (dir: -1 | 1) => void; min?: boolean; max?: boolean; compact?: boolean; children?: React.ReactNode }): React.ReactElement;
export declare function Toggle(props: { label: string; on: boolean; onChange: (on: boolean) => void; disabled?: boolean; className?: string }): React.ReactElement;
export declare function OptionRow(props: { label: string; sub?: string; children?: React.ReactNode; className?: string }): React.ReactElement;
/** Halten zum Beenden: Ring füllt sich in ms (Standard 800) in Gold, Haptik steigend. */
export declare function HoldButton(props: Base & { label?: string; ariaLabel?: string; icon?: IconName; ms?: number; size?: number; onHold: () => void }): React.ReactElement;
export declare function SensorPill(props: Base & { kind: 'hr' | 'gps'; state: SensorState; value?: number; onPress?: () => void }): React.ReactElement;
export declare function SectionHead(props: { title: string; action?: string; actionIcon?: IconName; onAction?: () => void; className?: string }): React.ReactElement;
export declare function EmptyState(props: { title: string; text?: string; icon?: IconName; action?: string; onAction?: () => void; className?: string }): React.ReactElement;
export declare function WinHead(props: { title: string; kicker?: string; small?: boolean; /** Ziel für den fliegenden Titel beim Übergang aus einer Kachel (data-wz) */ wz?: string; onBack?: () => void; onClose?: () => void; closeIcon?: IconName; closeLabel?: string; right?: React.ReactNode; className?: string }): React.ReactElement;
/** Jeder Handler bekommt das angetippte Element mit: Der nächste Bildschirm wächst aus ihm (WinStage in TrainingArea). */
export interface StartPickerProps { data: TrainingData; now?: string; onClose: () => void; onPlanStart?: (el?: HTMLElement) => void; onTemplate?: (t: WorkoutTemplate, el?: HTMLElement) => void; onFree?: (el?: HTMLElement) => void; onEditTemplates?: (el?: HTMLElement) => void; onCardio?: (type: WorkoutType, el?: HTMLElement) => void; onRepeat?: (el?: HTMLElement) => void; onLog?: (el?: HTMLElement) => void; onSensor?: (kind: 'hr' | 'gps') => void }
export declare function StartPicker(props: StartPickerProps): React.ReactElement;
export interface CardioSetupProps { type: WorkoutType; unit?: Record<string, unknown> | null; initial?: Record<string, unknown>; sensors?: TrainingData['sensors']; maxHr?: number; avgPace?: number; onBack: () => void; /** el: der Startknopf – der Countdown öffnet sich als Kreis aus ihm */ onStart: (setup: Record<string, unknown>, el?: HTMLElement) => void; onInfo?: (text: string) => void; onSensor?: (kind: 'hr' | 'gps') => void }
export declare function CardioSetup(props: CardioSetupProps): React.ReactElement;
export declare function MapPreview(props: { accuracy?: number; className?: string }): React.ReactElement;
export declare function GoalBanner(props: { unit: Record<string, unknown>; onInfo?: () => void }): React.ReactElement;
/** 3 · 2 · 1 · Los; Tippen überspringt. */
export declare function Countdown(props: { onDone: () => void }): React.ReactElement;
export interface CardioLiveSnapshot { [k: string]: unknown }
export interface CardioLiveProps { live: CardioLiveSnapshot; onPause: () => void; onResume: () => void; onLap?: () => void; onEnd: () => void; onMinimize: () => void }
export declare function CardioLive(props: CardioLiveProps): React.ReactElement;
export declare function ZoneMeter(props: { zone: 0 | 1 | 2 | 3 | 4 | 5 }): React.ReactElement;
export declare function ZoneTimes(props: { seconds: number[] }): React.ReactElement;
export declare function RouteMap(props: { points: [number, number][]; live?: boolean; empty?: string; height?: number }): React.ReactElement;
export declare function SplitList(props: { splits: { km: number | string; pace: string; hr?: number; fast?: boolean }[]; elev?: boolean }): React.ReactElement;
export declare function HeartBeat(props: { bpm: number; paused?: boolean; size?: number; className?: string }): React.ReactElement;
export declare function LiveTile(props: { label: string; value: React.ReactNode; unit?: string }): React.ReactElement;
export declare function Spark(props: { values: number[]; width?: number; height?: number; color?: string }): React.ReactElement;
export interface StrengthLiveProps { session: Record<string, unknown>; templates?: WorkoutTemplate[]; onSetDone: () => void; onStep: (field: 'kg' | 'reps', dir: -1 | 1) => void; onUndo: (ex: number, set: number) => void; onAddSet: () => void; onAddExercise: (name: string) => void; onSelect: (ex: number) => void; onMenu: (ex: number, action: 'now' | 'up' | 'down' | 'remove') => void; onRestAdd: () => void; onRestSkip: () => void; onEnd: () => void; onMinimize: () => void; onSensor?: () => void }
export declare function StrengthLive(props: StrengthLiveProps): React.ReactElement;
export declare function SetTable(props: { exercise: Record<string, unknown>; current?: number; flash?: number | null; onStep: StrengthLiveProps['onStep']; onUndo: (set: number) => void; onAddSet: () => void }): React.ReactElement;
export declare function ExercisePicker(props: { templates?: WorkoutTemplate[]; onPick: (name: string) => void; onClose: () => void }): React.ReactElement;
export interface WorkoutSummaryProps { result: Record<string, unknown>; data?: TrainingData; onSave: (extra: { rpe?: number; note?: string; counts?: boolean }) => void; onDiscard: () => void; renderStrength?: () => React.ReactNode }
export declare function WorkoutSummary(props: WorkoutSummaryProps): React.ReactElement;
export declare function RpeScale(props: { value: number | null; onChange: (v: number) => void }): React.ReactElement;
export declare function KeyStats(props: { items: { label: string; value: React.ReactNode; unit?: string }[]; className?: string }): React.ReactElement;
export declare function ConfirmDialog(props: { open: boolean; title: string; text?: string; confirmLabel?: string; cancelLabel?: string; destructive?: boolean; /** nur ein Knopf (Hinweis) */ single?: boolean; onConfirm: () => void; onCancel?: () => void }): React.ReactElement | null;
export declare function AiNote(props: { title?: string; text?: string; note?: string; loading?: boolean; className?: string }): React.ReactElement;
export declare function GoalReview(props: { review: Record<string, unknown>; onNext: () => void }): React.ReactElement;
export declare function UnitRow(props: { unit: { day: string; title: string; state?: 'done' | 'missed' | 'today' | 'planned' | 'moved'; key?: boolean; detail?: string }; onInfo?: () => void }): React.ReactElement;
export interface GoalFormProps { initial?: Partial<TrainingGoal> & Record<string, unknown>; /** Ziel derselben Gruppe, das ersetzt würde */ replaces?: TrainingGoal | null; onCreate: (goal: Record<string, unknown>) => void; onClose: () => void }
export declare function GoalForm(props: GoalFormProps): React.ReactElement;
export declare function MonthGrid(props: { selected?: string; onPick: (iso: string) => void }): React.ReactElement;
export declare function GoalPlanLoading(props: { goal: Record<string, unknown>; lines?: string[]; fallback?: boolean; onDone: () => void; onCancel: () => void }): React.ReactElement;
export interface GoalPlanProps { goal: TrainingGoal; plan: Record<string, unknown>; mode?: 'detail' | 'accept'; bare?: boolean; onAccepted?: () => void; onBack?: () => void; onClose?: () => void; onInfo?: (text: string) => void; onRemove?: () => void }
export declare function GoalPlan(props: GoalPlanProps): React.ReactElement;
export declare function PlanWeeks(props: { weeks: Record<string, unknown>[]; phases: Phase[] }): React.ReactElement;
export declare function EventDayCard(props: { event: Record<string, unknown>; onStart: () => void }): React.ReactElement;
export declare function GoalResultCard(props: { result: Record<string, unknown>; onNext: () => void }): React.ReactElement;
export declare function WeekPrompt(props: { prompt: Record<string, unknown>; onPick: (counts: boolean) => void }): React.ReactElement;
export declare function WeekSummary(props: { week: TrainingWeek; stats?: { label: string; value: React.ReactNode }[] }): React.ReactElement;
export interface WorkoutsPageProps { data: TrainingData; history: WorkoutItem[]; weekStats?: { label: string; value: React.ReactNode }[]; onBack: () => void; onWorkout: (w: WorkoutItem) => void; onDelete?: (w: WorkoutItem) => void; onDevelopment?: () => void; onTemplate?: (t: WorkoutTemplate) => void; onTemplates?: () => void; onNewTemplate?: () => void }
export declare function WorkoutsPage(props: WorkoutsPageProps): React.ReactElement;
export declare function WorkoutDetail(props: { workout: Record<string, unknown>; onBack: () => void; onDelete?: () => void; onExercise?: (name: string) => void }): React.ReactElement;
export declare function EffectMeter(props: { label: string; value: number }): React.ReactElement;
export declare function ExerciseDetail(props: { exercise: Record<string, unknown>; onBack: () => void; onAsk?: () => void }): React.ReactElement;
export declare function DevelopmentPage(props: { dev: Record<string, unknown>; onBack: () => void; onExercise?: (name: string) => void }): React.ReactElement;
export declare function StackBars(props: { weeks: [number, number, number][]; labels?: string[]; goal?: number }): React.ReactElement;
export declare function TemplatesPage(props: { templates: WorkoutTemplate[]; onChange?: (list: WorkoutTemplate[]) => void; onBack: () => void }): React.ReactElement;
export declare function AdoptSheet(props: { item: DetectedWorkout; onAdopt: (r: Record<string, unknown>) => void; onReject: () => void; onClose: () => void }): React.ReactElement;
export declare function LogPage(props: { templates?: WorkoutTemplate[]; onSave: (form: Record<string, unknown>) => void; onBack?: () => void; onClose?: () => void }): React.ReactElement;

/* ---------- Ernährung ---------- */
/** Nährwerte, je 100 g (Lebensmittel) oder als Summe. kcal, Gramm; Salz in g. */
export interface Nutrients { kcal: number; p: number; c: number; f: number; fib: number; sug: number; sat: number; salt: number }
/** Portionseinheit: Name und Gramm je Einheit; die erste ist immer { l: 'g', g: 1 }. */
export interface FoodUnit { l: string; g: number }
export interface Food extends Nutrients { id: string; name: string; units: FoodUnit[]; /** vorbelegte Portion: Einheit und Anzahl */ def: { u: number; n: number }; verified: boolean; barcode?: boolean }
/** Eigenes Gericht: Zutaten als [Lebensmittel-id, Gramm] für das ganze Rezept. */
export interface Recipe { id: string; name: string; servings: number; parts: [string, number][] }
/** Ein Eintrag: food = Lebensmittel-id oder 'r:' + Gericht-id; n Anzahl der Einheit u. Schnell erfasst: quick mit kcal und optional Makros. */
export interface FoodItem { food?: string; n?: number; u?: number; photo?: boolean; quick?: boolean; kcal?: number; p?: number; c?: number; f?: number; name?: string; /** nur im Erkennungsergebnis: false = geschätzt, „prüfen“ */ sure?: boolean }
export type MealKey = 'fruehstueck' | 'mittag' | 'snack' | 'abend';
export interface Meal { key: MealKey; label: string; icon: IconName; /** Uhrzeit (Stunde), bis zu der diese Mahlzeit vorgewählt ist */ until: number }
export interface NutritionDay { water: number; meals: Partial<Record<MealKey, FoodItem[]>>; times?: Partial<Record<MealKey, string>> }
export interface NutritionGoals { mode: 'abnehmen' | 'halten' | 'aufbauen'; /** kg je Woche */ pace: number; training: boolean; preset: 'ausgewogen' | 'sportlich' | 'eiweiss' | 'lowcarb' | 'eigene'; custom: { p: number; c: number; f: number }; /** Liter */ water: number; weight: number; bmr: number; daily: number; trainingKcal?: number }
export interface NutritionData {
  now?: string; nowHour: number; /** Index des heutigen Tags in week */ today: number;
  week: { d: string; date: number; label: string; /** Ziel ohne Training = 2250; mehr heißt: Training an diesem Tag */ goal: number; training?: string; /** Satzteil für den Kalorien-Satz am heutigen Tag */ tlead?: string }[];
  meals: Meal[]; foods: Food[]; recipes: Recipe[]; recent: string[]; favorites: string[];
  days: Record<number, NutritionDay>; waterGoal: number; glassMl: number; goals: NutritionGoals;
  photo: { title: string; items: FoodItem[] }; text: { input: string; items: FoodItem[] }; barcode: string; ai: string;
  history: { kcal: number[]; goal: number[]; weight: number[]; water: number[]; protein: number[]; endLabel?: string };
}
export type DayState = 'ok' | 'under' | 'over' | 'empty' | 'today' | 'later';
/** Ein Tag, fertig gerechnet (nutrition.model). */
export interface NutritionDayModel { idx: number; meta: NutritionData['week'][number]; isToday: boolean; isPast: boolean; totals: Nutrients; goal: number; targets: { p: number; c: number; f: number }; meals: { meal: Meal; items: FoodItem[]; total: Nutrients; time?: string }[]; water: number; state: DayState }
export interface NutriWeekDay { d: string; date?: number; label?: string; state: DayState; eaten: number; goal: number }
export interface NutritionDb { foods: Record<string, Food>; recipes: Record<string, Recipe>; data: NutritionData }
/** Eintrag in Listen des Erfassens. */
export interface FoodEntry { id: string; name: string; food?: Food; recipe?: Recipe }

/** Der ganze Bereich: Tab, Erfassen-Fenster, Seiten, Bestätigung mit Rückgängig. Meldet über onState, ob Fenster oder Seite offen ist (dann Tab-Leiste weg). */
export interface NutritionAreaProps {
  /** zählt jedes Betreten des Tabs (TabStage), baut den Ring neu auf */
  enter?: number;
  data: NutritionData; visible?: boolean; onState?: (s: { windowOpen: boolean; pageOpen: boolean }) => void; onScroll?: (y: number) => void;
  /** Vorschau: direkt mit einem Fenster beginnen ('log' | 'food' | 'camera' | 'ai' | 'text' | 'quick' | 'recipe' | 'goals' | 'weight'). */
  initial?: { window?: string; meal?: MealKey; day?: number; extra?: Record<string, unknown> };
}
export declare function NutritionArea(props: NutritionAreaProps): React.ReactElement;
export interface NutritionTabProps {
  data: NutritionData & { waterGoalGlasses?: number }; db: NutritionDb; day: NutritionDayModel; week: NutriWeekDay[];
  onPickDay?: (idx: number) => void; onGoals?: (el: HTMLElement) => void; onNutrients?: (el: HTMLElement) => void; onLog?: (meal: MealKey | null, el: HTMLElement) => void;
  onMeal?: (meal: MealKey, el: HTMLElement) => void; onWater?: (glasses: number) => void; onHistory?: (el: HTMLElement) => void; onWeight?: (el: HTMLElement) => void;
}
export declare function NutritionTab(props: NutritionTabProps): React.ReactElement;
/** Gegessen nach Makros gestapelt, Ende = Ziel; darüber kupfern gestreift. */
export declare function EnergyBar(props: { totals: Nutrients; goal: number; delay?: number; className?: string }): React.ReactElement;
/** Drei Makros nebeneinander; mit onPress ein Knopf zur Seite Nährwerte (Labels fliegen mit zoom). */
export declare function MacroTrio(props: { totals: Nutrients; targets: { p: number; c: number; f: number }; onPress?: (el: HTMLElement) => void; zoom?: string; delay?: number; className?: string }): React.ReactElement;
export declare function MacroSplit(props: { totals: Pick<Nutrients, 'p' | 'c' | 'f'>; delay?: number }): React.ReactElement;
export declare function MacroRows(props: { totals: Nutrients; targets: { p: number; c: number; f: number }; zoom?: string; delay?: number }): React.ReactElement;
/** Ein Glas je glassMl; Tippen füllt das nächste, das letzte volle leert sich. */
export declare function WaterGlasses(props: { value: number; goal: number; ml?: number; onChange?: (glasses: number) => void }): React.ReactElement;
export declare function MealRow(props: { meal: Meal; items: FoodItem[]; total: Nutrients; time?: string; db: NutritionDb; onOpen?: (el: HTMLElement) => void; onAdd?: (el: HTMLElement) => void }): React.ReactElement;
/** compact: neben dem Titel, so viele Tage wie Platz haben, seitlich scrollbar, der gewählte Tag mittig */
export declare function DayStrip(props: { days: NutriWeekDay[]; value: number; compact?: boolean; onPick?: (idx: number) => void }): React.ReactElement;
export declare function WeekBars(props: { days: NutriWeekDay[]; height?: number; delay?: number; label?: string }): React.ReactElement;
/** Wie WeekBars, ab 15 Tagen schmal und ohne Tageslabels; ends = Datum links und rechts. */
export declare function KcalBars(props: { items: NutriWeekDay[] | { eaten: number; goal: number; state: DayState }[]; height?: number; ends?: [string, string]; delay?: number; label?: string }): React.ReactElement;
export declare function FoodRow(props: { name: string; sub: string; kcal: number; verified?: boolean; recipe?: boolean; added?: boolean; onOpen?: (el: HTMLElement) => void; onAdd?: (el: HTMLElement) => void }): React.ReactElement;
export declare function LogWindow(props: { db: NutritionDb; meal: MealKey; dayLabel?: string; recent?: string[]; added?: { id: string; kcal: number }[]; onMeal?: (m: MealKey) => void; onOpen?: (e: FoodEntry, el: HTMLElement) => void; onQuickAdd?: (e: FoodEntry, el: HTMLElement) => void; onMethod?: (m: 'photo' | 'barcode' | 'text' | 'quick', el: HTMLElement) => void; onNewRecipe?: (el: HTMLElement) => void; onDone?: () => void; onClose?: () => void }): React.ReactElement;
export declare function FoodDetail(props: { db: NutritionDb; entry: FoodEntry; mode?: 'add' | 'edit'; initial?: { n: number; u: number }; mealLabel?: string; fav?: boolean; onFav?: () => void; onSave: (pick: { n: number; u: number }) => void; onRemove?: () => void; onBack?: () => void }): React.ReactElement;
/** Kamera für Foto oder Barcode; auto = Barcode nach 1,8 s erkannt (Prototyp). */
export declare function CameraView(props: { mode: 'photo' | 'barcode'; auto?: boolean; onCapture?: () => void; onFound?: () => void; onManual?: () => void; onBack?: () => void }): React.ReactElement;
export declare function AiResult(props: { db: NutritionDb; source: 'photo' | 'text'; title?: string; input?: string; items: FoodItem[]; mealLabel?: string; onChange?: (i: number, n: number) => void; onRemove?: (i: number) => void; onAdd: () => void; onBack?: () => void }): React.ReactElement;
export declare function TextLog(props: { sample?: string; onRecognize: (text: string) => void; onBack?: () => void }): React.ReactElement;
export declare function QuickAdd(props: { mode?: 'add' | 'edit'; initial?: FoodItem; mealLabel?: string; onAdd: (item: FoodItem) => void; onRemove?: () => void; onBack?: () => void }): React.ReactElement;
export declare function RecipeForm(props: { db: NutritionDb; initial?: Partial<Recipe> | null; onSave: (r: Recipe) => void; onBack?: () => void }): React.ReactElement;
export declare function MealPage(props: { db: NutritionDb; day: NutritionDayModel; mealModel: NutritionDayModel['meals'][number]; bare?: boolean; onBack?: () => void; onItem?: (index: number, el: HTMLElement) => void; onAdd?: (el: HTMLElement) => void; onRecipe?: (el: HTMLElement) => void; onCopy?: () => void; onClear?: () => void }): React.ReactElement;
export declare function NutrientsPage(props: { data: NutritionData; goals: NutritionGoals; day: NutritionDayModel; bare?: boolean; onBack?: () => void; onGoals?: (el: HTMLElement) => void }): React.ReactElement;
export declare function HistoryPage(props: { history: NutritionData['history']; week: NutriWeekDay[]; waterGoal?: number; period?: '1 W' | '4 W' | '3 M'; bare?: boolean; onBack?: () => void; onWeight?: (el: HTMLElement) => void }): React.ReactElement;
export declare function GoalsForm(props: { goals: NutritionGoals; onSave: (g: NutritionGoals) => void; onClose?: () => void; onBack?: () => void }): React.ReactElement;
export declare function WeightForm(props: { value?: number; onSave: (kg: number, day: 'heute' | 'gestern') => void; onClose?: () => void; onBack?: () => void }): React.ReactElement;

/* ---------- Tag ---------- */
/** Zeiten in Minuten ab 0 Uhr. */
export type DayPhase = 'morgen' | 'tag' | 'abend';
export interface DayEvent { id: string; day: number; start: number | null; end: number | null; title: string; kind: 'arbeit' | 'privat' | 'training'; allDay?: boolean; place?: string | null; online?: boolean; /** Weg in Minuten */ travel?: number; /** landet morgens in der Packliste */ bring?: string[] | null; /** landet am Vorabend in „richten“ */ prep?: string; note?: string; people?: string[]; remind?: number }
export interface RoutineItem { id: string; text: string; /** 'fr' = freitags, 'rain' = bei Regen */ when?: 'fr' | 'rain'; why?: string }
export interface CheckItem extends RoutineItem { from?: string | null; auto?: boolean }
export interface CheckGroup { key: string; title: string; items: CheckItem[] }
export interface Routines { wake: number; buffer: number; bed: number; alarm: number; morning: RoutineItem[]; pack: RoutineItem[]; evening: RoutineItem[]; prep: RoutineItem[]; auto: { work?: boolean; training?: boolean; rain?: boolean; bring?: boolean } }
export interface DayData {
  now: number; today: number;
  days: { d: string; date: number; label: string; short: string; weather?: { temp: number; icon: IconName; text: string } }[];
  events: DayEvent[]; routines: Routines;
  /** wann am heutigen Tag etwas abgehakt wurde (für die Uhrzeit-Simulation) */ log?: Record<number, Record<string, number>>;
  /** later: am Abend auf morgen verschoben */ tasks: { id: string; text: string; due?: number; doneAt?: number | null; later?: boolean }[];
  sim?: { t: number; label: string }[];
  parse?: { input: string; result: { kind: 'termin'; title: string; day: number; start: number; end: number; place?: string; bring?: string } };
  ai?: { from: number; to: number; text: string; detail: string }[];
}
/** Der ganze Bereich: Tab, Fenster „Neu“, Seiten Termin, Kalender, Routinen. onState meldet Fenster, Seite und den Ton der gezeigten Tageszeit fürs Plasma. */
export interface DayAreaProps {
  /** zählt jedes Betreten des Tabs (TabStage), baut den Ring neu auf */
  enter?: number;
  data: DayData; visible?: boolean; /** Uhrzeit im Kopf antippbar (nur Prototyp) */ simulate?: boolean;
  onState?: (s: { windowOpen: boolean; pageOpen: boolean; tone: 'dawn' | 'gold' | 'moon' }) => void; onScroll?: (y: number) => void; onTraining?: () => void;
  initial?: { now?: number; phase?: DayPhase; window?: 'new'; extra?: Record<string, unknown> };
}
export declare function DayArea(props: DayAreaProps): React.ReactElement;
export declare function DayTab(props: Record<string, unknown>): React.ReactElement;
export declare function CheckRow(props: { text: string; why?: string; auto?: boolean; done: boolean; onToggle?: (done: boolean, el: HTMLElement) => void; flip?: string; right?: React.ReactNode; className?: string }): React.ReactElement;
export declare function Checklist(props: { groups: CheckGroup[]; isDone: (id: string) => boolean; onToggle: (id: string, done: boolean, el: HTMLElement) => void }): React.ReactElement;
export declare function RoutineProgress(props: { done: number; total: number; doneText?: string; label?: string; right?: React.ReactNode }): React.ReactElement;
export declare function WeekScroller(props: { days: DayData['days']; value: number; today: number; counts?: number[]; onPick?: (i: number) => void }): React.ReactElement;
export declare function DayTimeline(props: { events: DayEvent[]; now: number; isToday: boolean; buffer?: number; onOpen?: (e: DayEvent, el: HTMLElement) => void }): React.ReactElement;
/** Inhalt tauscht mit Richtung: k ist der Schlüssel, dir 1 = vor, −1 = zurück. */
export declare function SwapStage(props: { k: string; dir?: 1 | -1; dx?: number; className?: string; children?: React.ReactNode }): React.ReactElement;
export declare function PlaceMap(props: { seed?: string; route?: boolean; label?: string }): React.ReactElement;
export declare function EventPage(props: { data: DayData; ev: DayEvent; now: number; isDone: (id: string) => boolean; onToggle: (id: string, done: boolean) => void; bare?: boolean; onBack?: () => void; onAction?: (kind: 'route' | 'join' | 'copy', e: DayEvent) => void; onTraining?: () => void; onEdit?: (e: DayEvent, el: HTMLElement) => void; onDelete?: (e: DayEvent) => void; onRemind?: (e: DayEvent, min: number) => void }): React.ReactElement;
/** Kalender: „Planen“ (drei Tage, Termine halten und ziehen, unten ziehen ändert die Dauer, Pfeiltasten) oder „Monat“. onMove meldet den neuen Tag und die neue Zeit. */
export declare function CalendarPage(props: { data: DayData; day: number; now: number; view?: 'plan' | 'month'; onMove?: (id: string, day: number, start: number, end: number) => void; bare?: boolean; onBack?: () => void; onPick?: (i: number) => void; onOpenEvent?: (e: DayEvent, el: HTMLElement) => void; onNew?: (day: number | null, el: HTMLElement) => void }): React.ReactElement;
export declare function RoutinesPage(props: { routines: Routines; phase?: DayPhase; onChange: (r: Routines) => void; bare?: boolean; onBack?: () => void }): React.ReactElement;
export declare function NewEntry(props: { data: DayData; kind?: 'termin' | 'aufgabe'; day?: number; initial?: DayEvent | null; onSave: (kind: 'termin' | 'aufgabe', form: Record<string, unknown>) => void; onClose?: () => void }): React.ReactElement;
export declare function EditList(props: { items: RoutineItem[]; onChange: (items: RoutineItem[]) => void; addLabel?: string }): React.ReactElement;
export declare function TaskList(props: { tasks: DayData['tasks']; now: number; isToday: boolean; isDone: (id: string) => boolean; onToggle: (id: string, done: boolean) => void; onAdd: (text: string) => void }): React.ReactElement;
/** Tagesring (aus TabDial): 270° vom Aufstehen bis ins Bett, Striche bis jetzt im Ton der Tageszeit, Termine als Punkte; hero füllt die Mitte; night: ganzer Ring, Sterne. */
export declare function DayDial(props: { data: DayData; now: number; phase: DayPhase; night?: boolean; hero?: { label?: string; value?: string; sub?: string; subTone?: Tone | null } }): React.ReactElement;
/** Schritte einer Phase: Linie mit Knoten, offen ist der Schritt in focus; current trägt aria-current, flash leuchtet einmal in Jade. */
export declare function DaySteps(props: { steps: { key: string; title: string; state?: 'open' | 'done' | 'skip'; sub?: string | null; meta?: string | null; metaTone?: string | null; tag?: string | null; icon?: IconName; tone?: string | null; zoom?: string; body?: React.ReactNode }[]; focus: string | null; current?: string; flash?: string | null; label?: string; onFocus?: (key: string) => void; className?: string }): React.ReactElement;
/** Planer: drei Tage ab start, Termine ziehen (15 min, über die Tage), Dauer am unteren Rand, Pfeiltasten. */
export declare function Planner(props: { data: DayData; start: number; now: number; onMove?: (id: string, day: number, start: number, end: number) => void; onShift?: (n: number) => void; onOpen?: (e: DayEvent, el: HTMLElement) => void }): React.ReactElement;
/** Heute im Kalender (morgens): Zeit, Art, Titel je Termin. */
export declare function AgendaCard(props: { data: DayData; onOpenEvent?: (e: DayEvent, el: HTMLElement) => void }): React.ReactElement;
/** Heute geschafft (abends): drei Ringe in Jade für Termine, Training, Aufgaben. */
export declare function DayDone(props: { data: DayData; now: number; isTaskDone: (id: string) => boolean }): React.ReactElement;
export declare function TomorrowCard(props: { data: DayData; day: number; onPick: (i: number) => void }): React.ReactElement;

declare global {
  interface Window {
    Nachtgold: {
      Plasma: typeof Plasma; Icon: typeof Icon; AiOrb: typeof AiOrb; Eyebrow: typeof Eyebrow; MetricCard: typeof MetricCard;
      LoadBars: typeof LoadBars; StageBar: typeof StageBar; HourBars: typeof HourBars; GoalCurve: typeof GoalCurve; TrendChart: typeof TrendChart; RecoveryDial: typeof RecoveryDial;
      StatusPill: typeof StatusPill; InsightRow: typeof InsightRow; PlayButton: typeof PlayButton; SlideToConfirm: typeof SlideToConfirm; SessionCard: typeof SessionCard;
      FactorRow: typeof FactorRow; GlassButton: typeof GlassButton; GlassGroup: typeof GlassGroup; TabBar: typeof TabBar;
      LiveActivity: typeof LiveActivity; Sheet: typeof Sheet;
      RangeIndicator: typeof RangeIndicator; VitalsCard: typeof VitalsCard; DetailHeader: typeof DetailHeader; ZoomTransition: typeof ZoomTransition;
      ZoneScale: typeof ZoneScale; ScoreComposition: typeof ScoreComposition; DeviationGauge: typeof DeviationGauge; ScoreBreakdown: typeof ScoreBreakdown;
      ScoreHistory: typeof ScoreHistory; ScoreCurve: typeof ScoreCurve; InfoList: typeof InfoList; RecoveryPage: typeof RecoveryPage; recoveryZones: Zone[];
      NightCurve: typeof NightCurve; Disclosure: typeof Disclosure; SleepWindows: typeof SleepWindows; SleepPage: typeof SleepPage; sleepZones: Zone[];
      LoadDay: typeof LoadDay; LoadZones: typeof LoadZones; LoadSplit: typeof LoadSplit; LoadHistory: typeof LoadHistory; LoadCurve: typeof LoadCurve; LoadPage: typeof LoadPage;
      /** 21 × (1 − e^(−0,0065 × Tageslast)) */ strainFromLoad: (load: number) => number; zonesLoad: (minutes: number[]) => number; loadTarget: (recovery?: number | null) => [number, number];
      heartZones: { label: string; name: string; from: number; to: number }[];
      TrainingArea: typeof TrainingArea; TrainingTab: typeof TrainingTab; TodayCard: typeof TodayCard; TodayStage: typeof TodayStage; SessionShape: typeof SessionShape; WeekMedals: typeof WeekMedals; GoalJourney: typeof GoalJourney; MomentCard: typeof MomentCard; TabStage: typeof TabStage; AyriButton: typeof AyriButton; AyriChat: typeof AyriChat; LaunchSequence: typeof LaunchSequence; MorningTour: typeof MorningTour; FeelScale: typeof FeelScale; SayLine: typeof SayLine; TourQuestion: typeof TourQuestion; TourChips: typeof TourChips; HeadNote: typeof HeadNote; Settings: typeof Settings; SetGroup: typeof SetGroup; SetRow: typeof SetRow; TabDial: typeof TabDial; WeekDial: typeof WeekDial; WeekCard: typeof WeekCard; TodayFold: typeof TodayFold; DetectedNote: typeof DetectedNote; WeekStrip: typeof WeekStrip; GoalCard: typeof GoalCard; PhaseBar: typeof PhaseBar; DetectedBanner: typeof DetectedBanner; WorkoutRow: typeof WorkoutRow; TypeIcon: typeof TypeIcon;
      Segmented: typeof Segmented; ChipRow: typeof ChipRow; Stepper: typeof Stepper; Toggle: typeof Toggle; OptionRow: typeof OptionRow; HoldButton: typeof HoldButton; SensorPill: typeof SensorPill;
      StartPicker: typeof StartPicker; CardioSetup: typeof CardioSetup; MapPreview: typeof MapPreview; GoalBanner: typeof GoalBanner; Countdown: typeof Countdown; CardioLive: typeof CardioLive; ZoneMeter: typeof ZoneMeter; ZoneTimes: typeof ZoneTimes; RouteMap: typeof RouteMap; SplitList: typeof SplitList; HeartBeat: typeof HeartBeat; LiveTile: typeof LiveTile; Spark: typeof Spark;
      StrengthLive: typeof StrengthLive; SetTable: typeof SetTable; ExercisePicker: typeof ExercisePicker; WorkoutSummary: typeof WorkoutSummary; RpeScale: typeof RpeScale; KeyStats: typeof KeyStats; ConfirmDialog: typeof ConfirmDialog; AiNote: typeof AiNote;
      GoalReview: typeof GoalReview; UnitRow: typeof UnitRow; GoalForm: typeof GoalForm; MonthGrid: typeof MonthGrid; GoalPlanLoading: typeof GoalPlanLoading; GoalPlan: typeof GoalPlan; PlanWeeks: typeof PlanWeeks; EventDayCard: typeof EventDayCard; GoalResultCard: typeof GoalResultCard; WeekPrompt: typeof WeekPrompt;
      WorkoutsPage: typeof WorkoutsPage; WeekSummary: typeof WeekSummary; WorkoutDetail: typeof WorkoutDetail; EffectMeter: typeof EffectMeter; ExerciseDetail: typeof ExerciseDetail; DevelopmentPage: typeof DevelopmentPage; StackBars: typeof StackBars; TemplatesPage: typeof TemplatesPage; AdoptSheet: typeof AdoptSheet; LogPage: typeof LogPage;
      SectionHead: typeof SectionHead; EmptyState: typeof EmptyState; WinHead: typeof WinHead;
      NutritionArea: typeof NutritionArea; NutritionTab: typeof NutritionTab; EnergyBar: typeof EnergyBar; MacroTrio: typeof MacroTrio; MacroSplit: typeof MacroSplit; MacroRows: typeof MacroRows; WaterGlasses: typeof WaterGlasses; MealRow: typeof MealRow; DayStrip: typeof DayStrip; WeekBars: typeof WeekBars; KcalBars: typeof KcalBars; FoodRow: typeof FoodRow;
      LogWindow: typeof LogWindow; FoodDetail: typeof FoodDetail; CameraView: typeof CameraView; AiResult: typeof AiResult; TextLog: typeof TextLog; QuickAdd: typeof QuickAdd; RecipeForm: typeof RecipeForm; MealPage: typeof MealPage; NutrientsPage: typeof NutrientsPage; HistoryPage: typeof HistoryPage; GoalsForm: typeof GoalsForm; WeightForm: typeof WeightForm;
      DayArea: typeof DayArea; DayTab: typeof DayTab; CheckRow: typeof CheckRow; Checklist: typeof Checklist; RoutineProgress: typeof RoutineProgress; WeekScroller: typeof WeekScroller; DayTimeline: typeof DayTimeline; SwapStage: typeof SwapStage; PlaceMap: typeof PlaceMap;
      EventPage: typeof EventPage; CalendarPage: typeof CalendarPage; RoutinesPage: typeof RoutinesPage; NewEntry: typeof NewEntry; EditList: typeof EditList; TaskList: typeof TaskList; TomorrowCard: typeof TomorrowCard; DayDial: typeof DayDial; DaySteps: typeof DaySteps; Planner: typeof Planner; AgendaCard: typeof AgendaCard; DayDone: typeof DayDone;
      day: {
        clock: (min: number) => string; duration: (min: number) => string; events: (data: DayData, day: number) => DayEvent[];
        /** Beginn des ersten Termins außer Haus − Weg − Puffer */ leave: (data: DayData, day: number) => { at: number; ev: DayEvent } | null;
        phase: (data: DayData, day: number, now: number, left?: number | null) => DayPhase; morning: (data: DayData, day: number) => CheckGroup[]; evening: (data: DayData, day: number) => CheckGroup[];
        isDone: (data: DayData, day: number, id: string, now: number, over?: Record<string, boolean>) => boolean;
      };
      nutrition: {
        db: (data: NutritionData) => NutritionDb; sum: (db: NutritionDb, items: FoodItem[]) => Nutrients; ofItem: (db: NutritionDb, item: FoodItem) => Nutrients; name: (db: NutritionDb, item: FoodItem) => string; portion: (db: NutritionDb, item: FoodItem) => string;
        /** Grundumsatz + Alltag ± Ziel (Tempo × 1000 kcal) */ base: (g: NutritionGoals) => number; /** base + Trainingszuschlag des Tages, wenn eingerechnet */ dayGoal: (g: NutritionGoals, day: NutritionData['week'][number]) => number;
        targets: (g: NutritionGoals, kcal: number) => { p: number; c: number; f: number }; model: (data: NutritionData, db: NutritionDb, idx: number) => NutritionDayModel; week: (data: NutritionData, db: NutritionDb) => NutriWeekDay[]; history: (data: NutritionData, db: NutritionDb) => NutritionData['history'];
        macros: { key: 'p' | 'c' | 'f'; label: string; color: string; k: number }[]; presets: { key: string; label: string; sub: string }[];
      };
      workoutTypes: Record<WorkoutType, { label: string; icon: IconName; [k: string]: unknown }>; hrZoneNames: string[]; formatSeconds: (s: number) => string; formatPace: (secPerKm: number) => string;
      formatDuration: (minutes: number) => string; formatClock: (minutes: number) => string;
      tones: Record<Tone, string>;
    };
  }
}
