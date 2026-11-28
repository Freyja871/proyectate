import { buildHandler } from './handler.ts';
import type { SupabaseClient } from 'npm:@supabase/supabase-js@2.118.0';

const patientId = '11111111-1111-4111-8111-111111111111';
const organizationId = '22222222-2222-4222-8222-222222222222';
const userId = '33333333-3333-4333-8333-333333333333';
function check(value: unknown, message = 'Assertion failed') { if (!value) throw new Error(message); }
const request = (body: unknown) => new Request('https://example.invalid', {
  method: 'POST', headers: { Authorization: 'Bearer test-session' }, body: JSON.stringify(body),
});

function fake() {
  const calls = { resets: 0, creates: 0, assigned: 0 };
  const state = { authenticated: true, permitted: true, existing: false, ownPending: true, expired: false };
  const admin = {
    auth: {
      getUser: async () => state.authenticated ? { data: { user: { id: userId, email: 'patient@example.com' } }, error: null }
        : { data: { user: null }, error: { message: 'invalid' } },
      admin: {
        getUserById: async () => ({ data: { user: { id: userId, app_metadata: {} } }, error: null }),
        updateUserById: async (id: string) => { check(id === userId); calls.resets++; return { error: null }; },
        createUser: async (options: Record<string, unknown>) => {
          calls.creates++;
          check(options.email_confirm === true);
          return { data: { user: { id: userId } }, error: null };
        },
      },
    },
    rpc: async (name: string, params: Record<string, unknown>) => {
      if (name === 'portal_preparar_invitacion') {
        check(params.p_actor === userId);
        return state.permitted
          ? { data: { email: 'patient@example.com', user_id: state.existing ? userId : null }, error: null }
          : { data: null, error: { message: 'Se requiere administración o medicina activa.' } };
      }
      if (name === 'portal_asignar_invitacion') { calls.assigned++; return { error: null }; }
      if (name === 'portal_finalizar_invitacion') {
        check(params.p_usuario === userId);
        return { data: patientId, error: null };
      }
      throw new Error('Unexpected RPC');
    },
    from: () => {
      const chain = {
        select: () => chain, eq: () => chain, is: () => chain, not: () => chain,
        maybeSingle: async () => ({ error: null, data: state.ownPending ? {
          paciente_id: patientId, correo: 'patient@example.com',
          vence_en: new Date(Date.now() + (state.expired ? -1000 : 10000)).toISOString(),
        } : null }),
      };
      return chain;
    },
  };
  return { calls, state, handler: buildHandler(admin as unknown as SupabaseClient) };
}

Deno.test('Rechaza acceso sin sesión y personal sin autorización', async () => {
  const f = fake();
  f.state.authenticated = false;
  check((await f.handler(request({ action: 'create', patientId, organizationId, email: 'patient@example.com' }))).status === 401);
  f.state.authenticated = true;
  f.state.permitted = false;
  check((await f.handler(request({ action: 'create', patientId, organizationId, email: 'patient@example.com' }))).status === 409);
  check(f.calls.creates === 0 && f.calls.resets === 0);
});

Deno.test('Conserva la contraseña de cuentas que ya existían', async () => {
  const f = fake();
  f.state.existing = true;
  const result = await f.handler(request({ action: 'create', patientId, organizationId, email: 'patient@example.com' }));
  check(result.status === 409);
  check(f.calls.resets === 0 && f.calls.creates === 0);
});

Deno.test('Genera contraseñas aleatorias y asigna la cuenta al expediente pendiente', async () => {
  const f = fake();
  const body = { action: 'create', patientId, organizationId, email: 'patient@example.com' };
  const a = await (await f.handler(request(body))).json();
  const b = await (await f.handler(request(body))).json();
  check(typeof a.password === 'string' && a.password.length >= 20);
  check(a.password !== b.password);
  check(f.calls.creates === 2 && f.calls.assigned === 2);
});

Deno.test('Una activación vencida no permite cambiar la contraseña ni abrir el expediente', async () => {
  const f = fake();
  f.state.expired = true;
  const result = await f.handler(request({ action: 'complete', password: 'new-personal-password' }));
  check(result.status === 409);
  check(f.calls.resets === 0 && f.calls.assigned === 0);
});

Deno.test('La activación modifica exclusivamente la cuenta de la sesión validada', async () => {
  const f = fake();
  const result = await f.handler(request({ action: 'complete', password: 'personal-password-example' }));
  check(result.status === 200);
  check(f.calls.resets === 1);
});
