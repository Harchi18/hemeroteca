-- Una copia de la colección por usuario. Ejecutar en Supabase > SQL Editor.

create table public.copias (
  user_id     uuid primary key default auth.uid()
              references auth.users (id) on delete cascade,
  datos       jsonb not null
              check (jsonb_typeof(datos) = 'object' and octet_length(datos::text) < 2000000),
  -- La app solo guarda si la revisión sigue siendo la que leyó. Así dos móviles
  -- a la vez no se pisan.
  revision    bigint not null default 1 check (revision > 0),
  actualizado timestamptz not null default now()
);

alter table public.copias enable row level security;

create policy "copias: solo la mía" on public.copias
  for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

revoke all on public.copias from anon, authenticated;
grant select, insert on public.copias to authenticated;
grant update (datos, revision) on public.copias to authenticated;

create function public.marcar_actualizado() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.actualizado := now();
  return new;
end;
$$;

create trigger copias_actualizado before update on public.copias
  for each row execute function public.marcar_actualizado();

-- Borrar la cuenta desde la app. La copia cae con ella (on delete cascade).
create function public.borrar_cuenta() returns void
language sql security definer set search_path = '' as $$
  delete from auth.users where id = (select auth.uid());
$$;

revoke all on function public.borrar_cuenta() from public, anon;
grant execute on function public.borrar_cuenta() to authenticated;
