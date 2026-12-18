import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import { MemoryRouter, Route, Routes } from 'react-router-dom';
import ProtectedRoute from './ProtectedRoute';

vi.mock('../lib/supabaseClient', () => ({
  supabase: { auth: { getUser: vi.fn() }, from: vi.fn() },
}));
import { supabase } from '../lib/supabaseClient';
const mockedGetUser = supabase.auth.getUser as ReturnType<typeof vi.fn>;
const mockedFrom = supabase.from as ReturnType<typeof vi.fn>;

function renderProtectedRoute() {
  return render(
    <MemoryRouter initialEntries={['/admin/dashboard']}>
      <Routes>
        <Route path="/admin/login" element={<div>Login Page</div>} />
        <Route element={<ProtectedRoute />}>
          <Route path="/admin/dashboard" element={<div>Protected Content</div>} />
        </Route>
      </Routes>
    </MemoryRouter>,
  );
}
describe('ProtectedRoute admin authorization', () => {
  beforeEach(() => { vi.clearAllMocks(); });
  it('redirects unauthenticated users', async () => {
    mockedGetUser.mockResolvedValue({ data: { user: null }, error: null });
    renderProtectedRoute();
    await waitFor(() => expect(screen.getByText('Login Page')).toBeDefined());
    expect(screen.queryByText('Protected Content')).toBeNull();
  });
  it('redirects authenticated non-admin users', async () => {
    mockedGetUser.mockResolvedValue({ data: { user: { id: 'customer-123' } }, error: null });
    mockedFrom.mockReturnValue({ select: () => ({ eq: () => ({
      maybeSingle: async () => ({ data: null, error: null }),
    }) }) });
    renderProtectedRoute();
    await waitFor(() => expect(screen.getByText('Login Page')).toBeDefined());
    expect(screen.queryByText('Protected Content')).toBeNull();
  });
  it('allows a user present in the admins table', async () => {
    mockedGetUser.mockResolvedValue({ data: { user: { id: 'admin-123' } }, error: null });
    mockedFrom.mockReturnValue({ select: () => ({ eq: () => ({
      maybeSingle: async () => ({ data: { user_id: 'admin-123' }, error: null }),
    }) }) });
    renderProtectedRoute();
    await waitFor(() => expect(screen.getByText('Protected Content')).toBeDefined());
    expect(screen.queryByText('Login Page')).toBeNull();
  });
});
