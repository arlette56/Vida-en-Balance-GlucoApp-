-- ════════════════════════════════════════════════════════════════════
--  Vida en Balance (GlucoApp) · Base de datos en Supabase
--  Cómo usarlo: Supabase → SQL Editor → New query → pega todo → Run.
--  Se puede correr varias veces (borra y vuelve a crear las tablas).
-- ════════════════════════════════════════════════════════════════════

drop table if exists alimentos_consumidos, recordatorios, tomas, medicamentos,
  glucosas, alimentos, recomendaciones, vinculos, perfiles cascade;

-- ───────── Usuarios (perfil de cada cuenta) ─────────
create table perfiles (
  id               bigint generated always as identity primary key,
  auth_id          uuid not null unique references auth.users(id) on delete cascade,
  nombre           text not null,
  correo           text not null,
  rol              text not null check (rol in ('cliente','operador','administrador')),
  fecha_nacimiento date,
  sexo             text not null default '',
  objetivo         text not null default '',
  codigo           text unique,              -- solo clientes: código para compartir
  tamano_texto     text not null default 'grande',
  tema             text not null default 'claro',
  notificaciones   boolean not null default true,
  rango_min        int not null default 70,
  rango_max        int not null default 130
);

-- Operador / administrador ↔ cliente que acompaña (pueden ser varios).
create table vinculos (
  acompanante_id bigint not null references perfiles(id) on delete cascade,
  cliente_id     bigint not null references perfiles(id) on delete cascade,
  primary key (acompanante_id, cliente_id)
);

-- ───────── Datos de salud (todos pertenecen a un cliente) ─────────
create table glucosas (
  id          text primary key,
  paciente_id bigint not null references perfiles(id) on delete cascade,
  valor       int not null check (valor between 20 and 600),
  momento     text not null,
  fecha       timestamptz not null,
  unidad      text not null default 'mg/dL',
  rango_min   int not null,
  rango_max   int not null,
  notas       text not null default ''
);

create table medicamentos (
  id          text primary key,
  paciente_id bigint not null references perfiles(id) on delete cascade,
  nombre      text not null,
  dosis       text not null,
  cuando      text not null default '',
  hora        text not null,                -- 'HH:MM'
  dias        int[] not null default '{1,2,3,4,5,6,7}',
  activo      boolean not null default true
);

create table tomas (
  id                 text primary key,
  paciente_id        bigint not null references perfiles(id) on delete cascade,
  medicamento_id     text not null,
  medicamento_nombre text not null,
  fecha              timestamptz not null,
  tomado             boolean not null
);

create table recordatorios (
  id             text primary key,
  paciente_id    bigint not null references perfiles(id) on delete cascade,
  tipo           text not null,
  titulo         text not null,
  hora           text not null,             -- 'HH:MM'
  fecha          date not null,
  diario         boolean not null,
  activo         boolean not null default true,
  completado     boolean not null default false,
  medicamento_id text,
  dias           int[]                      -- null = todos los días
);

create table alimentos_consumidos (
  id          text primary key,
  paciente_id bigint not null references perfiles(id) on delete cascade,
  nombre      text not null,
  comida      text not null,
  fecha       timestamptz not null,
  restringido boolean not null default false
);

-- ───────── Catálogo de alimentación (común para todos) ─────────
create table recomendaciones (
  id          text primary key,
  categoria   text not null,
  descripcion text not null,
  restringida boolean not null
);

create table alimentos (
  id               text primary key,
  nombre           text not null,
  categoria        text not null default 'Otros',
  descripcion      text not null default '',
  recomendacion_id text not null references recomendaciones(id)
);

-- ════════════════════════════════════════════════════════════════════
--  Funciones de ayuda
-- ════════════════════════════════════════════════════════════════════

-- Id del perfil de quien inició sesión.
create or replace function mi_perfil() returns bigint
language sql stable security definer set search_path = public as $$
  select id from perfiles where auth_id = auth.uid()
$$;

-- ¿Puedo ver los datos de este cliente? (soy yo o lo acompaño)
create or replace function puede_ver(cliente bigint) returns boolean
language sql stable security definer set search_path = public as $$
  select cliente = mi_perfil()
      or exists (select 1 from vinculos
                 where acompanante_id = mi_perfil() and cliente_id = cliente)
$$;

-- ¿Soy administrador? (para editar el catálogo de alimentos)
create or replace function soy_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from perfiles
                 where auth_id = auth.uid() and rol = 'administrador')
$$;

-- Revisa un código de cliente ANTES de crear la cuenta (no revela datos).
create or replace function codigo_valido(p_codigo text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from perfiles
                 where rol = 'cliente' and codigo = upper(trim(p_codigo)))
$$;

-- Vincula al usuario actual con el cliente dueño del código.
-- Devuelve el id del cliente.
create or replace function vincular_cliente(p_codigo text) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_cliente bigint;
begin
  select id into v_cliente from perfiles
   where rol = 'cliente' and codigo = upper(trim(p_codigo));
  if v_cliente is null then
    raise exception 'CODIGO_INVALIDO';
  end if;
  if exists (select 1 from vinculos
             where acompanante_id = mi_perfil() and cliente_id = v_cliente) then
    raise exception 'YA_VINCULADO';
  end if;
  insert into vinculos (acompanante_id, cliente_id) values (mi_perfil(), v_cliente);
  return v_cliente;
end $$;

grant execute on function codigo_valido(text) to anon, authenticated;
grant execute on function vincular_cliente(text) to authenticated;

-- ════════════════════════════════════════════════════════════════════
--  Seguridad (RLS): cada quien solo ve lo suyo y lo de sus clientes
-- ════════════════════════════════════════════════════════════════════

alter table perfiles             enable row level security;
alter table vinculos             enable row level security;
alter table glucosas             enable row level security;
alter table medicamentos         enable row level security;
alter table tomas                enable row level security;
alter table recordatorios        enable row level security;
alter table alimentos_consumidos enable row level security;
alter table recomendaciones      enable row level security;
alter table alimentos            enable row level security;

-- Perfiles
create policy perfiles_ver on perfiles for select to authenticated
  using (puede_ver(id));
create policy perfiles_crear on perfiles for insert to authenticated
  with check (auth_id = auth.uid());
create policy perfiles_editar on perfiles for update to authenticated
  using (puede_ver(id)) with check (puede_ver(id));

-- Vínculos (se crean con la función vincular_cliente)
create policy vinculos_ver on vinculos for select to authenticated
  using (acompanante_id = mi_perfil() or cliente_id = mi_perfil());

-- Datos de salud: misma regla para todas las tablas
create policy glucosas_todo on glucosas for all to authenticated
  using (puede_ver(paciente_id)) with check (puede_ver(paciente_id));
create policy medicamentos_todo on medicamentos for all to authenticated
  using (puede_ver(paciente_id)) with check (puede_ver(paciente_id));
create policy tomas_todo on tomas for all to authenticated
  using (puede_ver(paciente_id)) with check (puede_ver(paciente_id));
create policy recordatorios_todo on recordatorios for all to authenticated
  using (puede_ver(paciente_id)) with check (puede_ver(paciente_id));
create policy consumidos_todo on alimentos_consumidos for all to authenticated
  using (puede_ver(paciente_id)) with check (puede_ver(paciente_id));

-- Catálogo: todos lo leen, solo el administrador lo cambia
create policy recomendaciones_ver on recomendaciones for select to authenticated using (true);
create policy recomendaciones_admin on recomendaciones for all to authenticated
  using (soy_admin()) with check (soy_admin());
create policy alimentos_ver on alimentos for select to authenticated using (true);
create policy alimentos_admin on alimentos for all to authenticated
  using (soy_admin()) with check (soy_admin());

-- ════════════════════════════════════════════════════════════════════
--  Catálogo inicial (el mismo que tenía la app)
-- ════════════════════════════════════════════════════════════════════

insert into recomendaciones (id, categoria, descripcion, restringida) values
  ('rc1', 'Bebidas',              'Evita las bebidas con azúcar añadida',            true),
  ('rc2', 'Panes y dulces',       'Evita el exceso de azúcar y harina refinada',     true),
  ('rc3', 'Frituras',             'Evita el exceso de grasa y sal',                  true),
  ('rc4', 'Verduras y proteínas', 'Prefiere platillos con poca grasa y buena fibra', false),
  ('rc5', 'Cereales y frutas',    'La fibra ayuda a controlar la glucosa',           false),
  ('rc6', 'Leguminosas',          'Aportan proteína y fibra',                        false),
  ('rc7', 'Bebidas',              'Hidrátate sin azúcar',                            false);

insert into alimentos (id, nombre, categoria, descripcion, recomendacion_id) values
  ('f1', 'Refrescos y jugos con azúcar',         'Bebidas',              'Suben la glucosa muy rápido',            'rc1'),
  ('f2', 'Pan dulce y galletas',                 'Panes y dulces',       'Mucha azúcar y harina refinada',         'rc2'),
  ('f3', 'Frituras y comida muy grasosa',        'Frituras',             'Exceso de grasa y sal',                  'rc3'),
  ('f4', 'Dulces, helados y postres',            'Panes y dulces',       'Azúcar añadida',                         'rc2'),
  ('f5', 'Verduras al vapor con pollo',          'Verduras y proteínas', 'Poca grasa y buena fibra',               'rc4'),
  ('f6', 'Avena sin azúcar con fruta',           'Cereales y frutas',    'Fibra que ayuda a controlar la glucosa', 'rc5'),
  ('f7', 'Frijoles con nopales',                 'Leguminosas',          'Proteína y fibra',                       'rc6'),
  ('f8', 'Agua natural o de jamaica sin azúcar', 'Bebidas',              'Hidratación sin azúcar',                 'rc7');
