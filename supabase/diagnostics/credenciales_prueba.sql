-- Diagnóstico de solo lectura. Ejecutar en SQL Editor como administrador.
-- No muestra contraseñas, hashes ni tokens, y no modifica cuentas o roles.
with correos(correo) as (
  values ('Lamora1q@gmail.com'), ('Lamora1@gmail.com'),
         ('aswattsonp@gmail.com'), ('PapasConPollo2@gmail.com'),
         ('Jesusdelahuerta@gmail.com'), ('MedicoPrueba2@gmail.com')
)
select c.correo as correo_buscado,
       u.email as correo_en_auth,
       u.id is not null as existe_en_authentication,
       u.email_confirmed_at is not null as correo_confirmado,
       coalesce(u.banned_until > now(), false) as cuenta_bloqueada,
       p.id is not null as tiene_perfil,
       m.rol,
       m.activa as membresia_activa,
       m.organizacion_id
from correos c
left join auth.users u on lower(u.email) = lower(c.correo)
left join public.usuarios p on p.id = u.id
left join public.membresias m on m.usuario_id = p.id
order by lower(c.correo), m.organizacion_id;
