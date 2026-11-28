import { type SupabaseClient } from 'npm:@supabase/supabase-js@2.118.0';
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' },
});
async function digest(value: string) {
  const bytes = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value));
  return Array.from(new Uint8Array(bytes), b => b.toString(16).padStart(2, '0')).join('');
}
const uuid = (value: unknown): value is string =>
  typeof value === 'string' && /^[0-9a-f-]{36}$/i.test(value);

export function buildHandler(admin: SupabaseClient) {
  return async (request: Request) => {
  if (request.method !== 'POST') return json({ error: 'Método inválido.' }, 405);
  try {
    const raw = await request.text();
    if (raw.length > 4096) return json({ error: 'Solicitud inválida.' }, 400);
    const body = JSON.parse(raw);
    if (body.action === 'health') return json({ version: 1 });
    const authorization = request.headers.get('Authorization') ?? '';
    const jwt = authorization.replace(/^Bearer\s+/i, '');
    const { data: identity, error: authError } = await admin.auth.getUser(jwt);
    if (authError || !identity.user) return json({ error: 'Inicia sesión para continuar.' }, 401);
    const user = identity.user;
    if (body.action === 'complete') {
      const { data: pending, error } = await admin.from('portal_invitaciones')
        .select('paciente_id,correo,vence_en,clave_temporal_hash').eq('usuario_id', user.id)
        .is('completada_en', null).maybeSingle();
      if (error) throw error;
      if (!pending) {
        const completed = await admin.from('portal_invitaciones').select('paciente_id')
          .eq('usuario_id', user.id).not('completada_en', 'is', null).maybeSingle();
        if (completed.data) return json({ active: true });
        return json({ error: 'No hay una activación pendiente.' }, 409);
      }
      if (Date.parse(pending.vence_en) <= Date.now() || user.email?.toLowerCase() !== pending.correo) {
        return json({ error: 'La contraseña temporal venció. Solicita otra al personal.' }, 409);
      }
      if (typeof body.password !== 'string' || body.password.length < 12 || body.password.length > 128) {
        return json({ error: 'Elige una contraseña de entre 12 y 128 caracteres.' }, 400);
      }
      if (await digest(body.password) === pending.clave_temporal_hash) {
        return json({ error: 'Elige una contraseña diferente de la temporal.' }, 400);
      }
      // The account ID comes exclusively from the verified session.
      const changed = await admin.auth.admin.updateUserById(user.id, { password: body.password });
      if (changed.error && changed.error.code !== 'same_password') return json({ error: 'Elige una contraseña diferente de la temporal e intenta de nuevo.' }, 400);
      const linked = await admin.rpc('portal_finalizar_invitacion', { p_usuario: user.id });
      if (linked.error) return json({ error: linked.error.message }, 409);
      return json({ active: true });
    }
    if (body.action !== 'create' || !uuid(body.patientId) || !uuid(body.organizationId) ||
        typeof body.email !== 'string') return json({ error: 'Solicitud inválida.' }, 400);
    const prepared = await admin.rpc('portal_preparar_invitacion', {
      p_actor: user.id, p_org: body.organizationId, p_paciente: body.patientId, p_correo: body.email,
    });
    if (prepared.error) return json({ error: prepared.error.message }, 409);
    const invite = prepared.data;
    const bytes = crypto.getRandomValues(new Uint8Array(16));
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    const password = 'Criph-' + Array.from(bytes, b => alphabet[b % alphabet.length]).join('');
    let userId = invite.user_id;
    if (userId) {
      const existing = await admin.auth.admin.getUserById(userId);
      if (existing.error || existing.data.user?.app_metadata?.criph_provisioned_patient !== body.patientId) {
        return json({ error: 'Ya existe una cuenta con este correo. Administración puede vincular la cuenta existente; se conserva su contraseña.' }, 409);
      }
      // A password can only be reissued while that provisioned account is pending.
      const pending = await admin.from('portal_invitaciones').select('paciente_id')
        .eq('paciente_id', body.patientId).is('completada_en', null).maybeSingle();
      if (!pending.data) return json({ error: 'La cuenta ya está activada.' }, 409);
      const reset = await admin.auth.admin.updateUserById(userId, { password });
      if (reset.error) throw reset.error;
    } else {
      const created = await admin.auth.admin.createUser({
        email: invite.email, password, email_confirm: true,
        app_metadata: { criph_provisioned_patient: body.patientId },
      });
      if (created.error || !created.data.user) return json({ error: 'No se pudo crear la cuenta. Comprueba el correo y reintenta.' }, 409);
      userId = created.data.user.id;
    }
    const assigned = await admin.rpc('portal_asignar_invitacion', {
      p_paciente: body.patientId, p_usuario: userId, p_digest: await digest(password),
    });
    if (assigned.error) return json({ error: 'La cuenta se creó, pero falta asociarla. Reintenta en un minuto.' }, 503);
    return json({ password, email: invite.email, expires_hours: 24 });
  } catch {
    return json({ error: 'No se pudo completar la operación. Intenta de nuevo.' }, 503);
  }
};
}
