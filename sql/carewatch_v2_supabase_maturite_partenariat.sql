-- =============================================================================
-- CareWatch · Maturité en équité, version 0.4 de la grille (14 déc. 2026)
-- Septième dimension « Partenariat avec les patient·e·s » et quatre chiffres annuels.
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque. Prérequis : maturite.sql, seuil_5.sql.
-- =============================================================================

-- 1. Les chiffres annuels publiés avec l'autoévaluation
alter table public.maturite_autoevaluations add column if not exists chiffres jsonb not null default '{}'::jsonb;

-- 2. Enregistrement : sept dimensions, chiffres annuels
create or replace function public.etab_maturite_enregistrer(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_etab   text := public.cw_etablissement_courant();
  v_niv    jsonb := p->'niveaux';
  v_chif   jsonb := coalesce(p->'chiffres', '{}'::jsonb);
  v_min    integer := 6;
  v_cle    text;
  v_val    text;
  v_n      integer := 0;
begin
  if v_etab is null then raise exception 'Accès réservé aux comptes établissement' using errcode = '42501'; end if;
  if v_niv is null or jsonb_typeof(v_niv) <> 'object' then raise exception 'Niveaux manquants'; end if;
  if jsonb_typeof(v_chif) <> 'object' or length(v_chif::text) > 2000 then raise exception 'Chiffres invalides'; end if;
  for v_cle, v_val in select key, value from jsonb_each_text(v_niv) loop
    if v_val !~ '^[0-6]$' then raise exception 'Stade invalide pour %', v_cle; end if;
    v_min := least(v_min, v_val::int);
    v_n := v_n + 1;
  end loop;
  if v_n < 7 then raise exception 'Les sept dimensions doivent être renseignées'; end if;
  insert into public.maturite_autoevaluations (etablissement_id, niveaux, stade_declare, grille_version, user_id, chiffres)
  values (v_etab, v_niv, v_min, coalesce(p->>'grille_version', '0.4'), auth.uid(), v_chif)
  on conflict (etablissement_id) do update
    set niveaux = excluded.niveaux, stade_declare = excluded.stade_declare, grille_version = excluded.grille_version,
        user_id = excluded.user_id, chiffres = excluded.chiffres, modifie_le = now();
  return jsonb_build_object('ok', true, 'etablissement_id', v_etab, 'stade_declare', v_min, 'modifie_le', now());
end $$;
revoke execute on function public.etab_maturite_enregistrer(jsonb) from public, anon;
grant  execute on function public.etab_maturite_enregistrer(jsonb) to authenticated;

-- 3. Lecture publique, avec les chiffres annuels
create or replace function public.maturite_publiques()
returns jsonb language sql stable security definer set search_path = public, extensions as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'etablissement_id', m.etablissement_id, 'nom', e.nom_complet, 'niveaux', m.niveaux,
           'stade_declare', m.stade_declare, 'grille_version', m.grille_version, 'modifie_le', m.modifie_le,
           'chiffres', m.chiffres)
         order by e.nom_complet), '[]'::jsonb)
  from public.maturite_autoevaluations m
  join public.etablissements e on e.id = m.etablissement_id;
$$;
grant execute on function public.maturite_publiques() to anon, authenticated;

-- 4. Partenariat de soins vu par les patient·e·s, par établissement, publié seulement dès 30 réponses
--    Sert à confirmer le stade 4 ou plus de la dimension Partenariat (note d'au moins 6 sur 10).
create or replace function public.maturite_partenariat_publique()
returns jsonb language sql stable security definer set search_path = public, extensions as $$
  select coalesce(jsonb_object_agg(etablissement_id, jsonb_build_object('score', score, 'n', n)), '{}'::jsonb)
  from (
    select etablissement_id, count(*) as n,
           round(avg((part_comprendre + part_ecoute + part_decision) / 3.0), 1) as score
    from public.recits
    where statut in ('verifie', 'publie') and etablissement_id is not null
      and role in ('patient', 'proche')
      and part_comprendre is not null and part_ecoute is not null and part_decision is not null
    group by etablissement_id
    having count(*) >= 30
  ) t;
$$;
grant execute on function public.maturite_partenariat_publique() to anon, authenticated;

-- Contrôle
select etablissement_id, stade_declare, grille_version, chiffres, modifie_le from public.maturite_autoevaluations order by modifie_le desc;
