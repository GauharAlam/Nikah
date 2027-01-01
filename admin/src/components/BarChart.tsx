import type { Area } from '../nav';
import { scaleTop, weekText } from '../trend';

const dayFmt = new Intl.DateTimeFormat('en-IN', { day: 'numeric', month: 'short' });

/** The dates of the last [n] days in India, oldest first. */
function lastDays(n: number): Date[] {
  const today = new Date();
  return Array.from({ length: n }, (_, i) => new Date(today.getTime() - (n - 1 - i) * 86400000));
}

/**
 * One measure, one day per bar, in the colour of its [area] of work. A single
 * series, so the title names it and there is no legend. Each bar says its day
 * and value on hover, above itself and never over the title, and the same
 * numbers are in a table for screen readers.
 */
export function BarChart({ title, values, area, tall }: { title: string; values: number[]; area: Area; tall?: boolean }) {
  const days = lastDays(values.length);
  const total = values.reduce((a, b) => a + b, 0);
  const top = scaleTop(Math.max(0, ...values));
  return (
    <div className={`card chart-card ${tall ? 'tall' : ''}`} data-area={area}>
      <div className="chart-head">
        <div><h3>{title}</h3><p>{weekText(values)}</p></div>
        <span className="chart-total">{total}</span>
      </div>
      <div className="plot" aria-hidden="true">
        {[top, top / 2].map((n) => <div key={n} className="plot-line" style={{ bottom: `${(n / top) * 100}%` }}><span>{n}</span></div>)}
        <div className="plot-line base" style={{ bottom: 0 }}><span>0</span></div>
        <div className="bars">
          {values.map((v, i) => {
            const h = (v / top) * 100;
            return (
              <div key={i} className="bar-slot">
                {v > 0 && <i style={{ height: `${h}%` }} />}
                <span className="bar-tip" style={{ bottom: `calc(${h}% + 5px)` }}>{i === values.length - 1 ? 'Today' : dayFmt.format(days[i])}: {v}</span>
              </div>
            );
          })}
        </div>
      </div>
      <div className="plot-days" aria-hidden="true"><span>{dayFmt.format(days[0])}</span><span>Today</span></div>
      <table className="sr-only">
        <caption>{title}, by day, {total} in {values.length} days</caption>
        <tbody>{values.map((v, i) => <tr key={i}><th>{dayFmt.format(days[i])}</th><td>{v}</td></tr>)}</tbody>
      </table>
    </div>
  );
}
