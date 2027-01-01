// The small sums behind the dashboard's 14-day charts.

/** This week and the week before it, from daily counts with today last. */
export function weeks(values: number[]): { now: number; before: number } {
  const sum = (v: number[]) => v.reduce((a, b) => a + b, 0);
  return { now: sum(values.slice(-7)), before: sum(values.slice(-14, -7)) };
}

/** In words: the counts are small, so a percentage would shout. */
export function weekText(values: number[]): string {
  const { now, before } = weeks(values);
  if (now === before) return `${now} this week, the same as last week`;
  return `${now} this week, ${now > before ? 'up' : 'down'} from ${before}`;
}

/** A tidy top for the scale that splits in half: 2, 4, 10, 20, 40, 100… */
export function scaleTop(max: number): number {
  for (let unit = 1; ; unit *= 10) {
    for (const step of [2, 4, 10]) if (step * unit >= max) return step * unit;
  }
}
