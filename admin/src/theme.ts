// Light, dark, or whatever the computer uses. The choice stays on this computer.
export type ThemeChoice = 'auto' | 'light' | 'dark';
const KEY = 'nikah-admin-theme';
const ORDER: ThemeChoice[] = ['auto', 'light', 'dark'];

export const nextTheme = (c: ThemeChoice): ThemeChoice => ORDER[(ORDER.indexOf(c) + 1) % ORDER.length];
export const resolveTheme = (c: ThemeChoice, systemDark: boolean): 'light' | 'dark' =>
  (c === 'auto' ? (systemDark ? 'dark' : 'light') : c);
export const readChoice = (stored: string | null): ThemeChoice => (stored === 'light' || stored === 'dark' ? stored : 'auto');

const system = () => window.matchMedia('(prefers-color-scheme: dark)');

/** A browser that blocks storage still gets a theme, only not a remembered one. */
export function storedTheme(): ThemeChoice {
  try { return readChoice(localStorage.getItem(KEY)); } catch { return 'auto'; }
}

export function applyTheme(choice: ThemeChoice): void {
  document.documentElement.dataset.theme = resolveTheme(choice, system().matches);
  try { localStorage.setItem(KEY, choice); } catch { /* not remembered */ }
}

/** Before the first paint, and again when the computer changes its own theme. */
export function startTheme(): void {
  applyTheme(storedTheme());
  system().addEventListener('change', () => applyTheme(storedTheme()));
}
