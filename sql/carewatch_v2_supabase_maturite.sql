-- =============================================================================
-- CareWatch · Maturité en équité : autoévaluations publiées par les établissements
-- Un compte établissement enregistre son autoévaluation (six dimensions, stades 0 à 6) ;
-- elle est lisible par tout le monde, en lecture seule, dans l'onglet Pyramide.
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque. Prérequis : etablissements.sql.
-- =============================================================================

create table if not exists public.maturite_autoevaluations (
  etablissement_id text primary key references public.etablissements(id) on delete cascade,
  niveaux          jsonb not null,
  stade_declare    integer not null check (stade_declare between 0 and 6),
  grille_version   text not null,
  user_id          uuid,
  cree_le          timestamptz not null default now(),
  modifie_le       timestamptz not null default now()
);
alter table public.maturite_autoevaluations enable row level security;
-- Lecture et écriture uniquement par les fonctions ci-dessous (security definer), pas d'accès direct.

-- 1. Enregistrement par le compte établissement connecté
create or replace function public.etab_maturite_enregistrer(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_etab   text := public.cw_etablissement_courant();
  v_niv    jsonb := p->'niveaux';
  v_min    integer := 6;
  v_cle    text;
  v_val    text;
  v_n      integer := 0;
begin
  if v_etab is null then raise exception 'Accès réservé aux comptes établissement' using errcode = '42501'; end if;
  if v_niv is null or jsonb_typeof(v_niv) <> 'object' then raise exception 'Niveaux manquants'; end if;
  for v_cle, v_val in select key, value from jsonb_each_text(v_niv) loop
    if v_val !~ '^[0-6]$' then raise exception 'Stade invalide pour %', v_cle; end if;
    v_min := least(v_min, v_val::int);
    v_n := v_n + 1;
  end loop;
  if v_n < 6 then raise exception 'Les six dimensions doivent être renseignées'; end if;
  insert into public.maturite_autoevaluations (etablissement_id, niveaux, stade_declare, grille_version, user_id)
  values (v_etab, v_niv, v_min, coalesce(p->>'grille_version', '0.2'), auth.uid())
  on conflict (etablissement_id) do update
    set niveaux = excluded.niveaux, stade_declare = excluded.stade_declare, grille_version = excluded.grille_version,
        user_id = excluded.user_id, modifie_le = now();
  return jsonb_build_object('ok', true, 'etablissement_id', v_etab, 'stade_declare', v_min, 'modifie_le', now());
end $$;
revoke execute on function public.etab_maturite_enregistrer(jsonb) from public, anon;
grant  execute on function public.etab_maturite_enregistrer(jsonb) to authenticated;

-- 2. Lecture publique, en lecture seule
create or replace function public.maturite_publiques()
returns jsonb language sql stable security definer set search_path = public, extensions as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'etablissement_id', m.etablissement_id, 'nom', e.nom_complet, 'niveaux', m.niveaux,
           'stade_declare', m.stade_declare, 'grille_version', m.grille_version, 'modifie_le', m.modifie_le)
         order by e.nom_complet), '[]'::jsonb)
  from public.maturite_autoevaluations m
  join public.etablissements e on e.id = m.etablissement_id;
$$;
grant execute on function public.maturite_publiques() to anon, authenticated;

-- Contrôle
select etablissement_id, stade_declare, grille_version, modifie_le from public.maturite_autoevaluations order by modifie_le desc;
