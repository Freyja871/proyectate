import type { SupabaseClient } from 'npm:@supabase/supabase-js@2.118.0';
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{'Content-Type':'application/json','Cache-Control':'no-store'}});
export function buildHandler(admin: SupabaseClient) { return async (request: Request)=>{
  if(request.method!=='POST') return json({error:'Método inválido.'},405);
  try {
    const raw=await request.text();
    if(raw.length>4096) return json({error:'Solicitud inválida.'},400);
    const body=JSON.parse(raw);
    const action=body.action;
    if(action==='health') return json({status:'ok',version:1});
    if(!['create','status','cancel','redeem'].includes(action)) return json({error:'Acción inválida.'},400);
    if(typeof body.secret!=='string'||! /^[0-9a-f]{64}$/.test(body.secret)) return json({error:'Solicitud inválida.'},400);
    let result;
    if(action==='create') {
      if(typeof body.email!=='string'||body.email.length>254||!body.email.includes('@')) return json({error:'Escribe tu correo.'},400);
      result=await admin.rpc('nfc_pc_crear',{p_email:body.email,p_secreto:body.secret});
    } else {
      if(typeof body.id!=='string'||!/^[0-9a-f-]{36}$/.test(body.id)) return json({error:'Solicitud inválida.'},400);
      const params={p_id:body.id,p_secreto:body.secret};
      if(action==='status') result=await admin.rpc('nfc_pc_estado',params);
      if(action==='cancel') result=await admin.rpc('nfc_pc_cancelar',params);
      if(action==='redeem') {
        const claim=await admin.rpc('nfc_pc_consumir',params);
        if(claim.error||!claim.data) return json({error:'Solicitud vencida, cancelada o sin autorización.'},409);
        const user=await admin.auth.admin.getUserById(claim.data);
        if(user.error||!user.data.user?.email) {
          return json({error:'La cuenta no está disponible.'},403);
        }
        const link=await admin.auth.admin.generateLink({type:'magiclink',email:user.data.user.email});
        if(link.error||!link.data.properties?.hashed_token) return json({error:'No se pudo autorizar el acceso. Inicia otro intento.'},503);
        // Mint a separate Auth session through verifyOtp; do not copy the phone's session.
        return json({token_hash:link.data.properties.hashed_token,type:'email'});
      }
    }
    if(result?.error) return json({error:'No se pudo completar la solicitud. Espera un momento e intenta de nuevo.'},409);
    return json(result?.data ?? {ok:true});
  } catch { return json({error:'No se pudo completar la solicitud.'},400); }
};
}
