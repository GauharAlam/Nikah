import { useState } from 'react';

const dayFmt = new Intl.DateTimeFormat('en-IN', { day: 'numeric', month: 'short' });

/** The dates of the last [n] days in India, oldest first. */
function lastDays(n: number): Date[] {
  const today = new Date();
  return Array.from({ length: n }, (_, i) => new Date(today.getTime() - (n - 1 - i) * 86400000));
}

/**
 * One measure, one day per bar. A single series, so the title names it and
 * there is no legend; each bar shows its day and value on hover, and the same
 * numbers are in a table for screen readers.
 */
export function BarChart({ title, values, unit }: { title: string; values: number[]; unit: string }) {
  const [hover, setHover] = useState<number | null>(null);
  const days = lastDays(values.length);
  const total = values.reduce((a, b) => a + b, 0);
  const max = Math.max(1, ...values);
  // A tidy top for the scale: 1, 2, 5, 10, 20, 50…
  const top = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000].find((n) => n >= max) ?? max;
  const W = 280;
  const H = 100;
  const gap = 2;
  const bw = W / values.length - gap;
  const r = Math.min(4, bw / 2);

  const bar = (v: number, i: number) => {
    if (v === 0) return '';
    const h = Math.max(3, (v / top) * H);
    const x = i * (bw + gap);
    const y = H - h;
    // Rounded at the data end only; square on the baseline.
    return `M${x},${H} V${y + r} Q${x},${y} ${x + r},${y} H${x + bw - r} Q${x + bw},${y} ${x + bw},${y + r} V${H} Z`;
  };

  return (
    <div className="card chart-card chart">
      <div className="chart-head">
        <b>{title}</b>
        <span className="chart-total">{total}<small>in 14 days</small></span>
      </div>
      <svg viewBox={`0 -8 ${W} ${H + 24}`} preserveAspectRatio="none" role="img" aria-label={`${title}: ${total} in 14 days`}>
        <line className="grid-line" x1="0" x2={W} y1={0} y2={0} />
        <line className="grid-line" x1="0" x2={W} y1={H} y2={H} />
        <text className="axis" x="0" y="-2">{top}</text>
        {values.map((v, i) => (
          <g key={i}>
            <rect className="hit" x={i * (bw + gap)} y={0} width={bw + gap} height={H}
              onMouseEnter={() => setHover(i)} onMouseLeave={() => setHover(null)} />
            <path className={`bar ${hover === i ? 'on' : ''}`} d={bar(v, i)} pointerEvents="none" />
          </g>
        ))}
        <text className="axis" x="0" y={H + 16}>{dayFmt.format(days[0])}</text>
        <text className="axis" x={W} y={H + 16} textAnchor="end">Today</text>
      </svg>
      {hover !== null && (
        <div className="chart-tip" style={{ left: `calc(18px + (100% - 36px) * ${(hover + 0.5) / values.length})`, top: 44 }}>
          {dayFmt.format(days[hover])}: {values[hover]} {unit}
        </div>
      )}
      <table className="sr-only">
        <caption>{title}, by day</caption>
        <tbody>{values.map((v, i) => <tr key={i}><th>{dayFmt.format(days[i])}</th><td>{v}</td></tr>)}</tbody>
      </table>
    </div>
  );
}
