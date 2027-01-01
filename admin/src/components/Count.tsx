import { useEffect, useRef, useState } from 'react';

/** A number that counts up the first time, and moves only when it changes. Still for people who ask for less motion. */
export function Count({ value }: { value: number }) {
  const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const [shown, setShown] = useState(still ? value : 0);
  const from = useRef(still ? value : 0);
  useEffect(() => {
    const start = from.current;
    if (start === value || still) { from.current = value; setShown(value); return; }
    let frame = 0;
    const began = performance.now();
    const step = (now: number) => {
      const t = Math.min(1, Math.max(0, now - began) / 900);
      from.current = Math.round(start + (value - start) * (1 - Math.pow(1 - t, 3)));
      setShown(from.current);
      if (t < 1) frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
  }, [value, still]);
  // Screen readers get the number itself, not the counting.
  return <><span aria-hidden="true">{shown.toLocaleString('en-IN')}</span><span className="sr-only">{value.toLocaleString('en-IN')}</span></>;
}
