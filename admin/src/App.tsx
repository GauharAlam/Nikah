import type { User } from 'firebase/auth';
import { createContext, Fragment, useContext, useEffect, useState, type FormEvent, type ReactNode } from 'react';
import { BrowserRouter, Navigate, NavLink, Route, Routes, useLocation, useNavigate } from 'react-router';
import { api, type Stats } from './api';
import { AccountMenu } from './components/Account';
import { Icon, Lattice } from './components/icons';
import { DialogProvider, ToastProvider, useLoad, type Loaded, Sk } from './components/ui';
import { configured, usingEmulators } from './firebase';
import { HOME, menuFor, pageAt, type Area, type PageInfo } from './nav';
import { Agents } from './pages/Agents';
import { AuditLog } from './pages/AuditLog';
import { Announcements } from './pages/Announcements';
import { Bans } from './pages/Bans';
import { Catalog } from './pages/Catalog';
import { LegalRecords, LegalRecordView } from './pages/Legal';
import { Dashboard } from './pages/Dashboard';
import { Documents } from './pages/Documents';
import { MemberDetail } from './pages/MemberDetail';
import { Members } from './pages/Members';
import { Payments } from './pages/Payments';
import { Questions } from './pages/Questions';
import { Reports } from './pages/Reports';
import { ReviewQueue } from './pages/ReviewQueue';
import { Risk } from './pages/Risk';
import { ScholarDesk } from './pages/ScholarDesk';
import { Scholars } from './pages/Scholars';
import { Settings } from './pages/Settings';
import { GateFrame, SignIn } from './pages/SignIn';
import { Support } from './pages/Support';
import { Team } from './pages/Team';
import { staffTitle, type StaffTitle } from './people';
import { SessionProvider, useSession, useStaff } from './session';
import { applyTheme, nextTheme, storedTheme, type ThemeChoice } from './theme';

const StatsContext = createContext<Loaded<Stats> | null>(null);

/** Counts for the sidebar and dashboard. Pages call reload() after an action. */
export function useStats(): Loaded<Stats> {
  const ctx = useContext(StatsContext);
  if (!ctx) throw new Error('useStats outside the signed-in shell');
  return ctx;
}

export function App() {
  if (!configured && !usingEmulators) {
    return (
      <GateFrame>
        <h1>Firebase is not configured</h1>
        <p className="muted">Create <span className="mono">admin/.env.local</span> with the web app settings. See admin/README.md.</p>
      </GateFrame>
    );
  }
  return (
    <ToastProvider>
      <DialogProvider>
        <SessionProvider>
          <BrowserRouter>
            <Gate />
          </BrowserRouter>
        </SessionProvider>
      </DialogProvider>
    </ToastProvider>
  );
}

function Gate() {
  const { session } = useSession();
  if (session.status === 'loading') {
    return (
      <GateFrame>
        <div className="sk-stack" role="status" style={{ gap: 18 }}>
          <span className="sr-only">Loading</span>
          <Sk w={130} h={28} r={8} /><Sk w={230} h={12} /><Sk w="100%" h={46} r={11} /><Sk w="100%" h={44} r={11} /><Sk w="100%" h={44} r={11} />
        </div>
      </GateFrame>
    );
  }
  if (session.status === 'scholar') return <ScholarShell user={session.user} />;
  if (session.status !== 'ready') return <SignIn />;
  return <Shell />;
}

const THEME_WORDS: Record<ThemeChoice, string> = { auto: 'Same as this computer', light: 'Light', dark: 'Dark' };

function ThemeButton() {
  const [choice, setChoice] = useState<ThemeChoice>(storedTheme);
  const change = () => {
    const next = nextTheme(choice);
    applyTheme(next);
    setChoice(next);
  };
  const words = `Theme: ${THEME_WORDS[choice]}. Change`;
  return <button type="button" className="round" aria-label={words} title={words} onClick={change}><Icon name={choice} /></button>;
}

/** Finds a member from any page. The Members page shows who matched. */
function Finder() {
  const [text, setText] = useState('');
  const navigate = useNavigate();
  const go = (e: FormEvent) => {
    e.preventDefault();
    if (!text.trim()) return;
    navigate(`/members?q=${encodeURIComponent(text.trim())}`);
    setText('');
  };
  return (
    <form className="finder" onSubmit={go}>
      <Icon name="search" />
      <input className="input" value={text} onChange={(e) => setText(e.target.value)} placeholder="Find by name, email or phone" aria-label="Find someone" />
    </form>
  );
}

function Frame({ name, note, home, menu, finder, user, title, children }: {
  name: string; note: string; home: Area; menu: ReactNode; finder?: boolean; user: User; title: StaffTitle; children: ReactNode;
}) {
  const [open, setOpen] = useState(false);
  const location = useLocation();
  useEffect(() => { setOpen(false); window.scrollTo(0, 0); }, [location.pathname]);
  return (
    <div className="shell">
      <nav className={`side ${open ? 'open' : ''}`} aria-label="Main">
        <NavLink to="/" className="brand" aria-label="MyQalb Admin home">
          <img src="/logo.png" alt="" /><span><b>{name}</b><small>{note}</small></span>
        </NavLink>
        {menu}
        <Lattice />
      </nav>
      {open && <button type="button" className="side-shade" aria-label="Close menu" onClick={() => setOpen(false)} />}
      <div className="page" data-area={finder ? pageAt(location.pathname).area : home}>
        <div className="topbar">
          <button type="button" className="round only-phone" aria-label="Open menu" onClick={() => setOpen(true)}><Icon name="menu" /></button>
          {finder && <Finder />}
          <span className="spacer" />
          <ThemeButton />
          <AccountMenu user={user} title={title} />
        </div>
        <main className="main">{children}</main>
      </div>
    </div>
  );
}

function Shell() {
  const staff = useStaff();
  const stats = useLoad(api.stats, []);

  // Counts stay fresh while a reviewer works through a queue.
  useEffect(() => {
    const t = setInterval(() => void stats.reload(), 60000);
    return () => clearInterval(t);
  }, [stats.reload]);

  const s = stats.data;
  const menu = (
    <>
      <PageLink page={HOME} />
      {menuFor(staff).map((g) => (
        <Fragment key={g.title}>
          <div className="nav-group">{g.title}</div>
          {g.pages.map((p) => <PageLink key={p.path} page={p} count={s && p.count ? p.count(s) : undefined} />)}
        </Fragment>
      ))}
    </>
  );
  return (
    <StatsContext.Provider value={stats}>
      <Frame name="MyQalb" note={usingEmulators ? 'Admin, local emulators' : 'Admin'} home="review" menu={menu} finder
        user={staff.user} title={staffTitle(staff.role, staff.owner)}>
          <Routes>
            <Route path="/" element={<Dashboard />} />
            <Route path="/review" element={<ReviewQueue />} />
            <Route path="/documents" element={<Documents />} />
            <Route path="/questions" element={<Questions />} />
            {staff.scholar && <Route path="/desk" element={<ScholarDesk />} />}
            <Route path="/support" element={<AdminOnly><Support /></AdminOnly>} />
            <Route path="/support/:uid" element={<AdminOnly><Support /></AdminOnly>} />
            <Route path="/agents" element={<AdminOnly><Agents /></AdminOnly>} />
            <Route path="/scholars" element={<OwnerOnly><Scholars /></OwnerOnly>} />
            <Route path="/reports" element={<Reports />} />
            <Route path="/risk" element={<Risk />} />
            <Route path="/members" element={<Members />} />
            <Route path="/members/:uid" element={<MemberDetail />} />
            <Route path="/payments" element={<AdminOnly><Payments /></AdminOnly>} />
            <Route path="/team" element={<AdminOnly><Team /></AdminOnly>} />
            <Route path="/settings" element={<AdminOnly><Settings /></AdminOnly>} />
            <Route path="/audit" element={<AdminOnly><AuditLog /></AdminOnly>} />
            <Route path="/bans" element={<AdminOnly><Bans /></AdminOnly>} />
            <Route path="/announcements" element={<AdminOnly><Announcements /></AdminOnly>} />
            <Route path="/catalog" element={<AdminOnly><Catalog /></AdminOnly>} />
            <Route path="/legal" element={<OwnerOnly><LegalRecords /></OwnerOnly>} />
            <Route path="/legal/:id" element={<OwnerOnly><LegalRecordView /></OwnerOnly>} />
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
      </Frame>
    </StatsContext.Provider>
  );
}

function PageLink({ page, count }: { page: PageInfo; count?: number }) {
  return (
    <NavLink to={page.path} end={page.path === '/'} data-area={page.area} className={({ isActive }) => `nav-link ${isActive ? 'active' : ''}`}>
      <span className="nav-icon"><Icon name={page.icon} /></span>
      {page.label}
      {count !== undefined && count > 0 && <span className="count" aria-label={`${count} waiting`}>{count}</span>}
    </NavLink>
  );
}

/** Legal records and scholars belong to the owner named in ADMIN_EMAILS. */
function OwnerOnly({ children }: { children: ReactNode }) {
  const staff = useStaff();
  if (!staff.owner) return <div className="card card-pad"><b>Owner only.</b> <span className="muted">Only the owner of MyQalb can open this.</span></div>;
  return <>{children}</>;
}

/** A scholar not on the team sees their own questions and nothing else. */
function ScholarShell({ user }: { user: User }) {
  return (
    <Frame name="MyQalb" note="Community answers" home="review" user={user} title="Scholar"
      menu={<PageLink page={{ path: '/', label: 'Questions for you', icon: 'desk', area: 'review' }} />}>
      <ScholarDesk />
    </Frame>
  );
}

/** The server refuses these calls for reviewers anyway. This keeps the page honest. */
function AdminOnly({ children }: { children: ReactNode }) {
  const staff = useStaff();
  if (staff.role !== 'admin') {
    return <div className="card card-pad"><b>Admins only.</b> <span className="muted">Ask an admin if you need this.</span></div>;
  }
  return <>{children}</>;
}
