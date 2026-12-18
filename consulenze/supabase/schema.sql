-- Consulenze Effestudio: schema "consulenze" (progetto Supabase spring-league)
-- Tabelle non esposte: accesso solo con le funzioni public.con_* e con la sessione PIN delle pulizie (pulizie.who)
create schema if not exists consulenze;
revoke all on schema consulenze from public, anon, authenticated;

create table if not exists consulenze.persona (person text primary key, email text, sedi text[] not null default '{Cecina}',
  jolly boolean not null default false, admin boolean not null default false, fa boolean not null default true, fino date, assente boolean not null default false);
create table if not exists consulenze.voce (id bigserial primary key, person text not null references consulenze.persona(person),
  kind text not null check (kind in ('fascia','imp','lm')), dow int check (dow between 0 and 6), giorno date, a numeric not null, b numeric not null,
  sede text check (sede in ('Cecina','Pisa')), durante text, nota text, dal date not null default current_date, created_at timestamptz default now(),
  check (a >= 6 and b <= 23 and b > a), check ((dow is null) <> (giorno is null)));
create table if not exists consulenze.cons (id bigserial primary key, person text not null references consulenze.persona(person), prima text references consulenze.persona(person),
  giorno date not null, a numeric not null, sede text not null check (sede in ('Cecina','Pisa')), cliente text not null, tel text not null, obiettivo text, da text not null,
  wa boolean not null default true, wa_inviato boolean not null default false, st text not null default 'wait' check (st in ('wait','ok','no','mv','x')),
  creato_da text not null, created_at timestamptz default now(), attesa_dal timestamptz default now(), sollecito boolean not null default false, rev int not null default 1, synced int not null default 0);
create index if not exists cons_giorno on consulenze.cons(giorno);
create table if not exists consulenze.avviso (id bigserial primary key, ts timestamptz default now(), testo text not null, inviato boolean not null default false);
create table if not exists consulenze.orari (id int primary key default 1 check (id = 1), data jsonb not null, at timestamptz default now());
create table if not exists consulenze.secret (k text primary key, v text not null);
create table if not exists consulenze.inviati (giorno date, person text, primary key (giorno, person));

do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname = 'consulenze' loop
    execute format('alter table consulenze.%I enable row level security', t);
    execute format('revoke all on consulenze.%I from public, anon, authenticated', t);
  end loop; end $$;

create or replace function consulenze.oggi() returns date language sql stable as $$ select (now() at time zone 'Europe/Rome')::date $$;
create or replace function consulenze.ora(x numeric) returns text language sql immutable as $$ select floor(x)::int || ':' || lpad(round((x - floor(x)) * 60)::text, 2, '0') $$;
create or replace function consulenze.io(p_token text) returns consulenze.persona language plpgsql stable security definer set search_path = consulenze as $$
declare r consulenze.persona; p text := pulizie.who(p_token);
begin
  select * into r from consulenze.persona where person = p;
  if r.person is null then raise exception 'Non sei abilitato alle consulenze: chiedi ad Andrea'; end if;
  return r;
end $$;

create or replace function public.con_load(p_token text) returns jsonb language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token);
begin
  return jsonb_build_object('me', me.person, 'admin', me.admin, 'oggi', consulenze.oggi(),
    'persone', (select jsonb_agg(jsonb_build_object('p',person,'sedi',sedi,'jolly',jolly,'fa',fa,'fino',fino,'assente',assente) order by jolly, person) from persona where not jolly or me.admin or person = me.person),
    'voci', coalesce((select jsonb_agg(jsonb_build_object('id',v.id,'p',v.person,'k',v.kind,'dow',v.dow,'g',v.giorno,'a',v.a,'b',v.b,'s',v.sede,'dur',v.durante,'dal',v.dal,
        'n',case when me.admin or v.person = me.person then v.nota end)) from voce v join persona q using(person)
        where (v.giorno is null or v.giorno >= consulenze.oggi()) and (not q.jolly or me.admin or v.person = me.person)), '[]'),
    'cons', coalesce((select jsonb_agg(jsonb_build_object('id',id,'p',person,'prima',prima,'g',giorno,'a',a,'s',sede,'n',cliente,'tel',tel,'o',obiettivo,'da',da,'wa',wa,'wai',wa_inviato,'st',st) order by giorno, a)
        from cons where st <> 'x' and giorno >= consulenze.oggi() - 1), '[]'),
    'avvisi', case when me.admin then coalesce((select jsonb_agg(jsonb_build_object('t',testo,'q',to_char(ts at time zone 'Europe/Rome','DD/MM HH24:MI'))) from (select * from avviso order by ts desc limit 15) z), '[]') else '[]' end,
    'orari', (select data from orari where id = 1));
end $$;

create or replace function public.con_orari(p_token text, p_data jsonb) returns void language plpgsql security definer set search_path = consulenze as $$
begin
  perform consulenze.io(p_token);
  if length(p_data::text) > 200000 or jsonb_typeof(p_data->'slots') <> 'array' then raise exception 'Dati non validi'; end if;
  insert into orari(id, data) values (1, p_data) on conflict (id) do update set data = excluded.data, at = now();
end $$;

-- consulenza attiva che cade dentro una voce
create or replace function consulenze.dentro(p_person text, p_dow int, p_giorno date, p_a numeric, p_b numeric) returns consulenze.cons language sql stable security definer set search_path = consulenze as $$
  select * from cons where person = p_person and st in ('wait','ok') and giorno >= consulenze.oggi() and a < p_b and a + 1 > p_a
    and (giorno = p_giorno or extract(isodow from giorno)::int - 1 = p_dow) order by giorno limit 1
$$;

create or replace function public.con_voce(p_token text, v jsonb) returns bigint language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token); c consulenze.cons; g date := nullif(v->>'g','')::date; d int := nullif(v->>'dow','')::int;
  k text := v->>'k'; va numeric := (v->>'a')::numeric; vb numeric := (v->>'b')::numeric; o date := consulenze.oggi(); nid bigint;
begin
  if k <> 'imp' and vb - va < 1 then raise exception 'Una consulenza dura 1 ora: allunga la fascia'; end if;
  if k <> 'imp' and not (coalesce(v->>'s','') = any(me.sedi)) then raise exception 'Sede non valida'; end if;
  if g < o or g > o + 120 then raise exception 'Data non valida'; end if;
  if k = 'lm' and (g is null or not (g <= o + 1 or extract(isodow from g) = 6)) then raise exception 'Apertura straordinaria: solo oggi, domani o un sabato'; end if;
  if k = 'fascia' and coalesce(d, extract(isodow from g)::int - 1) > 4 then raise exception 'Il sabato si apre solo come apertura straordinaria'; end if;
  if (select count(*) from voce where person = me.person) > 200 then raise exception 'Troppe voci'; end if;
  if k = 'imp' then
    c := consulenze.dentro(me.person, d, g, va, vb);
    if c.id is not null then raise exception 'Hai la consulenza di % il % alle %. Un impegno non basta per toglierla: solo emergenza o malattia', c.cliente, to_char(c.giorno,'DD/MM'), consulenze.ora(c.a); end if;
  end if;
  insert into voce(person, kind, dow, giorno, a, b, sede, durante, nota) values (me.person, k, d, g, va, vb, case when k <> 'imp' then v->>'s' end, nullif(v->>'dur',''), left(nullif(trim(v->>'n'),''), 80)) returning id into nid;
  if k = 'imp' and not me.admin and (g < o + 7 or d is not null) and me.fino is not null then
    insert into avviso(testo) values (me.person || ': nuovo impegno ' || coalesce('il ' || to_char(g,'DD/MM'), 'ogni ' || (array['lunedì','martedì','mercoledì','giovedì','venerdì','sabato','domenica'])[d+1]) || ', ' || consulenze.ora(va) || '-' || consulenze.ora(vb));
  end if;
  return nid;
end $$;

create or replace function public.con_voce_del(p_token text, p_id bigint) returns void language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token); v consulenze.voce; c consulenze.cons;
begin
  select * into v from voce where id = p_id and person = me.person;
  if v.id is null then raise exception 'Voce non trovata'; end if;
  if v.kind <> 'imp' then
    c := consulenze.dentro(me.person, v.dow, v.giorno, v.a, v.b);
    if c.id is not null then raise exception 'Non puoi toglierla: hai la consulenza di % il % alle %', c.cliente, to_char(c.giorno,'DD/MM'), consulenze.ora(c.a); end if;
  end if;
  delete from voce where id = p_id;
  if v.kind = 'fascia' and not me.admin and me.fino is not null then
    insert into avviso(testo) values (me.person || ': tolta la fascia ' || coalesce('del ' || to_char(v.giorno,'DD/MM'), 'di ogni ' || (array['lunedì','martedì','mercoledì','giovedì','venerdì','sabato','domenica'])[v.dow+1]) || ', ' || consulenze.ora(v.a) || '-' || consulenze.ora(v.b));
  end if;
end $$;

-- ok = valide per 4 settimane (o altre 4), no = per ora non posso, apri = da riconfermare
create or replace function public.con_conferma(p_token text, p_cosa text) returns void language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token); o date := consulenze.oggi();
begin
  if p_cosa = 'ok' then
    if not exists (select 1 from voce where person = me.person and kind = 'fascia') then raise exception 'Metti almeno una fascia, oppure premi "Per ora non posso"'; end if;
    update persona set fino = least(greatest(coalesce(fino, o), o) + 28, o + 56), assente = false where person = me.person;
  elsif p_cosa = 'no' then update persona set assente = true, fino = null where person = me.person;
  elsif p_cosa = 'apri' then update persona set assente = false, fino = null where person = me.person;
  else raise exception 'Operazione sconosciuta'; end if;
end $$;

create or replace function public.con_prenota(p_token text, c jsonb) returns bigint language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token); t consulenze.persona; g date := (c->>'g')::date; ca numeric := (c->>'a')::numeric; o date := consulenze.oggi();
  dw int; vecchia consulenze.cons; nid bigint := nullif(c->>'id','')::bigint; aperto boolean; diretta text;
begin
  perform pg_advisory_xact_lock(hashtext('consulenze'));
  select * into t from persona where person = c->>'p';
  if t.person is null or not t.fa or t.assente then raise exception 'Trainer non disponibile'; end if;
  if t.jolly and me.person <> t.person then raise exception 'Trainer non disponibile'; end if;
  if length(trim(coalesce(c->>'n',''))) < 2 or length(trim(coalesce(c->>'tel',''))) < 5 then raise exception 'Servono nome e telefono'; end if;
  if c->>'da' not in ('Chiamata','Di persona','WhatsApp','Modulo sito') then raise exception 'Provenienza non valida'; end if;
  dw := extract(isodow from g)::int - 1;
  if g < o or g > o + 56 then raise exception 'Data non valida'; end if;
  if g = o and ca <= extract(hour from now() at time zone 'Europe/Rome') + extract(minute from now() at time zone 'Europe/Rome') / 60 then raise exception 'Orario già passato'; end if;
  aperto := exists (select 1 from voce where person = t.person and kind = 'lm' and giorno = g and a <= ca and b >= ca + 1 and sede = c->>'s');
  if not aperto then
    if g < o + 2 then raise exception 'Servono almeno 2 giorni: lo può aprire solo il trainer'; end if;
    if dw > 4 then raise exception 'Il sabato si prenota solo se il trainer lo apre'; end if;
    if not exists (select 1 from voce where person = t.person and kind = 'fascia' and (giorno = g or dow = dw) and a <= ca and b >= ca + 1 and sede = c->>'s') then raise exception 'Orario non più disponibile'; end if;
  end if;
  if exists (select 1 from voce where person = t.person and kind = 'imp' and (giorno = g or dow = dw) and a < ca + 1 and b > ca) then raise exception 'Orario non più disponibile'; end if;
  if exists (select 1 from cons where person = t.person and giorno = g and st in ('wait','ok') and a < ca + 1 and a + 1 > ca and id is distinct from nid) then raise exception 'Orario appena preso: scegline un altro'; end if;
  diretta := case when t.person = me.person then 'ok' else 'wait' end;
  if nid is not null then
    select * into vecchia from cons where id = nid;
    if vecchia.id is null or vecchia.st not in ('no','mv') then raise exception 'Consulenza non da spostare'; end if;
    if not me.admin and vecchia.person <> me.person then raise exception 'Può farlo solo Andrea o il trainer'; end if;
    update cons set person = t.person, prima = null, giorno = g, a = ca, sede = c->>'s', cliente = left(trim(c->>'n'),80), tel = left(trim(c->>'tel'),30), obiettivo = left(nullif(trim(c->>'o'),''),200), da = c->>'da',
      wa = coalesce((c->>'wa')::boolean,true), wa_inviato = false, st = diretta, attesa_dal = now(), sollecito = false, rev = rev + 1 where id = nid;
    return nid;
  end if;
  insert into cons(person, giorno, a, sede, cliente, tel, obiettivo, da, wa, st, creato_da) values (t.person, g, ca, c->>'s', left(trim(c->>'n'),80), left(trim(c->>'tel'),30), left(nullif(trim(c->>'o'),''),200), c->>'da',
    coalesce((c->>'wa')::boolean,true), diretta, me.person) returning id into nid;
  return nid;
end $$;

create or replace function consulenze.risposta(p_id bigint, p_ok boolean) returns void language plpgsql security definer set search_path = consulenze as $$
declare c consulenze.cons;
begin
  select * into c from cons where id = p_id for update;
  if c.st <> 'wait' then return; end if;
  if p_ok then update cons set st = 'ok', prima = null, rev = rev + 1 where id = p_id;
  elsif c.prima is not null then
    update cons set person = c.prima, prima = null, st = 'ok', rev = rev + 1 where id = p_id;
    insert into avviso(testo) values (c.person || ' non può sostituire: la consulenza di ' || c.cliente || ' resta di ' || c.prima);
  else
    update cons set st = 'no', rev = rev + 1 where id = p_id;
    insert into avviso(testo) values (c.person || ' ha rifiutato la consulenza di ' || c.cliente || ' del ' || to_char(c.giorno,'DD/MM') || ' alle ' || consulenze.ora(c.a) || ': da riassegnare');
  end if;
end $$;

create or replace function public.con_azione(p_token text, p_id bigint, p_cosa text, p_x jsonb default '{}') returns void language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token); c consulenze.cons; s consulenze.persona; mo text := p_x->>'motivo';
begin
  perform pg_advisory_xact_lock(hashtext('consulenze'));
  select * into c from cons where id = p_id and st <> 'x';
  if c.id is null then raise exception 'Consulenza non trovata'; end if;
  if p_cosa = 'wa' then update cons set wa_inviato = true where id = p_id; return; end if;
  if p_cosa = 'annulla' then
    if not me.admin and c.creato_da <> me.person then raise exception 'Può annullare solo Andrea o chi l''ha presa'; end if;
    update cons set st = 'x', rev = rev + 1 where id = p_id;
    if not me.admin then insert into avviso(testo) values (me.person || ' ha annullato la consulenza di ' || c.cliente || ' del ' || to_char(c.giorno,'DD/MM')); end if;
    return;
  end if;
  if c.person <> me.person then raise exception 'Non è una tua consulenza'; end if;
  if p_cosa = 'accetta' then perform consulenze.risposta(p_id, true);
  elsif p_cosa = 'rifiuta' then perform consulenze.risposta(p_id, false);
  elsif p_cosa in ('sostituto','sposta') then
    if c.st <> 'ok' then raise exception 'Prima rispondi alla consulenza'; end if;
    if mo not in ('Emergenza','Malattia') then raise exception 'Indica il motivo'; end if;
    if p_cosa = 'sposta' then
      update cons set st = 'mv', rev = rev + 1 where id = p_id;
      insert into avviso(testo) values (me.person || ' (' || lower(mo) || '): nessun sostituto, ' || c.cliente || ' del ' || to_char(c.giorno,'DD/MM') || ' da spostare');
    else
      select * into s from persona where person = p_x->>'p' and fa and not jolly and not assente and c.sede = any(sedi) and person <> me.person;
      if s.person is null then raise exception 'Sostituto non valido'; end if;
      if exists (select 1 from cons where person = s.person and giorno = c.giorno and st in ('wait','ok') and a < c.a + 1 and a + 1 > c.a) then raise exception 'Nel frattempo si è occupato'; end if;
      update cons set prima = me.person, person = s.person, st = 'wait', attesa_dal = now(), sollecito = false, rev = rev + 1 where id = p_id;
      insert into avviso(testo) values (me.person || ' (' || lower(mo) || '): chiesta la sostituzione a ' || s.person || ' per ' || c.cliente);
    end if;
  else raise exception 'Operazione sconosciuta'; end if;
end $$;

create or replace function public.con_fa(p_token text, p_person text, p_fa boolean) returns void language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token);
begin if not me.admin then raise exception 'Solo amministrazione'; end if; update persona set fa = p_fa where person = p_person; end $$;

-- ---------- script Google Calendar (account Effestudio), con segreto ----------
create or replace function consulenze.chk(p_secret text) returns void language plpgsql stable security definer set search_path = consulenze, extensions as $$
begin if p_secret is null or not exists (select 1 from secret where k = 'cal' and v = encode(digest(p_secret,'sha256'),'hex')) then raise exception 'no'; end if; end $$;

create or replace function public.con_job(p_secret text) returns jsonb language plpgsql security definer set search_path = consulenze as $$
declare o date; h int; r jsonb;
begin
  perform consulenze.chk(p_secret); o := consulenze.oggi(); h := extract(hour from now() at time zone 'Europe/Rome');
  insert into avviso(testo) select person || ' non risponde da 24 ore: consulenza di ' || cliente || ' del ' || to_char(giorno,'DD/MM') from cons where st = 'wait' and not sollecito and attesa_dal < now() - interval '24 hours' and giorno >= o;
  update cons set sollecito = true where st = 'wait' and not sollecito and attesa_dal < now() - interval '24 hours';
  select jsonb_build_object(
    'cons', coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'rev',c.rev,'attiva',c.st in ('wait','ok'),'st',c.st,'person',c.person,'email',p.email,'giorno',c.giorno,'a',c.a,'sede',c.sede,'cliente',c.cliente,'tel',c.tel,'obiettivo',c.obiettivo,'da',c.da,'presa_da',c.creato_da))
      from (select * from cons where rev > synced order by id limit 20) c join persona p using(person)), '[]'),
    'avvisi', coalesce((select jsonb_agg(jsonb_build_object('id',id,'testo',testo)) from avviso where not inviato), '[]'),
    'admin', (select email from persona where admin limit 1),
    'domani', case when h >= 19 then coalesce((select jsonb_agg(x) from (select c.person, p.email, o + 1 as giorno, jsonb_agg(consulenze.ora(c.a) || ' · ' || c.cliente || ' · ' || c.sede || ' · ' || c.tel order by c.a) righe
      from cons c join persona p using(person) where c.giorno = o + 1 and c.st in ('wait','ok') and not exists (select 1 from inviati i where i.giorno = o + 1 and i.person = c.person) group by 1,2) x), '[]') else '[]' end) into r;
  return r;
end $$;

create or replace function public.con_job_fatto(p_secret text, p_cons jsonb, p_avvisi jsonb, p_domani jsonb, p_risposte jsonb) returns void language plpgsql security definer set search_path = consulenze as $$
declare x jsonb;
begin
  perform consulenze.chk(p_secret);
  for x in select * from jsonb_array_elements(coalesce(p_cons,'[]')) loop update cons set synced = greatest(synced, (x->>'rev')::int) where id = (x->>'id')::bigint; end loop;
  update avviso set inviato = true where id in (select value::bigint from jsonb_array_elements_text(coalesce(p_avvisi,'[]')));
  for x in select * from jsonb_array_elements(coalesce(p_domani,'[]')) loop insert into inviati values ((x->>'giorno')::date, x->>'person') on conflict do nothing; end loop;
  for x in select * from jsonb_array_elements(coalesce(p_risposte,'[]')) loop
    if exists (select 1 from cons c join persona p using(person) where c.id = (x->>'id')::bigint and c.st = 'wait' and c.rev <= c.synced and lower(p.email) = lower(x->>'email')) then perform consulenze.risposta((x->>'id')::bigint, (x->>'ok')::boolean); end if;
  end loop;
end $$;

revoke all on all functions in schema consulenze from public, anon, authenticated;
do $$ declare f text; begin for f in select oid::regprocedure::text from pg_proc where pronamespace = 'public'::regnamespace and proname like 'con\_%' loop
  execute 'revoke all on function ' || f || ' from public'; execute 'grant execute on function ' || f || ' to anon, authenticated'; end loop; end $$;

-- v2: nuovo PIN personale da Controllo (sessione di Andrea + PIN amministrazione pulizie; i telefoni già collegati restano collegati)
create or replace function public.con_pin(p_token text, p_admin_pin text, p_person text) returns text language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token);
begin
  if not me.admin then raise exception 'Solo amministrazione'; end if;
  if not pulizie.is_admin(p_admin_pin) then return null; end if;
  if not exists (select 1 from persona where person = p_person) then raise exception 'Persona non trovata'; end if;
  return pulizie.set_pin(p_person, null);
end $$;
revoke all on function public.con_pin(text,text,text) from public;
grant execute on function public.con_pin(text,text,text) to anon, authenticated;

-- v3: "Solo su richiesta" per chi viene solo per classi e PT (niente fasce fisse né conferma ogni 4 settimane)
alter table consulenze.persona add column if not exists rich boolean not null default false;
create or replace function public.con_load(p_token text) returns jsonb language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token);
begin
  return jsonb_build_object('me', me.person, 'admin', me.admin, 'oggi', consulenze.oggi(),
    'persone', (select jsonb_agg(jsonb_build_object('p',person,'sedi',sedi,'jolly',jolly,'fa',fa,'rich',rich,'fino',fino,'assente',assente) order by jolly, person) from persona where not jolly or me.admin or person = me.person),
    'voci', coalesce((select jsonb_agg(jsonb_build_object('id',v.id,'p',v.person,'k',v.kind,'dow',v.dow,'g',v.giorno,'a',v.a,'b',v.b,'s',v.sede,'dur',v.durante,'dal',v.dal,
        'n',case when me.admin or v.person = me.person then v.nota end)) from voce v join persona q using(person)
        where (v.giorno is null or v.giorno >= consulenze.oggi()) and (not q.jolly or me.admin or v.person = me.person)), '[]'),
    'cons', coalesce((select jsonb_agg(jsonb_build_object('id',id,'p',person,'prima',prima,'g',giorno,'a',a,'s',sede,'n',cliente,'tel',tel,'o',obiettivo,'da',da,'wa',wa,'wai',wa_inviato,'st',st) order by giorno, a)
        from cons where st <> 'x' and giorno >= consulenze.oggi() - 1), '[]'),
    'avvisi', case when me.admin then coalesce((select jsonb_agg(jsonb_build_object('t',testo,'q',to_char(ts at time zone 'Europe/Rome','DD/MM HH24:MI'))) from (select * from avviso order by ts desc limit 15) z), '[]') else '[]' end,
    'orari', (select data from orari where id = 1));
end $$;
create or replace function public.con_rich(p_token text, p_person text, p_rich boolean) returns void language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token);
begin
  if not me.admin then raise exception 'Solo amministrazione'; end if;
  update persona set rich = p_rich, assente = false, fino = null where person = p_person and not jolly;
end $$;
revoke all on function public.con_rich(text,text,boolean) from public;
grant execute on function public.con_rich(text,text,boolean) to anon, authenticated;

-- v4: da sistemare, promemoria al trainer, controllo Calendar, storico
alter table consulenze.cons add column if not exists ricordato timestamptz;
alter table consulenze.avviso add column if not exists per text; -- null = Andrea, altrimenti il trainer
create table if not exists consulenze.battito (id int primary key default 1 check (id = 1), at timestamptz not null);
create table if not exists consulenze.storico (id bigserial primary key, ts timestamptz not null default now(), cons bigint not null, chi text not null, testo text not null);
create index if not exists storico_cons on consulenze.storico(cons);
alter table consulenze.battito enable row level security;
alter table consulenze.storico enable row level security;
revoke all on consulenze.battito, consulenze.storico from public, anon, authenticated;

create or replace function consulenze.segna() returns trigger language plpgsql security definer set search_path = consulenze as $$
declare t text; q text := to_char(new.giorno,'DD/MM') || ' alle ' || consulenze.ora(new.a) || ' con ' || new.person || ', ' || new.sede; chi text := coalesce(nullif(current_setting('con.chi', true),''), 'Automatico');
begin
  if tg_op = 'INSERT' then t := 'Presa: ' || q || ' (' || new.da || ')';
  elsif new.st = 'x' and old.st <> 'x' then t := 'Annullata';
  elsif old.st in ('no','mv') and new.st in ('wait','ok') then t := 'Riprenotata: ' || q;
  elsif new.prima is not null and old.prima is null then t := 'Chiesta la sostituzione a ' || new.person;
  elsif old.prima is not null and new.st = 'ok' then t := case when new.person = old.person then 'Sostituzione accettata: passa a ' || new.person else 'Sostituzione rifiutata: resta a ' || new.person end;
  elsif new.st = 'ok' and old.st = 'wait' then t := 'Accettata';
  elsif new.st = 'no' and old.st <> 'no' then t := 'Rifiutata';
  elsif new.st = 'mv' and old.st <> 'mv' then t := 'Da spostare, cliente avvisato';
  elsif new.wa_inviato and not old.wa_inviato then t := 'Promemoria WhatsApp al cliente';
  elsif new.ricordato is distinct from old.ricordato then t := 'Promemoria mandato a ' || new.person;
  elsif new.sollecito and not old.sollecito then t := 'Nessuna risposta: avvisato Andrea';
  end if;
  if t is not null then insert into storico(cons, chi, testo) values (new.id, chi, t); end if;
  return null;
end $$;
drop trigger if exists segna on consulenze.cons;
create trigger segna after insert or update on consulenze.cons for each row execute function consulenze.segna();

create or replace function consulenze.io(p_token text) returns consulenze.persona language plpgsql stable security definer set search_path = consulenze as $$
declare r consulenze.persona; p text := pulizie.who(p_token);
begin
  select * into r from consulenze.persona where person = p;
  if r.person is null then raise exception 'Non sei abilitato alle consulenze: chiedi ad Andrea'; end if;
  perform set_config('con.chi', r.person, true); -- chi sta agendo, per lo storico
  return r;
end $$;
create or replace function public.con_load(p_token text) returns jsonb language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token);
begin
  return jsonb_build_object('me', me.person, 'admin', me.admin, 'oggi', consulenze.oggi(),
    'persone', (select jsonb_agg(jsonb_build_object('p',person,'sedi',sedi,'jolly',jolly,'fa',fa,'rich',rich,'fino',fino,'assente',assente) order by jolly, person) from persona where not jolly or me.admin or person = me.person),
    'voci', coalesce((select jsonb_agg(jsonb_build_object('id',v.id,'p',v.person,'k',v.kind,'dow',v.dow,'g',v.giorno,'a',v.a,'b',v.b,'s',v.sede,'dur',v.durante,'dal',v.dal,
        'n',case when me.admin or v.person = me.person then v.nota end)) from voce v join persona q using(person)
        where (v.giorno is null or v.giorno >= consulenze.oggi()) and (not q.jolly or me.admin or v.person = me.person)), '[]'),
    'cons', coalesce((select jsonb_agg(jsonb_build_object('id',id,'p',person,'prima',prima,'g',giorno,'a',a,'s',sede,'n',cliente,'tel',tel,'o',obiettivo,'da',da,'wa',wa,'wai',wa_inviato,'st',st,'sol',sollecito) order by giorno, a)
        from cons where st <> 'x' and giorno >= consulenze.oggi() - 1), '[]'),
    'avvisi', case when me.admin then coalesce((select jsonb_agg(jsonb_build_object('t',testo,'q',to_char(ts at time zone 'Europe/Rome','DD/MM HH24:MI'))) from (select * from avviso where per is null order by ts desc limit 15) z), '[]') else '[]' end,
    'storico', case when me.admin then coalesce((select jsonb_agg(jsonb_build_object('q',to_char(z.ts at time zone 'Europe/Rome','DD/MM HH24:MI'),'n',z.cliente,'t',z.testo,'chi',z.chi)) from (select s.ts, s.testo, s.chi, c.cliente from storico s join cons c on c.id = s.cons order by s.id desc limit 100) z), '[]') else '[]' end,
    'cal', case when me.admin then (select jsonb_build_object('at', to_char(b.at at time zone 'Europe/Rome', case when (b.at at time zone 'Europe/Rome')::date = consulenze.oggi() then 'HH24:MI' else 'DD/MM HH24:MI' end),
        'fermo', (now() at time zone 'Europe/Rome')::time between '07:15' and '22:00' and b.at < now() - interval '15 minutes',
        'coda', (select count(*) from cons c where c.rev > c.synced and (now() at time zone 'Europe/Rome')::time between '07:15' and '22:00' and (select max(s.ts) from storico s where s.cons = c.id) < now() - interval '10 minutes')) from battito b) end,
    'orari', (select data from orari where id = 1));
end $$;
create or replace function public.con_job(p_secret text) returns jsonb language plpgsql security definer set search_path = consulenze as $$
declare o date; h int; r jsonb; dest text;
begin
  perform consulenze.chk(p_secret); o := consulenze.oggi(); h := extract(hour from now() at time zone 'Europe/Rome');
  perform set_config('con.chi', 'Automatico', true);
  insert into battito values (1, now()) on conflict (id) do update set at = now();
  -- al trainer dopo 3 ore, ad Andrea dopo 8 (per oggi e domani: 1 e 2 ore)
  insert into avviso(testo, per) select 'Rispondi alla consulenza di ' || cliente || ' del ' || to_char(giorno,'DD/MM') || ' alle ' || consulenze.ora(a) || ': accetta o rifiuta', person from cons
    where st = 'wait' and (ricordato is null or ricordato < attesa_dal) and giorno >= o and attesa_dal < now() - case when giorno <= o + 1 then interval '1 hour' else interval '3 hours' end;
  update cons set ricordato = now() where st = 'wait' and (ricordato is null or ricordato < attesa_dal) and giorno >= o and attesa_dal < now() - case when giorno <= o + 1 then interval '1 hour' else interval '3 hours' end;
  with z as (update cons set sollecito = true where st = 'wait' and not sollecito and giorno >= o and ricordato >= attesa_dal
      and attesa_dal < now() - case when giorno <= o + 1 then interval '2 hours' else interval '8 hours' end
      and ricordato < now() - case when giorno <= o + 1 then interval '1 hour' else interval '3 hours' end returning *)
    insert into avviso(testo) select person || ' non risponde da ' || floor(extract(epoch from now() - attesa_dal) / 3600)::int || ' ore: consulenza di ' || cliente || ' del ' || to_char(giorno,'DD/MM') || ' alle ' || consulenze.ora(a) from z;
  -- un destinatario per giro: lo script manda tutti gli avvisi all'indirizzo in "admin"
  select avviso.per into dest from avviso where not inviato order by ts < now() - interval '30 minutes', id limit 1; -- se un indirizzo non va, non blocca gli altri
  select jsonb_build_object(
    'cons', coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'rev',c.rev,'attiva',c.st in ('wait','ok'),'st',c.st,'person',c.person,'email',p.email,'giorno',c.giorno,'a',c.a,'sede',c.sede,'cliente',c.cliente,'tel',c.tel,'obiettivo',c.obiettivo,'da',c.da,'presa_da',c.creato_da))
      from (select * from cons where rev > synced order by id limit 20) c join persona p using(person)), '[]'),
    'avvisi', coalesce((select jsonb_agg(jsonb_build_object('id',id,'testo',testo)) from avviso where not inviato and per is not distinct from dest), '[]'),
    'admin', (select email from persona where case when dest is null then admin else person = dest end limit 1),
    'domani', case when h >= 19 then coalesce((select jsonb_agg(x) from (select c.person, p.email, o + 1 as giorno, jsonb_agg(consulenze.ora(c.a) || ' · ' || c.cliente || ' · ' || c.sede || ' · ' || c.tel order by c.a) righe
      from cons c join persona p using(person) where c.giorno = o + 1 and c.st in ('wait','ok') and not exists (select 1 from inviati i where i.giorno = o + 1 and i.person = c.person) group by 1,2) x), '[]') else '[]' end) into r;
  return r;
end $$;
create or replace function public.con_job_fatto(p_secret text, p_cons jsonb, p_avvisi jsonb, p_domani jsonb, p_risposte jsonb) returns void language plpgsql security definer set search_path = consulenze as $$
declare x jsonb;
begin
  perform consulenze.chk(p_secret);
  for x in select * from jsonb_array_elements(coalesce(p_cons,'[]')) loop update cons set synced = greatest(synced, (x->>'rev')::int) where id = (x->>'id')::bigint; end loop;
  update avviso set inviato = true where id in (select value::bigint from jsonb_array_elements_text(coalesce(p_avvisi,'[]')));
  for x in select * from jsonb_array_elements(coalesce(p_domani,'[]')) loop insert into inviati values ((x->>'giorno')::date, x->>'person') on conflict do nothing; end loop;
  for x in select * from jsonb_array_elements(coalesce(p_risposte,'[]')) loop
    if exists (select 1 from cons c join persona p using(person) where c.id = (x->>'id')::bigint and c.st = 'wait' and c.rev <= c.synced and lower(p.email) = lower(x->>'email')) then perform set_config('con.chi', (select person from cons where id = (x->>'id')::bigint) || ' (dalla mail)', true); perform consulenze.risposta((x->>'id')::bigint, (x->>'ok')::boolean); end if;
  end loop;
end $$;
insert into consulenze.battito values (1, now()) on conflict do nothing;
insert into consulenze.storico(ts, cons, chi, testo) select c.created_at, c.id, c.creato_da, 'Presa: ' || to_char(c.giorno,'DD/MM') || ' alle ' || consulenze.ora(c.a) || ' con ' || c.person || ', ' || c.sede || ' (' || c.da || ')' from consulenze.cons c where not exists (select 1 from consulenze.storico s where s.cons = c.id);
revoke all on all functions in schema consulenze from public, anon, authenticated;

-- v5: disponibilità e impegni su Google Calendar (niente note personali, niente jolly, niente nomi dei clienti)
alter table consulenze.battito add column if not exists disp timestamptz, add column if not exists esito text; -- ultimo aggiornamento delle disponibilità su Calendar
create or replace function public.con_cal(p_secret text, p_esito text default null) returns jsonb language plpgsql security definer set search_path = consulenze as $$
begin
  perform consulenze.chk(p_secret);
  insert into battito(id, at, disp, esito) values (1, now(), now(), left(p_esito,300)) on conflict (id) do update set disp = now(), esito = left(p_esito,300);
  return jsonb_build_object('oggi', consulenze.oggi(),
    'persone', coalesce((select jsonb_agg(jsonb_build_object('p',person,'fa',fa,'rich',rich,'fino',fino,'assente',assente) order by person) from persona where not jolly), '[]'),
    'voci', coalesce((select jsonb_agg(jsonb_build_object('p',v.person,'k',v.kind,'dow',v.dow,'g',v.giorno,'a',v.a,'b',v.b,'s',v.sede,'dur',v.durante) order by v.id) from voce v join persona q using(person) where not q.jolly and (v.giorno is null or v.giorno >= consulenze.oggi())), '[]'),
    'cons', coalesce((select jsonb_agg(jsonb_build_object('p',c.person,'g',c.giorno,'a',c.a,'s',c.sede) order by c.id) from cons c join persona q using(person) where not q.jolly and c.st in ('wait','ok') and c.giorno >= consulenze.oggi()), '[]'),
    'orari', (select data from orari where id = 1));
end $$;
create or replace function public.con_cal_orari(p_secret text, p_data jsonb) returns void language plpgsql security definer set search_path = consulenze as $$
begin
  perform consulenze.chk(p_secret);
  if length(p_data::text) > 200000 or jsonb_typeof(p_data->'slots') is distinct from 'array' or jsonb_array_length(p_data->'slots') = 0 or jsonb_typeof(p_data->'trainers') is distinct from 'array' or jsonb_typeof(p_data->'absences') is distinct from 'array' then raise exception 'Dati non validi'; end if;
  insert into orari(id, data) values (1, p_data) on conflict (id) do update set data = excluded.data, at = now() where orari.data is distinct from excluded.data;
end $$;
revoke all on function public.con_cal(text,text), public.con_cal_orari(text,jsonb) from public;
grant execute on function public.con_cal(text,text), public.con_cal_orari(text,jsonb) to anon, authenticated;
create or replace function public.con_load(p_token text) returns jsonb language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token);
begin
  return jsonb_build_object('me', me.person, 'admin', me.admin, 'oggi', consulenze.oggi(),
    'persone', (select jsonb_agg(jsonb_build_object('p',person,'sedi',sedi,'jolly',jolly,'fa',fa,'rich',rich,'fino',fino,'assente',assente) order by jolly, person) from persona where not jolly or me.admin or person = me.person),
    'voci', coalesce((select jsonb_agg(jsonb_build_object('id',v.id,'p',v.person,'k',v.kind,'dow',v.dow,'g',v.giorno,'a',v.a,'b',v.b,'s',v.sede,'dur',v.durante,'dal',v.dal,
        'n',case when me.admin or v.person = me.person then v.nota end)) from voce v join persona q using(person)
        where (v.giorno is null or v.giorno >= consulenze.oggi()) and (not q.jolly or me.admin or v.person = me.person)), '[]'),
    'cons', coalesce((select jsonb_agg(jsonb_build_object('id',id,'p',person,'prima',prima,'g',giorno,'a',a,'s',sede,'n',cliente,'tel',tel,'o',obiettivo,'da',da,'wa',wa,'wai',wa_inviato,'st',st,'sol',sollecito) order by giorno, a)
        from cons where st <> 'x' and giorno >= consulenze.oggi() - 1), '[]'),
    'avvisi', case when me.admin then coalesce((select jsonb_agg(jsonb_build_object('t',testo,'q',to_char(ts at time zone 'Europe/Rome','DD/MM HH24:MI'))) from (select * from avviso where per is null order by ts desc limit 15) z), '[]') else '[]' end,
    'storico', case when me.admin then coalesce((select jsonb_agg(jsonb_build_object('q',to_char(z.ts at time zone 'Europe/Rome','DD/MM HH24:MI'),'n',z.cliente,'t',z.testo,'chi',z.chi)) from (select s.ts, s.testo, s.chi, c.cliente from storico s join cons c on c.id = s.cons order by s.id desc limit 100) z), '[]') else '[]' end,
    'cal', case when me.admin then (select jsonb_build_object('at', to_char(b.at at time zone 'Europe/Rome', case when (b.at at time zone 'Europe/Rome')::date = consulenze.oggi() then 'HH24:MI' else 'DD/MM HH24:MI' end),
        'fermo', (now() at time zone 'Europe/Rome')::time between '07:15' and '22:00' and b.at < now() - interval '15 minutes',
        'coda', (select count(*) from cons c where c.rev > c.synced and (now() at time zone 'Europe/Rome')::time between '07:15' and '22:00' and (select max(s.ts) from storico s where s.cons = c.id) < now() - interval '10 minutes'),
        'disp', b.disp is not null and (now() at time zone 'Europe/Rome')::time between '07:45' and '22:00' and (b.disp < now() - interval '30 minutes' or coalesce(b.esito,'ok') <> 'ok')) from battito b) end,
    'orari', (select data from orari where id = 1));
end $$;

-- v6: chi rifiuta non è più prenotabile in quell'ora (gli altri sì)
create or replace function consulenze.blocca() returns trigger language plpgsql security definer set search_path = consulenze as $$
declare p text;
begin
  if old.st in ('wait','ok') and new.st in ('no','mv') then p := coalesce(old.prima, old.person);
  elsif old.prima is not null and new.prima is null and new.st = 'ok' then p := case when new.person = old.person then old.prima else old.person end;
  end if;
  if p is not null and old.giorno >= consulenze.oggi() and not exists (select 1 from voce where person = p and kind = 'imp' and (giorno = old.giorno or dow = extract(isodow from old.giorno)::int - 1) and a <= old.a and b >= old.a + 1) then
    insert into voce(person, kind, giorno, a, b, nota) values (p, 'imp', old.giorno, old.a, least(old.a + 1, 23), 'Consulenza rifiutata');
  end if;
  return null;
end $$;
drop trigger if exists blocca on consulenze.cons;
create trigger blocca after update on consulenze.cons for each row execute function consulenze.blocca();
revoke all on function consulenze.blocca() from public, anon, authenticated;

create or replace function public.con_prenota(p_token text, c jsonb) returns bigint language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token); t consulenze.persona; g date := (c->>'g')::date; ca numeric := (c->>'a')::numeric; o date := consulenze.oggi();
  dw int; vecchia consulenze.cons; nid bigint := nullif(c->>'id','')::bigint; aperto boolean; diretta text;
begin
  perform pg_advisory_xact_lock(hashtext('consulenze'));
  select * into t from persona where person = c->>'p';
  if t.person is null or not t.fa or t.assente then raise exception 'Trainer non disponibile'; end if;
  if t.jolly and me.person <> t.person then raise exception 'Trainer non disponibile'; end if;
  if length(trim(coalesce(c->>'n',''))) < 2 or length(trim(coalesce(c->>'tel',''))) < 5 then raise exception 'Servono nome e telefono'; end if;
  if c->>'da' not in ('Chiamata','Di persona','WhatsApp','Modulo sito') then raise exception 'Provenienza non valida'; end if;
  dw := extract(isodow from g)::int - 1;
  if g < o or g > o + 56 then raise exception 'Data non valida'; end if;
  if g = o and ca <= extract(hour from now() at time zone 'Europe/Rome') + extract(minute from now() at time zone 'Europe/Rome') / 60 then raise exception 'Orario già passato'; end if;
  aperto := exists (select 1 from voce where person = t.person and kind = 'lm' and giorno = g and a <= ca and b >= ca + 1 and sede = c->>'s');
  if not aperto then
    -- stesso giorno e ora passati a un collega: il cliente è già d'accordo, i 2 giorni non servono
    if g < o + 2 and not exists (select 1 from cons where id = nid and st = 'no' and giorno = g and a = ca and sede = c->>'s') then raise exception 'Servono almeno 2 giorni: lo può aprire solo il trainer'; end if;
    if dw > 4 then raise exception 'Il sabato si prenota solo se il trainer lo apre'; end if;
    if not exists (select 1 from voce where person = t.person and kind = 'fascia' and (giorno = g or dow = dw) and a <= ca and b >= ca + 1 and sede = c->>'s') then raise exception 'Orario non più disponibile'; end if;
  end if;
  if exists (select 1 from voce where person = t.person and kind = 'imp' and (giorno = g or dow = dw) and a < ca + 1 and b > ca) then raise exception 'Orario non più disponibile'; end if;
  if exists (select 1 from cons where person = t.person and giorno = g and st in ('wait','ok') and a < ca + 1 and a + 1 > ca and id is distinct from nid) then raise exception 'Orario appena preso: scegline un altro'; end if;
  diretta := case when t.person = me.person then 'ok' else 'wait' end;
  if nid is not null then
    select * into vecchia from cons where id = nid;
    if vecchia.id is null or vecchia.st not in ('no','mv') then raise exception 'Consulenza non da spostare'; end if;
    if not me.admin and vecchia.person <> me.person then raise exception 'Può farlo solo Andrea o il trainer'; end if;
    update cons set person = t.person, prima = null, giorno = g, a = ca, sede = c->>'s', cliente = left(trim(c->>'n'),80), tel = left(trim(c->>'tel'),30), obiettivo = left(nullif(trim(c->>'o'),''),200), da = c->>'da',
      wa = coalesce((c->>'wa')::boolean,true), wa_inviato = false, st = diretta, attesa_dal = now(), sollecito = false, rev = rev + 1 where id = nid;
    return nid;
  end if;
  insert into cons(person, giorno, a, sede, cliente, tel, obiettivo, da, wa, st, creato_da) values (t.person, g, ca, c->>'s', left(trim(c->>'n'),80), left(trim(c->>'tel'),30), left(nullif(trim(c->>'o'),''),200), c->>'da',
    coalesce((c->>'wa')::boolean,true), diretta, me.person) returning id into nid;
  return nid;
end $$;

-- v7: nome, cognome e telefono obbligatori; titolo su Calendar: Consulenza NOME COGNOME NUMERO con TRAINER
create or replace function public.con_prenota(p_token text, c jsonb) returns bigint language plpgsql security definer set search_path = consulenze as $$
declare me consulenze.persona := consulenze.io(p_token); t consulenze.persona; g date := (c->>'g')::date; ca numeric := (c->>'a')::numeric; o date := consulenze.oggi();
  dw int; vecchia consulenze.cons; nid bigint := nullif(c->>'id','')::bigint; aperto boolean; diretta text;
begin
  perform pg_advisory_xact_lock(hashtext('consulenze'));
  select * into t from persona where person = c->>'p';
  if t.person is null or not t.fa or t.assente then raise exception 'Trainer non disponibile'; end if;
  if t.jolly and me.person <> t.person then raise exception 'Trainer non disponibile'; end if;
  -- nome, cognome e telefono obbligatori (chi passa una consulenza già presa tiene i dati che ha)
  if not exists (select 1 from cons where id = nid and cliente = c->>'n' and tel = c->>'tel') then
    if trim(coalesce(c->>'n','')) !~ '\S{2,}\s+\S{2,}' then raise exception 'Servono nome e cognome del cliente'; end if;
    if length(regexp_replace(coalesce(c->>'tel',''),'\D','','g')) not between 9 and 15 then raise exception 'Numero di telefono non valido: controlla le cifre'; end if;
  end if;
  if c->>'da' not in ('Chiamata','Di persona','WhatsApp','Modulo sito') then raise exception 'Provenienza non valida'; end if;
  dw := extract(isodow from g)::int - 1;
  if g < o or g > o + 56 then raise exception 'Data non valida'; end if;
  if g = o and ca <= extract(hour from now() at time zone 'Europe/Rome') + extract(minute from now() at time zone 'Europe/Rome') / 60 then raise exception 'Orario già passato'; end if;
  aperto := exists (select 1 from voce where person = t.person and kind = 'lm' and giorno = g and a <= ca and b >= ca + 1 and sede = c->>'s');
  if not aperto then
    -- stesso giorno e ora passati a un collega: il cliente è già d'accordo, i 2 giorni non servono
    if g < o + 2 and not exists (select 1 from cons where id = nid and st = 'no' and giorno = g and a = ca and sede = c->>'s') then raise exception 'Servono almeno 2 giorni: lo può aprire solo il trainer'; end if;
    if dw > 4 then raise exception 'Il sabato si prenota solo se il trainer lo apre'; end if;
    if not exists (select 1 from voce where person = t.person and kind = 'fascia' and (giorno = g or dow = dw) and a <= ca and b >= ca + 1 and sede = c->>'s') then raise exception 'Orario non più disponibile'; end if;
  end if;
  if exists (select 1 from voce where person = t.person and kind = 'imp' and (giorno = g or dow = dw) and a < ca + 1 and b > ca) then raise exception 'Orario non più disponibile'; end if;
  if exists (select 1 from cons where person = t.person and giorno = g and st in ('wait','ok') and a < ca + 1 and a + 1 > ca and id is distinct from nid) then raise exception 'Orario appena preso: scegline un altro'; end if;
  diretta := case when t.person = me.person then 'ok' else 'wait' end;
  if nid is not null then
    select * into vecchia from cons where id = nid;
    if vecchia.id is null or vecchia.st not in ('no','mv') then raise exception 'Consulenza non da spostare'; end if;
    if not me.admin and vecchia.person <> me.person then raise exception 'Può farlo solo Andrea o il trainer'; end if;
    update cons set person = t.person, prima = null, giorno = g, a = ca, sede = c->>'s', cliente = left(trim(c->>'n'),80), tel = left(trim(c->>'tel'),30), obiettivo = left(nullif(trim(c->>'o'),''),200), da = c->>'da',
      wa = coalesce((c->>'wa')::boolean,true), wa_inviato = false, st = diretta, attesa_dal = now(), sollecito = false, rev = rev + 1 where id = nid;
    return nid;
  end if;
  insert into cons(person, giorno, a, sede, cliente, tel, obiettivo, da, wa, st, creato_da) values (t.person, g, ca, c->>'s', left(trim(c->>'n'),80), left(trim(c->>'tel'),30), left(nullif(trim(c->>'o'),''),200), c->>'da',
    coalesce((c->>'wa')::boolean,true), diretta, me.person) returning id into nid;
  return nid;
end $$;
create or replace function public.con_job(p_secret text) returns jsonb language plpgsql security definer set search_path = consulenze as $$
declare o date; h int; r jsonb; dest text;
begin
  perform consulenze.chk(p_secret); o := consulenze.oggi(); h := extract(hour from now() at time zone 'Europe/Rome');
  perform set_config('con.chi', 'Automatico', true);
  insert into battito values (1, now()) on conflict (id) do update set at = now();
  -- al trainer dopo 3 ore, ad Andrea dopo 8 (per oggi e domani: 1 e 2 ore)
  insert into avviso(testo, per) select 'Rispondi alla consulenza di ' || cliente || ' del ' || to_char(giorno,'DD/MM') || ' alle ' || consulenze.ora(a) || ': accetta o rifiuta', person from cons
    where st = 'wait' and (ricordato is null or ricordato < attesa_dal) and giorno >= o and attesa_dal < now() - case when giorno <= o + 1 then interval '1 hour' else interval '3 hours' end;
  update cons set ricordato = now() where st = 'wait' and (ricordato is null or ricordato < attesa_dal) and giorno >= o and attesa_dal < now() - case when giorno <= o + 1 then interval '1 hour' else interval '3 hours' end;
  with z as (update cons set sollecito = true where st = 'wait' and not sollecito and giorno >= o and ricordato >= attesa_dal
      and attesa_dal < now() - case when giorno <= o + 1 then interval '2 hours' else interval '8 hours' end
      and ricordato < now() - case when giorno <= o + 1 then interval '1 hour' else interval '3 hours' end returning *)
    insert into avviso(testo) select person || ' non risponde da ' || floor(extract(epoch from now() - attesa_dal) / 3600)::int || ' ore: consulenza di ' || cliente || ' del ' || to_char(giorno,'DD/MM') || ' alle ' || consulenze.ora(a) from z;
  -- un destinatario per giro: lo script manda tutti gli avvisi all'indirizzo in "admin"
  select avviso.per into dest from avviso where not inviato order by ts < now() - interval '30 minutes', id limit 1; -- se un indirizzo non va, non blocca gli altri
  select jsonb_build_object(
    'cons', coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'rev',c.rev,'attiva',c.st in ('wait','ok'),'st',c.st,'person',c.person,'email',p.email,'giorno',c.giorno,'a',c.a,'sede',c.sede,'cliente',c.cliente || ' ' || regexp_replace(c.tel,'[^0-9+]','','g'),'tel',c.tel,'obiettivo',c.obiettivo,'da',c.da,'presa_da',c.creato_da))
      from (select * from cons where rev > synced order by id limit 20) c join persona p using(person)), '[]'),
    'avvisi', coalesce((select jsonb_agg(jsonb_build_object('id',id,'testo',testo)) from avviso where not inviato and per is not distinct from dest), '[]'),
    'admin', (select email from persona where case when dest is null then admin else person = dest end limit 1),
    'domani', case when h >= 19 then coalesce((select jsonb_agg(x) from (select c.person, p.email, o + 1 as giorno, jsonb_agg(consulenze.ora(c.a) || ' · ' || c.cliente || ' · ' || c.sede || ' · ' || c.tel order by c.a) righe
      from cons c join persona p using(person) where c.giorno = o + 1 and c.st in ('wait','ok') and not exists (select 1 from inviati i where i.giorno = o + 1 and i.person = c.person) group by 1,2) x), '[]') else '[]' end) into r;
  return r;
end $$;

-- v7: consulenza cancellata direttamente da Google Calendar = annullata anche nell'app (avvisati Andrea e il trainer); quelle passate non si toccano
create or replace function public.con_job_fatto(p_secret text, p_cons jsonb, p_avvisi jsonb, p_domani jsonb, p_risposte jsonb) returns void language plpgsql security definer set search_path = consulenze as $$
declare x jsonb; k consulenze.cons; m text;
begin
  perform consulenze.chk(p_secret);
  perform pg_advisory_xact_lock(hashtext('consulenze'));
  for x in select * from jsonb_array_elements(coalesce(p_cons,'[]')) loop update cons set synced = greatest(synced, (x->>'rev')::int) where id = (x->>'id')::bigint; end loop;
  update avviso set inviato = true where id in (select value::bigint from jsonb_array_elements_text(coalesce(p_avvisi,'[]')));
  for x in select * from jsonb_array_elements(coalesce(p_domani,'[]')) loop insert into inviati values ((x->>'giorno')::date, x->>'person') on conflict do nothing; end loop;
  for x in select * from jsonb_array_elements(coalesce(p_risposte,'[]')) loop
    if (x->>'annullata')::boolean then
      perform set_config('con.chi', 'Google Calendar', true);
      update cons set st = 'x', rev = rev + 1 where id = (x->>'id')::bigint and st in ('wait','ok') and rev <= synced and giorno >= consulenze.oggi() returning * into k;
      if found then
        m := 'Annullata da Google Calendar: consulenza di ' || k.cliente || ' del ' || to_char(k.giorno,'DD/MM') || ' alle ' || consulenze.ora(k.a) || ' con ' || k.person;
        insert into avviso(testo) values (m);
        insert into avviso(testo, per) select m, person from persona where person in (k.person, k.prima) and not admin;
      end if;
    elsif exists (select 1 from cons c join persona p using(person) where c.id = (x->>'id')::bigint and c.st = 'wait' and c.rev <= c.synced and lower(p.email) = lower(x->>'email')) then perform set_config('con.chi', (select person from cons where id = (x->>'id')::bigint) || ' (dalla mail)', true); perform consulenze.risposta((x->>'id')::bigint, (x->>'ok')::boolean); end if;
  end loop;
end $$;
