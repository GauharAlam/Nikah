import { useId } from 'react';

// Small line icons. Decorative: the text beside each one carries the meaning,
// so they are hidden from screen readers.
const PATHS: Record<string, string> = {
  dashboard: 'M4 4h7v9H4zM13 4h7v5h-7zM13 11h7v9h-7zM4 15h7v5H4z',
  review: 'M2.5 20c0-3.6 3-5.6 6.5-5.6s6.5 2 6.5 5.6M9 11a3.8 3.8 0 1 0 0-7.6A3.8 3.8 0 0 0 9 11zM15.5 10.5l2.2 2.2 4-4.2',
  documents: 'M7 3h7l5 5v13H7zM14 3v5h5M10 13h6M10 17h6',
  questions: 'M2.5 5H9a3 3 0 0 1 3 3v12a2.5 2.5 0 0 0-2.5-2.5h-7zM21.5 5H15a3 3 0 0 0-3 3v12a2.5 2.5 0 0 1 2.5-2.5h7z',
  chat: 'M4 4.5h16v11.5H11L6.5 20v-4H4zM8 9h8M8 12h5',
  desk: 'M12 20h9M16.5 3.8a2.1 2.1 0 0 1 3 3L7.3 19 3 20.2 4.2 16z',
  reports: 'M5 21V4M5 4h13l-2.5 4.5L18 13H5',
  risk: 'M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6zM12 8v5M12 16h.01',
  bans: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM5.7 5.7l12.6 12.6',
  members: 'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zM2.5 20c0-3.5 3-5.5 6.5-5.5s6.5 2 6.5 5.5M16 4.5a3.5 3.5 0 0 1 0 6.5M18 14.5c2.2.6 3.5 2.4 3.5 5.5',
  team: 'M3 5h18v14H3zM8.5 12.4a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM5.4 16c.4-1.4 1.6-2 3.1-2s2.7.6 3.1 2M15 10h3M15 14h3',
  agents: 'M8 10.5a3.2 3.2 0 1 0 0-6.4 3.2 3.2 0 0 0 0 6.4zM2 19.5c0-3.2 2.7-5 6-5 1.5 0 2.8.4 3.9 1M17 20.5s-4.5-2.6-4.5-5.7a2.4 2.4 0 0 1 4.5-1.2 2.4 2.4 0 0 1 4.5 1.2c0 3.1-4.5 5.7-4.5 5.7z',
  scholars: 'M22 9.5L12 5 2 9.5 12 14zM6 11.6V16c0 1.6 3 3 6 3s6-1.4 6-3v-4.4M22 9.5V15',
  payments: 'M3 6h18v12H3zM3 10h18M7 15h4',
  catalog: 'M21 8l-9-5-9 5v8l9 5 9-5zM3 8l9 5 9-5M12 13v8',
  announcements: 'M3 10v4h3.5L15 18.5v-13L6.5 10zM18.5 9a4.2 4.2 0 0 1 0 6M7.5 14.5V20h3v-3.8',
  settings: 'M4 6h9M18 6h2M4 12h3M12 12h8M4 18h9M18 18h2M15.5 8.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5zM9.5 14.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5zM15.5 20.5a2.5 2.5 0 1 0 0-5 2.5 2.5 0 0 0 0 5z',
  audit: 'M3 12a9 9 0 1 0 3-6.7L3 8M3 3v5h5M12 7v5l3.5 2',
  legal: 'M12 3v18M7 21h10M5 7h14M5.5 7L2.5 14a3 3 0 0 0 6 0zM18.5 7l-3 7a3 3 0 0 0 6 0z',
  hold: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM10 9v6M14 9v6',
  check: 'M4 12.5l5 5L20 6.5',
  search: 'M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM20.5 20.5L16 16',
  light: 'M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M18.7 5.3l-1.4 1.4M6.7 17.3l-1.4 1.4',
  dark: 'M20.5 14.5A8.5 8.5 0 0 1 9.5 3.5a8.5 8.5 0 1 0 11 11z',
  auto: 'M3 4h18v12H3zM9 20h6M12 16v4',
  menu: 'M4 7h16M4 12h16M4 17h16',
  signout: 'M9 4H5v16h4M15 8l4 4-4 4M19 12H9',
  key: 'M8 19a5 5 0 1 0 0-10 5 5 0 0 0 0 10zM11.7 10.3L20 2M16.5 5.5l3 3',
  mail: 'M3 5h18v14H3zM3.5 6l8.5 7 8.5-7',
  eye: 'M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z',
  arrow: 'M5 12h14M13 6l6 6-6 6',
  back: 'M19 12H5M11 6l-6 6 6 6',
  alert: 'M12 4L2.5 20h19zM12 10v4M12 17h.01',
  info: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 11v5M12 8h.01',
  matches: 'M12 20.5S3.5 15.5 3.5 9.3A4.6 4.6 0 0 1 12 6.8a4.6 4.6 0 0 1 8.5 2.5c0 6.2-8.5 11.2-8.5 11.2z',
  proposals: 'M21 3L10 14M21 3l-7 18-4-7-7-4z',
  trash: 'M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13',
  live: 'M12 14a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM7.8 7.8a6 6 0 0 0 0 8.4M16.2 7.8a6 6 0 0 1 0 8.4M4.9 4.9a10 10 0 0 0 0 14.2M19.1 4.9a10 10 0 0 1 0 14.2',
  down: 'M6 9l6 6 6-6',
};

export function Icon({ name }: { name: keyof typeof PATHS | string }) {
  return (
    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false">
      <path d={PATHS[name] ?? PATHS.dashboard} />
    </svg>
  );
}

/** The star pattern of the logo's world, the one ornament of this site: gold on the dark teal, and in the page's own colour behind its title. */
export function Lattice({ className = '' }: { className?: string }) {
  const id = useId();
  return (
    <svg className={`lattice ${className}`} aria-hidden="true" focusable="false">
      <pattern id={id} width="60" height="60" patternUnits="userSpaceOnUse">
        <path fill="none" stroke="currentColor" d="M60 30L51.2 38.8V51.2H38.8L30 60L21.2 51.2H8.8V38.8L0 30L8.8 21.2V8.8H21.2L30 0L38.8 8.8H51.2V21.2ZM42.6 30L38.9 33.7V38.9H33.7L30 42.6L26.3 38.9H21.1V33.7L17.4 30L21.1 26.3V21.1H26.3L30 17.4L33.7 21.1H38.9V26.3Z" />
      </pattern>
      <rect width="100%" height="100%" fill={`url(#${id})`} />
    </svg>
  );
}

/** One star of the pattern, drawn inside another: where a list has nothing to show. */
export function Star() {
  const d = 'M60 30L51.2 38.8V51.2H38.8L30 60L21.2 51.2H8.8V38.8L0 30L8.8 21.2V8.8H21.2L30 0L38.8 8.8H51.2V21.2Z';
  return (
    <svg className="star" viewBox="-2 -2 64 64" fill="none" stroke="currentColor" strokeWidth="1.6" strokeLinejoin="round" aria-hidden="true" focusable="false">
      <path d={d} /><path d={d} transform="translate(30 30) rotate(22.5) scale(.66) translate(-30 -30)" /><path d={d} transform="translate(30 30) scale(.3) translate(-30 -30)" fill="currentColor" />
    </svg>
  );
}

/** Google's own mark, in its own colours, as their sign-in rules ask. */
export function GoogleMark() {
  return (
    <svg width="18" height="18" viewBox="0 0 48 48" aria-hidden="true" focusable="false">
      <path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z" />
      <path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z" />
      <path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z" />
      <path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z" />
    </svg>
  );
}
