import { useEffect, useState, type ReactNode } from 'react';
import { useLocation } from 'react-router-dom';
import { supabase } from '../lib/supabaseClient';
import SiteDisabledPage from '../pages/SiteDisabledPage';

interface SiteStatus {
  is_active: boolean;
  customer_message: string | null;
  days_until_due: number;
  is_overdue: boolean;
}

type AccessState =
  | { phase: 'loading' }
  | { phase: 'active'; status?: SiteStatus }
  | { phase: 'disabled'; status: SiteStatus }
  | { phase: 'unavailable' };

export default function SiteAccessGate({ children }: { children: ReactNode }) {
  const { pathname } = useLocation();
  const isManagementRoute =
    pathname === '/dev/control' ||
    pathname === '/admin' ||
    pathname.startsWith('/admin/');

  const [retryCount, setRetryCount] = useState(0);
  const [access, setAccess] = useState<AccessState>({ phase: 'loading' });

  useEffect(() => {
    let mounted = true;

    if (isManagementRoute) {
      setAccess({ phase: 'active' });
      return () => {
        mounted = false;
      };
    }

    const checkStatus = async () => {
      try {
        const { data, error } = await supabase.rpc('get_site_status');
        if (error) throw error;

        const status = Array.isArray(data) ? (data[0] as SiteStatus | undefined) : undefined;
        if (!status || typeof status.is_active !== 'boolean') {
          throw new Error('Site status response was empty or invalid.');
        }

        if (mounted) {
          setAccess(status.is_active
            ? { phase: 'active', status }
            : { phase: 'disabled', status });
        }
      } catch (error) {
        console.error('Unable to verify site access status:', error);
        // Do not silently treat an unknown subscription state as paid/active.
        if (mounted) setAccess({ phase: 'unavailable' });
      }
    };

    void checkStatus();
    const interval = window.setInterval(() => void checkStatus(), 60_000);

    return () => {
      mounted = false;
      window.clearInterval(interval);
    };
  }, [isManagementRoute, retryCount]);

  if (isManagementRoute || (access.phase === 'active' && access.status)) {
    return (
      <>
        {access.phase === 'active' && access.status &&
          (access.status.days_until_due <= 7 || access.status.is_overdue) && (
            <div role="status" style={styles.warning}>
              <strong>
                {access.status.is_overdue
                  ? 'Payment is overdue'
                  : `Payment due in ${access.status.days_until_due} day${access.status.days_until_due === 1 ? '' : 's'}`}
              </strong>
              <span>
                {access.status.customer_message ||
                  'Please contact the site administrator to arrange payment before access is suspended.'}
              </span>
            </div>
          )}
        {children}
      </>
    );
  }

  if (access.phase === 'disabled') {
    return (
      <SiteDisabledPage
        message={access.status.customer_message || undefined}
      />
    );
  }

  if (access.phase === 'unavailable') {
    return (
      <main style={styles.statePage}>
        <section style={styles.stateCard}>
          <h1 style={styles.heading}>Store temporarily unavailable</h1>
          <p style={styles.copy}>
            We cannot currently verify this store's access status. Please try again shortly.
          </p>
          <button type="button" onClick={() => setRetryCount((count) => count + 1)} style={styles.button}>
            Retry
          </button>
        </section>
      </main>
    );
  }

  return (
    <main style={styles.statePage} aria-live="polite">
      <section style={styles.stateCard}>
        <div style={styles.spinner} />
        <p style={styles.copy}>Checking store availability…</p>
      </section>
    </main>
  );
}

const styles: Record<string, React.CSSProperties> = {
  warning: {
    display: 'flex',
    flexWrap: 'wrap',
    alignItems: 'center',
    gap: '0.5rem 1rem',
    padding: '0.8rem 1.25rem',
    background: '#fff7e6',
    borderBottom: '1px solid #f2cc7d',
    color: '#694500',
    fontSize: '0.9rem',
  },
  statePage: {
    minHeight: '100vh',
    display: 'grid',
    placeItems: 'center',
    padding: '2rem 1rem',
    background: '#f4f7fb',
  },
  stateCard: {
    width: 'min(100%, 440px)',
    padding: '2rem',
    borderRadius: '14px',
    background: '#fff',
    boxShadow: '0 8px 28px rgba(15, 31, 61, 0.10)',
    textAlign: 'center',
  },
  heading: {
    margin: '0 0 0.75rem',
    color: '#14243a',
    fontSize: '1.4rem',
    fontWeight: 700,
  },
  copy: {
    color: '#526176',
    lineHeight: 1.6,
  },
  button: {
    marginTop: '0.75rem',
    padding: '0.7rem 1.2rem',
    border: 0,
    borderRadius: '8px',
    background: '#155eef',
    color: '#fff',
    fontWeight: 600,
    cursor: 'pointer',
  },
  spinner: {
    width: 34,
    height: 34,
    margin: '0 auto 1rem',
    border: '3px solid #d9e2ef',
    borderTopColor: '#155eef',
    borderRadius: '50%',
    animation: 'spin 0.9s linear infinite',
  },
};
