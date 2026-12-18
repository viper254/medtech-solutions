import { useEffect, useState } from 'react';
import { Navigate, Outlet } from 'react-router-dom';
import { supabase } from '../lib/supabaseClient';
import LoadingSpinner from './LoadingSpinner';

const ProtectedRoute = () => {
  const [loading, setLoading] = useState(true);
  const [authorized, setAuthorized] = useState(false);

  useEffect(() => {
    let active = true;
    async function verifyAdmin() {
      try {
        const { data: { user }, error: authError } = await supabase.auth.getUser();
        if (authError || !user) {
          if (active) { setAuthorized(false); setLoading(false); }
          return;
        }
        const { data, error } = await supabase
          .from('admins').select('user_id').eq('user_id', user.id).maybeSingle();
        if (active) {
          setAuthorized(Boolean(data && !error));
          setLoading(false);
        }
      } catch {
        if (active) { setAuthorized(false); setLoading(false); }
      }
    }
    void verifyAdmin();
    return () => { active = false; };
  }, []);

  if (loading) return <LoadingSpinner />;
  if (!authorized) return <Navigate to="/admin/login" replace />;
  return <Outlet />;
};
export default ProtectedRoute;
