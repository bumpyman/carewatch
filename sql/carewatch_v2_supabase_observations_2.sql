-- =============================================================================
-- CareWatch · Les observations sur place déclenchent aussi des alertes
-- Décision du 11 déc. 2026 : une alerte s'ouvre quand 3 observations validées du
-- même lieu d'un établissement répondent « Non » au même point de la grille,
-- sur douze mois. Elle suit le même circuit que les alertes de témoignages :
-- le comité la voit dès 3, l'établissement et le public dès 5.
-- Les observations ne comptent pas dans la note d'équité : elles forment un
-- indicateur à part (part de « Oui »), calculé sur la page à partir de
-- observations_publiques().
--   service = 'lieu:' + code du lieu observé (par exemple lieu:urgences)
--   motif   = 'obs:' + code du point (par exemple obs:d1q1)
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque.
-- Prérequis : alertes_securite.sql, seuil_5.sql, observations.sql.
-- =============================================================================

create or replace function public.cw_alertes()
returns table(etablissement_id text, service text, motif text, n bigint, ouverte_le timestamptz, derniere timestamptz)
language sql stable security definer set search_path = public, extensions as $$
  select r.etablissement_id,
         coalesce(nullif(r.service, ''), 'Non précisé') as service,
         m as motif,
         count(*) as n,
         (array_agg(coalesce(r.verifie_le, r.cree_le) order by coalesce(r.verifie_le, r.cree_le)))[3] as ouverte_le,
         max(coalesce(r.verifie_le, r.cree_le)) as derniere
  from public.recits r, jsonb_array_elements_text(coalesce(r.motifs_percus, '[]'::jsonb)) as m
  where r.statut in ('verifie', 'publie') and r.type = 'signalement'
    and r.etablissement_id is not null and r.cree_le > now() - interval '12 months'
  group by 1, 2, 3
  having count(*) >= 3
  union all
  select o.etablissement_id,
         'lieu:' || o.lieu as service,
         'obs:' || e.key as motif,
         count(*) as n,
         (array_agg(coalesce(o.verifie_le, o.cree_le) order by coalesce(o.verifie_le, o.cree_le)))[3] as ouverte_le,
         max(coalesce(o.verifie_le, o.cree_le)) as derniere
  from public.observations o, jsonb_each(o.reponses) e
  where o.statut = 'valide' and e.value #>> '{}' = 'non'
    and o.date_visite >= current_date - 365
  group by 1, 2, 3
  having count(*) >= 3
$$;
revoke execute on function public.cw_alertes() from public, anon, authenticated;

-- Résumé public par établissement, pour la liste des établissements :
-- part de « Oui » sur les lieux qui comptent au moins 3 observations validées
-- (12 derniers mois). Aucun texte libre, aucun profil, aucune date.
create or replace function public.observations_resume()
returns jsonb language sql stable security definer set search_path = public as $$
  with o as (
    select etablissement_id, lieu, reponses from public.observations
    where statut = 'valide' and date_visite >= current_date - 365
  ), l as (
    select etablissement_id, lieu from o group by 1, 2 having count(*) >= 3
  ), r as (
    select o.etablissement_id,
           count(*) filter (where e.value #>> '{}' = 'oui') as oui,
           count(*) filter (where e.value #>> '{}' = 'non') as non
    from o join l using (etablissement_id, lieu), jsonb_each(o.reponses) e
    group by 1
  )
  select coalesce(jsonb_object_agg(etablissement_id, jsonb_build_object('oui', oui, 'non', non)), '{}'::jsonb) from r
$$;
revoke execute on function public.observations_resume() from public;
grant  execute on function public.observations_resume() to anon, authenticated;
