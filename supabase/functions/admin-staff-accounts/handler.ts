import { type SupabaseClient } from 'npm:@supabase/supabase-js@2.118.0';

const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: {'Content-Type':'application/json','Cache-Control':'no-store'},
});
const uuid = (value: unknown): value is string => typeof value === 'string' &&
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);

export function buildHandler(admin: SupabaseClient) {
  return async (request: Request) => {
    if (request.method !== 'POST') return json({error:'Método inválido.'},405);
    try {
      const jwt=(request.headers.get('Authorization')??'').replace(/^Bearer\s+/i,'');
      const identity=await admin.auth.getUser(jwt);
      if(identity.error || !identity.data.user) return json({error:'Inicia sesión como administrador.'},401);
      const actor=identity.data.user.id;
      const raw=await request.text();
      if(raw.length>8192) return json({error:'Solicitud inválida.',allow_credentials_edit:true},400);
      let body;
      try {body=JSON.parse(raw);} catch {return json({error:'Solicitud inválida.',allow_credentials_edit:true},400);}
      if(!body || !uuid(body.requestId) || !uuid(body.organizationId) ||
        !['medico','enfermeria'].includes(body.role) ||
        typeof body.email!=='string' || typeof body.fullName!=='string' ||
        typeof body.employeeNumber!=='string' || typeof body.password!=='string' ||
        body.password.length<12 || body.password.length>128 ||
        (body.license!=null && typeof body.license!=='string') ||
        (body.specialty!=null && typeof body.specialty!=='string')) {
        return json({error:'Completa los datos y usa una contraseña de 12 a 128 caracteres.',allow_credentials_edit:true},400);
      }
      const args={p_solicitud:body.requestId,p_actor:actor,p_org:body.organizationId,
        p_correo:body.email,p_nombre:body.fullName,p_numero:body.employeeNumber,
        p_rol:body.role,p_cedula:body.license??null,p_especialidad:body.specialty??null};
      let prepared=await admin.rpc('admin_preparar_personal',args);
      if(prepared.error) return json({error:prepared.error.message,
        allow_credentials_edit:prepared.error.code==='22023' || prepared.error.message.startsWith('Ya existe una cuenta')},409);
      if(prepared.data.complete) return json({created:true,email:prepared.data.email,role:body.role});
      let userId=prepared.data.user_id as string | null;
      if(!userId){
        const created=await admin.auth.admin.createUser({
          email:prepared.data.email,password:body.password,email_confirm:true,
          user_metadata:{nombre_completo:body.fullName.trim()},
          app_metadata:{criph_staff_request:body.requestId,criph_staff_org:body.organizationId,criph_staff_creator:actor},
        });
        if(created.error || !created.data.user){
          // A duplicate retry may have created the same account while this
          // request waited. Only resume a server-tagged account from this nonce.
          prepared=await admin.rpc('admin_preparar_personal',args);
          if(prepared.error || !prepared.data.user_id) return json({error:'No se pudo crear la cuenta. Comprueba el correo y vuelve a intentar.',allow_credentials_edit:false},409);
          userId=prepared.data.user_id;
        } else userId=created.data.user.id;
      }
      const saved=await admin.rpc('admin_finalizar_personal',{...args,p_usuario:userId});
      if(saved.error) return json({error:'La cuenta está pendiente de completar. '+saved.error.message+' Reintenta con el mismo correo y contraseña.',allow_credentials_edit:false},409);
      return json({created:true,email:prepared.data.email,role:body.role});
    } catch {
      return json({error:'No se pudo confirmar el registro. Reintenta con los mismos datos de acceso.',allow_credentials_edit:false},503);
    }
  };
}
