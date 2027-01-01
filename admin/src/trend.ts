// The small sums behind the dashboard's charts.

/** This week and the week before it, from daily counts with today last. */
export function weeks(values: number[]): { now: number; before: number } {
  const sum = (v: number[]) => v.reduce((a, b) => a + b, 0);
  return { now: sum(values.slice(-7)), before: sum(values.slice(-14, -7)) };
}

/** In words: the counts are small, so a percentage would shout. */
export function weekText(values: number[]): string {
  const { now, before } = weeks(values);
  if (now === before) return 'the same as last week';
  return `${now > before ? 'up' : 'down'} from ${before} last week`;
}

/** Whole numbers for the lines of a chart, from 0 to just above [max]: at most five steps, so little is empty. */
export function ticks(max: number): number[] {
  for (let unit = 1; ; unit *= 10) {
    for (const n of [1, 2, 5]) {
      const step = n * unit;
      const count = Math.max(2, Math.ceil(max / step));
      if (count <= 5) return Array.from({ length: count + 1 }, (_, i) => i * step);
    }
  }
}

/** A point in the chart's own square: 0 to 100 from left to right, and from top to bottom. */
export interface Dot { x: number; y: number }
export const dots = (values: number[], top: number): Dot[] =>
  values.map((v, i) => ({ x: values.length > 1 ? (i * 100) / (values.length - 1) : 50, y: 100 - (v / top) * 100 }));

/** A soft line through every point that never swings above or below the days beside it, so it shows no number that was not there. */
export function softLine(p: Dot[]): string {
  if (p.length === 0) return '';
  const slope = p.slice(1).map((q, i) => (q.y - p[i].y) / (q.x - p[i].x));
  const lean = p.map((_, i) => {
    const a = slope[i - 1], b = slope[i];
    if (a === undefined || b === undefined) return a ?? b ?? 0;
    return a * b <= 0 ? 0 : (2 * a * b) / (a + b);
  });
  const r = (n: number) => Math.round(n * 100) / 100;
  return p.slice(1).reduce((d, q, i) => {
    const from = p[i], third = (q.x - from.x) / 3;
    return `${d}C${r(from.x + third)} ${r(from.y + lean[i] * third)} ${r(q.x - third)} ${r(q.y - lean[i + 1] * third)} ${r(q.x)} ${r(q.y)}`;
  }, `M${r(p[0].x)} ${r(p[0].y)}`);
}

/**
 * Members as stars. Up to 100 members, one star is one member. Above that there are 100 stars, one for each
 * hundredth, shared out fairly; a part with anyone in it always has a star.
 */
export function stars(parts: number[]): number[] {
  const total = parts.reduce((a, b) => a + b, 0);
  if (total <= 100) return parts;
  const exact = parts.map((v) => (v * 100) / total);
  const given = exact.map((e, i) => (parts[i] > 0 ? Math.max(1, Math.floor(e)) : 0));
  let left = 100 - given.reduce((a, b) => a + b, 0);
  const order = exact.map((e, i) => ({ i, rest: e - given[i] })).sort((a, b) => b.rest - a.rest);
  for (let k = 0; left > 0; k = (k + 1) % order.length, left--) given[order[k].i]++;
  for (; left < 0; left++) given[given.indexOf(Math.max(...given))]--;
  return given;
}

/** The step where the fewest go on. Nothing when too few people were there to say so. */
export function narrowest(rows: { members: number; ofPrevious: number | null }[], least = 10): number | null {
  let found: number | null = null;
  rows.forEach((r, i) => {
    if (i === 0 || r.ofPrevious === null || rows[i - 1].members < least) return;
    if (found === null || r.ofPrevious < (rows[found].ofPrevious ?? 101)) found = i;
  });
  return found;
}

/** One step of the river: its shape between two edges, in units of 100 per step and 100 high. */
export function riverPart(shares: number[], i: number, gap = 1.2): string {
  const at = (x: number) => {
    const k = Math.min(shares.length - 1, Math.max(0, Math.floor(x / 100 - 0.5)));
    const a = shares[k], b = shares[Math.min(shares.length - 1, k + 1)];
    const t = Math.min(1, Math.max(0, (x - (k * 100 + 50 + 14)) / 72));
    return a + (b - a) * t * t * (3 - 2 * t);
  };
  const from = i * 100 + (i === 0 ? 0 : gap / 2), to = (i + 1) * 100 - (i === shares.length - 1 ? 0 : gap / 2);
  const xs = Array.from({ length: 21 }, (_, n) => from + ((to - from) * n) / 20);
  const r = (n: number) => n.toFixed(1);
  const upper = xs.map((x) => `${r(x)} ${r(50 - at(x) / 2)}`), lower = xs.reverse().map((x) => `${r(x)} ${r(50 + at(x) / 2)}`);
  return `M${upper.join('L')}L${lower.join('L')}Z`;
}
