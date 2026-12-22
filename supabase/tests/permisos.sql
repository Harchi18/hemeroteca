-- Comprueba que nadie puede ver ni tocar la copia de otro. Se ejecuta en el SQL
-- Editor y acaba siempre en error a propósito: así se deshace todo.
do $$
declare a uuid := gen_random_uuid(); b uuid := gen_random_uuid(); n int;
begin
  insert into auth.users (id, email) values (a, 'a@example.com'), (b, 'b@example.com');

  set local role authenticated;
  perform set_config('request.jwt.claims', json_build_object('sub', a, 'role', 'authenticated')::text, true);
  insert into public.copias (datos) values ('{"v":1}');
  update public.copias set datos = '{"v":2}', revision = 2 where revision = 1;
  get diagnostics n = row_count; assert n = 1, 'no puedo guardar la mía';
  update public.copias set datos = '{"v":3}', revision = 2 where revision = 1;
  get diagnostics n = row_count; assert n = 0, 'una revisión vieja pisa a la nueva';
  begin
    update public.copias set user_id = b;
    assert false, 'puedo regalar mi copia';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims', json_build_object('sub', b, 'role', 'authenticated')::text, true);
  select count(*) into n from public.copias; assert n = 0, 'veo la copia de otro';
  update public.copias set datos = '{}';
  get diagnostics n = row_count; assert n = 0, 'cambio la copia de otro';
  begin
    insert into public.copias (user_id, datos) values (a, '{}');
    assert false, 'escribo en nombre de otro';
  exception when insufficient_privilege or unique_violation then null; end;
  perform public.borrar_cuenta();

  set local role anon;
  begin
    perform 1 from public.copias;
    assert false, 'se puede leer sin sesión';
  exception when insufficient_privilege then null; end;

  reset role;
  select count(*) into n from auth.users where id = b; assert n = 0, 'no se borra la cuenta';
  select count(*) into n from auth.users where id = a; assert n = 1, 'se borra la cuenta de otro';
  delete from auth.users where id = a;
  select count(*) into n from public.copias; assert n = 0, 'quedan copias sin dueño';

  raise exception 'TODO CORRECTO (este error solo deshace la prueba)';
end $$;
