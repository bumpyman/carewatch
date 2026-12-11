-- CareWatch : observations citoyennes (sous-veillance).
-- Toute personne peut déposer une grille d'observation d'un établissement.
-- L'équipe de modération la vérifie. Les observations validées sont publiées
-- de façon agrégée, par établissement et par lieu, dès 3 observations validées du même lieu.
-- Prérequis : patch_complet (cw_controler_quota, cw_empreinte_client), moderation (cw_est_moderateur).

create table if not exists public.observations (
  id               uuid primary key default gen_random_uuid(),
  etablissement_id text not null,
  date_visite      date not null,
  lieu             text not null default 'autre',
  lieu_precis      text check (length(lieu_precis) <= 120),
  profil           text not null check (profil in ('patient','proche','professionnel','responsable','auditeur','citoyen')),
  reponses         jsonb not null,
  notes            text check (length(notes) <= 2000),
  statut           text not null default 'a_verifier' check (statut in ('a_verifier','valide','rejete')),
  motif_rejet      text,
  cree_le          timestamptz not null default now(),
  verifie_le       timestamptz
);
alter table public.observations enable row level security;
revoke all on public.observations from public, anon, authenticated;
alter table public.observations add column if not exists lieu text not null default 'autre';
alter table public.observations add column if not exists lieu_precis text;
create index if not exists observations_etab on public.observations (etablissement_id, lieu, statut);

-- Dépôt anonyme
create or replace function public.observation_soumettre(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_emp text;
  v_rep jsonb;
  v_id  uuid;
  k     text;
begin
  if p is null or pg_column_size(p) > 20000 then raise exception 'Requête trop volumineuse'; end if;
  perform public.cw_controler_quota('global:observation', 60, interval '10 minutes');
  v_emp := public.cw_empreinte_client();
  if v_emp is not null then
    perform public.cw_controler_quota('ip:observation:' || v_emp, 5, interval '1 hour');
  end if;
  if coalesce(p->>'etablissement_id','') = '' then raise exception 'Établissement manquant'; end if;
  if coalesce(p->>'lieu','') !~ '^[a-z_]{2,30}$' then raise exception 'Lieu manquant'; end if;
  if (p->>'date_visite')::date > current_date or (p->>'date_visite')::date < current_date - 365 then
    raise exception 'Date de visite invalide';
  end if;
  v_rep := coalesce(p->'reponses', '{}'::jsonb);
  if jsonb_typeof(v_rep) <> 'object' then raise exception 'Réponses invalides'; end if;
  for k in select jsonb_object_keys(v_rep) loop
    if k !~ '^d[0-9]{1,2}q[0-9]{1,2}$' or v_rep->>k not in ('oui','non','pasvu') then raise exception 'Réponses invalides'; end if;
  end loop;
  if (select count(*) from jsonb_object_keys(v_rep)) < 5 then raise exception 'Répondez à 5 points au moins'; end if;
  insert into public.observations (etablissement_id, lieu, lieu_precis, date_visite, profil, reponses, notes)
  values (left(p->>'etablissement_id', 80), p->>'lieu', nullif(left(coalesce(p->>'lieu_precis',''), 120), ''), (p->>'date_visite')::date, p->>'profil', v_rep, nullif(left(coalesce(p->>'notes',''), 2000), ''))
  returning id into v_id;
  return jsonb_build_object('ok', true);
end $$;
revoke execute on function public.observation_soumettre(jsonb) from public;
grant  execute on function public.observation_soumettre(jsonb) to anon, authenticated;

-- Résultats publics : par établissement, par lieu et par point, dès 3 observations validées du même lieu en 12 mois.
drop function if exists public.observations_publiques(text);
create or replace function public.observations_publiques(p_etab text)
returns jsonb language sql stable security definer set search_path = public as $$
  with o as (
    select lieu, reponses from public.observations
    where etablissement_id = p_etab and statut = 'valide' and date_visite >= current_date - 365
  ), l as (select lieu, count(*) as n from o group by lieu)
  select jsonb_build_object('n', (select count(*) from o), 'lieux', coalesce((
    select jsonb_object_agg(l.lieu, case when l.n < 3 then jsonb_build_object('n', l.n)
      else jsonb_build_object('n', l.n, 'points', (
        select jsonb_object_agg(k, jsonb_build_object('oui', oui, 'non', non)) from (
          select e.key as k, count(*) filter (where e.value #>> '{}' = 'oui') as oui, count(*) filter (where e.value #>> '{}' = 'non') as non
          from o, jsonb_each(o.reponses) e where o.lieu = l.lieu group by e.key) t)) end)
    from l), '{}'::jsonb));
$$;
revoke execute on function public.observations_publiques(text) from public;
grant  execute on function public.observations_publiques(text) to anon, authenticated;

-- Modération
create or replace function public.admin_observations()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  if not public.cw_est_moderateur() then raise exception 'Accès refusé' using errcode = '42501'; end if;
  return coalesce((select jsonb_agg(to_jsonb(o) order by o.statut = 'a_verifier' desc, o.cree_le desc)
    from (select * from public.observations order by cree_le desc limit 300) o), '[]'::jsonb);
end $$;
revoke execute on function public.admin_observations() from public, anon;
grant  execute on function public.admin_observations() to authenticated;

create or replace function public.admin_observation_statut(p_id uuid, p_statut text, p_motif text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.cw_est_moderateur() then raise exception 'Accès refusé' using errcode = '42501'; end if;
  if p_statut not in ('a_verifier','valide','rejete') then raise exception 'Statut invalide'; end if;
  update public.observations set statut = p_statut, motif_rejet = case when p_statut = 'rejete' then left(p_motif, 300) end, verifie_le = now() where id = p_id;
end $$;
revoke execute on function public.admin_observation_statut(uuid, text, text) from public, anon;
grant  execute on function public.admin_observation_statut(uuid, text, text) to authenticated;
