import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { BrowserRouter, Navigate, NavLink, Route, Routes, useLocation } from 'react-router';
import { api, type Stats } from './api';
import { Button, DialogProvider, Loading, ToastProvider, useLoad, type Loaded } from './components/ui';
import { configured, projectId, usingEmulators } from './firebase';
import { AuditLog } from './pages/AuditLog';
import { Dashboard } from './pages/Dashboard';
import { Documents } from './pages/Documents';
import { MemberDetail } from './pages/MemberDetail';
import { Members } from './pages/Members';
import { Payments } from './pages/Payments';
import { Reports } from './pages/Reports';
import { ReviewQueue } from './pages/ReviewQueue';
import { Risk } from './pages/Risk';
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
  if (session.status === 'loading') return <div className="gate"><Loading label="Checking your access…" /></div>;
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
          <Link to="/" label="Dashboard" />
          <div className="nav-group">Review</div>
          <Link to="/review" label="Profile reviews" count={s?.queue} />
          <Link to="/documents" label="Documents" count={s?.documents} />
          <div className="nav-group">Safety</div>
          <Link to="/reports" label="Reports" count={s?.reports} />
          <Link to="/risk" label="Fraud & risk" />
          <Link to="/members" label="Members" />
          {isAdmin && (
            <>
              <div className="nav-group">Admin</div>
              <Link to="/payments" label="Payments" />
              <Link to="/team" label="Team" />
              <Link to="/settings" label="Settings" />
              <Link to="/audit" label="Audit log" />
            </>
          )}
          <div className="side-foot">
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
            <Route path="/reports" element={<Reports />} />
            <Route path="/risk" element={<Risk />} />
            <Route path="/members" element={<Members />} />
            <Route path="/members/:uid" element={<MemberDetail />} />
            <Route path="/payments" element={<AdminOnly><Payments /></AdminOnly>} />
            <Route path="/team" element={<AdminOnly><Team /></AdminOnly>} />
            <Route path="/settings" element={<AdminOnly><Settings /></AdminOnly>} />
            <Route path="/audit" element={<AdminOnly><AuditLog /></AdminOnly>} />
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </main>
      </div>
    </StatsContext.Provider>
  );
}

function Link({ to, label, count }: { to: string; label: string; count?: number }) {
  return (
    <NavLink to={to} end={to === '/'} className={({ isActive }) => `nav-link ${isActive ? 'active' : ''}`}>
      {label}
      {count !== undefined && count > 0 && <span className="count" aria-label={`${count} waiting`}>{count}</span>}
    </NavLink>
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
