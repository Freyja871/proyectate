import { createClient } from 'npm:@supabase/supabase-js@2.118.0';
import { buildHandler } from './handler.ts';
// This administrative key is supplied by Supabase only inside the Edge Function.
const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  {auth:{persistSession:false,autoRefreshToken:false}});
Deno.serve(buildHandler(admin));
