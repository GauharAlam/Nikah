import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { BrowserRouter, Navigate, NavLink, Route, Routes, useLocation } from 'react-router';
import { api, type Stats } from './api';
import { Icon } from './components/icons';
import { Button, DialogProvider, ToastProvider, useLoad, type Loaded, Sk } from './components/ui';
import { configured, projectId, usingEmulators } from './firebase';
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
import { SignIn } from './pages/SignIn';
import { Team } from './pages/Team';
import { SessionProvider, useSession, useStaff } from './session';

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
      <div className="gate">
        <div className="card">
          <h1>Firebase is not configured</h1>
          <p className="muted">Create <span className="mono">admin/.env.local</span> with the web app settings. See admin/README.md.</p>
        </div>
      </div>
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
      <div className="gate">
        <div className="sk-gate" role="status">
          <span className="sr-only">Loading</span>
          <Sk w={72} h={72} r={18} /><Sk w={190} h={28} r={8} /><Sk w={250} h={12} /><Sk w="100%" h={44} r={10} />
        </div>
      </div>
    );
  }
  if (session.status === 'scholar') return <ScholarShell email={session.email} />;
  if (session.status !== 'ready') return <SignIn />;
  return <Shell />;
}

function Shell() {
  const staff = useStaff();
  const { signOut } = useSession();
  const stats = useLoad(api.stats, []);
  const [open, setOpen] = useState(false);
  const location = useLocation();
  const isAdmin = staff.role === 'admin';

  useEffect(() => setOpen(false), [location.pathname]);
  // Counts stay fresh while a reviewer works through a queue.
  useEffect(() => {
    const t = setInterval(() => void stats.reload(), 60000);
    return () => clearInterval(t);
  }, [stats.reload]);

  const s = stats.data;
  return (
    <StatsContext.Provider value={stats}>
      <div className="mobile-bar">
        <Button small onClick={() => setOpen(true)} aria-label="Open menu">☰</Button>
        Nikah Admin
      </div>
      <div className="shell">
        <nav className={`side ${open ? 'open' : ''}`} aria-label="Main">
          <div className="brand">
            <img src="/logo.png" alt="" />
            <div><b>Nikah Admin</b><small>{usingEmulators ? 'Local emulators' : projectId}</small></div>
          </div>
          <Link to="/" icon="dashboard" label="Dashboard" />
          <div className="nav-group">Review</div>
          <Link to="/review" icon="review" label="Profile reviews" count={s?.queue} />
          <Link to="/documents" icon="documents" label="Documents" count={s?.documents} />
          <Link to="/questions" icon="review" label="Ask a scholar" count={s?.qa} />
          {staff.scholar && <Link to="/desk" icon="documents" label="Questions for you" />}
          <div className="nav-group">Safety</div>
          <Link to="/reports" icon="reports" label="Reports" count={s?.reports} />
          <Link to="/risk" icon="risk" label="Fraud & risk" />
          <Link to="/members" icon="members" label="Members" />
          {isAdmin && (
            <>
              <div className="nav-group">Admin</div>
              <Link to="/payments" icon="payments" label="Payments" />
              <Link to="/team" icon="team" label="Team" />
              <Link to="/bans" icon="risk" label="Bans" />
              <Link to="/announcements" icon="reports" label="Announcements" />
              <Link to="/catalog" icon="payments" label="Products & universities" />
              <Link to="/settings" icon="settings" label="Settings" />
              <Link to="/audit" icon="audit" label="Audit log" />
              {staff.owner && <Link to="/scholars" icon="team" label="Scholars" />}
              {staff.owner && <Link to="/legal" icon="audit" label="Legal records" />}
            </>
          )}
          <div className="side-foot">
            <span className="avatar" aria-hidden="true">{(staff.email ?? '?').charAt(0)}</span>
            <div className="who">{staff.email}</div>
            <div style={{ color: 'var(--side-muted)' }}>{isAdmin ? 'Admin' : 'Reviewer'}</div>
            <Button small onClick={() => void signOut()}>Sign out</Button>
          </div>
        </nav>
        <main className="main">
          <Routes>
            <Route path="/" element={<Dashboard />} />
            <Route path="/review" element={<ReviewQueue />} />
            <Route path="/documents" element={<Documents />} />
            <Route path="/questions" element={<Questions />} />
            {staff.scholar && <Route path="/desk" element={<ScholarDesk />} />}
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
        </main>
      </div>
    </StatsContext.Provider>
  );
}

function Link({ to, icon, label, count }: { to: string; icon: string; label: string; count?: number }) {
  return (
    <NavLink to={to} end={to === '/'} className={({ isActive }) => `nav-link ${isActive ? 'active' : ''}`}>
      <Icon name={icon} />
      {label}
      {count !== undefined && count > 0 && <span className="count" aria-label={`${count} waiting`}>{count}</span>}
    </NavLink>
  );
}

/** Legal records and scholars belong to the owner named in ADMIN_EMAILS. */
function OwnerOnly({ children }: { children: ReactNode }) {
  const staff = useStaff();
  if (!staff.owner) return <div className="card card-pad"><b>Owner only.</b> <span className="muted">Only the owner of Nikah can open this.</span></div>;
  return <>{children}</>;
}

/** A scholar not on the team sees their own questions and nothing else. */
function ScholarShell({ email }: { email: string | null }) {
  const { signOut } = useSession();
  return (
    <div className="shell">
      <nav className="side" aria-label="Main">
        <div className="brand">
          <img src="/logo.png" alt="" />
          <div><b>Nikah</b><small>Ask a scholar</small></div>
        </div>
        <Link to="/" icon="documents" label="Questions for you" />
        <div className="side-foot">
          <span className="avatar" aria-hidden="true">{(email ?? '?').charAt(0)}</span>
          <div className="who">{email}</div>
          <div style={{ color: 'var(--side-muted)' }}>Scholar</div>
          <Button small onClick={() => void signOut()}>Sign out</Button>
        </div>
      </nav>
      <main className="main"><ScholarDesk /></main>
    </div>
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
