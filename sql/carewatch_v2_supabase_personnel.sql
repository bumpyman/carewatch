-- =============================================================================
-- CareWatch · Baromètre : santé mentale, leadership vécu, partenariat de soins, qualité de vie au travail
-- Deux questions dédiées, posées aux professionnel·le·s qui répondent au baromètre :
--   epuisement  0 à 10 : épuisement ressenti par le travail sur les quatre dernières semaines
--   leadership  0 à 10 : accord avec « ma ou mon responsable se met au service de l’équipe »
--   part_comprendre, part_ecoute, part_decision  0 à 10 : partenariat de soins, vu par les patient·e·s, proches et professionnel·le·s
--   qvt         (personnel)  : treize réponses de 1 à 5, approche salutogène (cohérence, ressources, stresseurs)
--   ressources  (patient·e·s, proches) : sept réponses de 1 à 5 (sens de cohérence, aide, partenariat)
-- Les moyennes sont restituées à l'établissement par service (cellules < 3 masquées).
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque. Prérequis : etablissements.sql.
-- =============================================================================

alter table public.recits
  add column if not exists epuisement integer,   -- 0 à 10
  add column if not exists leadership integer,   -- 0 à 10
  add column if not exists part_comprendre integer,   -- 0 à 10
  add column if not exists part_ecoute     integer,   -- 0 à 10
  add column if not exists part_decision   integer,   -- 0 à 10
  add column if not exists qvt        jsonb,       -- c1 c2 m1 m2 s1 s2 r1 r2 r3 r4 t1 t2 t3, valeurs 1 à 5
  add column if not exists ressources jsonb;       -- comprendre gerer sens aide options preferences proches, valeurs 1 à 5

-- Fonctions d'appui : validation des réponses et scores ramenés de 0 à 10
create or replace function public.cw_echelle5(p jsonb, cles text[])
returns jsonb language sql immutable as $fn$
  select nullif(coalesce(jsonb_object_agg(k, (p->>k)::int) filter (where (p->>k) ~ '^[1-5]$'), '{}'::jsonb), '{}'::jsonb)
  from unnest(cles) as k
$fn$;
create or replace function public.cw_qvt_soc(q jsonb) returns numeric language sql immutable as $fn$
  select case when q ?& array['c1','c2','m1','m2','s1','s2'] then round((((q->>'c1')::int + (q->>'c2')::int + (q->>'m1')::int + (q->>'m2')::int + (q->>'s1')::int + (q->>'s2')::int) / 6.0 - 1) * 2.5, 2) end $fn$;
create or replace function public.cw_qvt_ress(q jsonb) returns numeric language sql immutable as $fn$
  select case when q ?& array['r1','r2','r3','r4'] then round((((q->>'r1')::int + (q->>'r2')::int + (q->>'r3')::int + (q->>'r4')::int) / 4.0 - 1) * 2.5, 2) end $fn$;
create or replace function public.cw_qvt_stress(q jsonb) returns numeric language sql immutable as $fn$
  select case when q ?& array['t1','t2','t3'] then round((((q->>'t1')::int + (q->>'t2')::int + (q->>'t3')::int) / 3.0 - 1) * 2.5, 2) end $fn$;
create or replace function public.cw_sc_pat(r jsonb) returns numeric language sql immutable as $fn$
  select case when r ?& array['comprendre','gerer','sens'] then round((((r->>'comprendre')::int + (r->>'gerer')::int + (r->>'sens')::int) / 3.0 - 1) * 2.5, 2) end $fn$;

-- 1. Dépôt d'une réponse au baromètre : les deux réponses du personnel sont enregistrées
create or replace function public.soumettre_enquete(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_res jsonb;
  v_p   jsonb;
begin
  if p is null or pg_column_size(p) > 20000 then
    raise exception 'Requête trop volumineuse';
  end if;
  if coalesce((p->>'dms_max')::int, 0) < 28 or (p->>'dms_score') is null then
    raise exception 'Les sept questions doivent être renseignées';
  end if;
  v_p := (p - 'description' - 'impact' - 'type' - 'epuisement' - 'leadership' - 'part_comprendre' - 'part_ecoute' - 'part_decision' - 'qvt' - 'ressources')
         || jsonb_build_object('type', 'enquete',
                               'description', case when p->>'role' = 'professionnel' then 'Baromètre d’expérience du personnel : réponse sans récit.' else 'Baromètre d’expérience patient : réponse sans récit.' end,
                               'publier_fiche', false, 'lecture_texte_complet', false, 'accepte_recontact_email', false);
  v_res := public.soumettre_recit(v_p);
  update public.recits
     set statut = 'verifie', modifie_le = now(),
         renoncement = case when p->>'renoncement' in ('oui', 'non', 'ne_sait_pas') then p->>'renoncement' end,
         confiance   = case when (p->>'confiance') ~ '^[1-5]$' then (p->>'confiance')::int end,
         epuisement  = case when p->>'role' = 'professionnel' and (p->>'epuisement') ~ '^(10|[0-9])$' then (p->>'epuisement')::int end,
         leadership  = case when p->>'role' = 'professionnel' and (p->>'leadership') ~ '^(10|[0-9])$' then (p->>'leadership')::int end,
         part_comprendre = case when (p->>'part_comprendre') ~ '^(10|[0-9])$' then (p->>'part_comprendre')::int end,
         part_ecoute     = case when (p->>'part_ecoute')     ~ '^(10|[0-9])$' then (p->>'part_ecoute')::int end,
         part_decision   = case when (p->>'part_decision')   ~ '^(10|[0-9])$' then (p->>'part_decision')::int end,
         qvt        = case when p->>'role' = 'professionnel' then public.cw_echelle5(p->'qvt', array['c1','c2','m1','m2','s1','s2','r1','r2','r3','r4','t1','t2','t3']) end,
         ressources = case when p->>'role' in ('patient', 'proche') then public.cw_echelle5(p->'ressources', array['comprendre','gerer','sens','aide','options','preferences','proches']) end
   where numero = v_res->>'numero' and type = 'enquete';
  return v_res;
end $$;
revoke execute on function public.soumettre_enquete(jsonb) from public;
grant execute on function public.soumettre_enquete(jsonb) to anon, authenticated;

-- 2. Tableau de bord de l'établissement : épuisement et leadership vécu, au total et par service
create or replace function public.etab_tableau_de_bord()
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_etab text := public.cw_etablissement_courant();
begin
  if v_etab is null then raise exception 'Accès réservé aux comptes établissement' using errcode = '42501'; end if;
  return (
    with base as (
      select r.*, rep.texte as reponse, rep.cree_le as reponse_le
      from public.recits r
      left join public.reponses_etablissement rep on rep.numero = r.numero
      where r.etablissement_id = v_etab and r.statut in ('verifie', 'publie')
    ),
    par_service as (
      select coalesce(nullif(service, ''), 'Non précisé') as service, count(*) as n,
             avg(dms_score::numeric / nullif(dms_max, 0)) filter (where type in ('signalement', 'enquete') and dms_max > 0) as ressenti,
             count(*) filter (where type = 'positif') as positifs,
             count(*) filter (where epuisement is not null) as n_personnel,
             avg(epuisement) as epuisement,
             avg(leadership) as leadership,
             count(*) filter (where role in ('patient', 'proche') and part_comprendre is not null and part_ecoute is not null and part_decision is not null) as n_part_pat,
             avg((part_comprendre + part_ecoute + part_decision) / 3.0) filter (where role in ('patient', 'proche') and part_comprendre is not null and part_ecoute is not null and part_decision is not null) as part_pat,
             count(*) filter (where role = 'professionnel' and part_comprendre is not null and part_ecoute is not null and part_decision is not null) as n_part_pro,
             avg((part_comprendre + part_ecoute + part_decision) / 3.0) filter (where role = 'professionnel' and part_comprendre is not null and part_ecoute is not null and part_decision is not null) as part_pro,
             count(*) filter (where public.cw_qvt_soc(qvt) is not null) as n_qvt,
             avg(public.cw_qvt_soc(qvt)) as qvt_soc, avg(public.cw_qvt_ress(qvt)) as qvt_ress, avg(public.cw_qvt_stress(qvt)) as qvt_stress,
             count(*) filter (where public.cw_sc_pat(ressources) is not null) as n_sc,
             avg(public.cw_sc_pat(ressources)) as sc_pat
      from base group by 1
    ),
    par_motif as (
      select m as motif, count(*) as n
      from base, jsonb_array_elements_text(coalesce(motifs_percus, '[]'::jsonb)) as m
      group by m
    ),
    par_mois as (
      select to_char(cree_le, 'YYYY-MM') as mois, count(*) as n,
             avg(dms_score::numeric / nullif(dms_max, 0)) filter (where type in ('signalement', 'enquete') and dms_max > 0) as ressenti
      from base group by 1
    )
    select jsonb_build_object(
      'etablissement_id', v_etab,
      'etablissement_nom', (select nom_complet from public.etablissements where id = v_etab),
      'calcule_le', now(),
      'total', jsonb_build_object(
        'verifies', (select count(*) from base),
        'signalements', (select count(*) from base where type = 'signalement'),
        'positifs', (select count(*) from base where type = 'positif'),
        'enquetes', (select count(*) from base where type = 'enquete'),
        'ressenti', (select round(avg(dms_score::numeric / nullif(dms_max, 0)), 2) from base where type in ('signalement', 'enquete') and dms_max > 0),
        'renoncement_oui', (select count(*) from base where renoncement = 'oui'),
        'renoncement_repondu', (select count(*) from base where renoncement is not null),
        'confiance', (select round(avg(confiance), 1) from base where confiance is not null),
        'personnel', (select count(*) from base where epuisement is not null or leadership is not null),
        'epuisement', (select case when count(*) >= 3 then round(avg(epuisement), 1) end from base where epuisement is not null),
        'leadership', (select case when count(*) >= 3 then round(avg(leadership), 1) end from base where leadership is not null),
        'n_part_patients', (select count(*) from base where role in ('patient', 'proche') and part_comprendre is not null and part_ecoute is not null and part_decision is not null),
        'partenariat_patients', (select case when count(*) >= 3 then round(avg((part_comprendre + part_ecoute + part_decision) / 3.0), 1) end from base where role in ('patient', 'proche') and part_comprendre is not null and part_ecoute is not null and part_decision is not null),
        'n_part_personnel', (select count(*) from base where role = 'professionnel' and part_comprendre is not null and part_ecoute is not null and part_decision is not null),
        'n_qvt', (select count(*) from base where public.cw_qvt_soc(qvt) is not null),
        'qvt_soc', (select case when count(*) >= 3 then round(avg(public.cw_qvt_soc(qvt)), 1) end from base where public.cw_qvt_soc(qvt) is not null),
        'qvt_ress', (select case when count(*) >= 3 then round(avg(public.cw_qvt_ress(qvt)), 1) end from base where public.cw_qvt_ress(qvt) is not null),
        'qvt_stress', (select case when count(*) >= 3 then round(avg(public.cw_qvt_stress(qvt)), 1) end from base where public.cw_qvt_stress(qvt) is not null),
        'n_sc_patients', (select count(*) from base where public.cw_sc_pat(ressources) is not null),
        'sc_patients', (select case when count(*) >= 3 then round(avg(public.cw_sc_pat(ressources)), 1) end from base where public.cw_sc_pat(ressources) is not null),
        'partenariat_personnel', (select case when count(*) >= 3 then round(avg((part_comprendre + part_ecoute + part_decision) / 3.0), 1) end from base where role = 'professionnel' and part_comprendre is not null and part_ecoute is not null and part_decision is not null),
        'a_repondre', (select count(*) from base where type <> 'enquete' and reponse is null),
        'repondus', (select count(*) from base where reponse is not null),
        'repondus_14j', (select count(*) from base where reponse is not null and reponse_le <= coalesce(verifie_le, cree_le) + interval '14 days'),
        'en_retard', (select count(*) from base where type <> 'enquete' and reponse is null and coalesce(verifie_le, cree_le) < now() - interval '14 days')
      ),
      'par_service', coalesce((select jsonb_agg(jsonb_build_object('service', service, 'n', case when n >= 3 then n end, 'masque', n < 3,
                        'ressenti', case when n >= 3 then round(ressenti, 2) end, 'positifs', case when n >= 3 then positifs end,
                        'epuisement', case when n_personnel >= 3 then round(epuisement, 1) end,
                        'leadership', case when n_personnel >= 3 then round(leadership, 1) end,
                        'partenariat', case when n_part_pat >= 3 then round(part_pat, 1) end,
                        'partenariat_personnel', case when n_part_pro >= 3 then round(part_pro, 1) end,
                        'qvt_soc', case when n_qvt >= 3 then round(qvt_soc, 1) end,
                        'qvt_ress', case when n_qvt >= 3 then round(qvt_ress, 1) end,
                        'qvt_stress', case when n_qvt >= 3 then round(qvt_stress, 1) end,
                        'sc_pat', case when n_sc >= 3 then round(sc_pat, 1) end) order by n desc) from par_service), '[]'::jsonb),
      'par_motif', coalesce((select jsonb_agg(jsonb_build_object('motif', motif, 'n', case when n >= 3 then n end, 'masque', n < 3) order by n desc) from par_motif), '[]'::jsonb),
      'par_mois', coalesce((select jsonb_agg(jsonb_build_object('mois', mois, 'n', n, 'ressenti', case when n >= 3 then round(ressenti, 2) end) order by mois) from par_mois), '[]'::jsonb),
      'temoignages', coalesce((select jsonb_agg(jsonb_build_object(
          'numero', numero, 'type', type, 'mois', to_char(cree_le, 'YYYY-MM'), 'verifie_le', verifie_le, 'service', service,
          'type_incident', type_incident, 'motifs', motifs_percus, 'dms_score', dms_score, 'dms_max', dms_max,
          'reponse', reponse, 'reponse_le', reponse_le,
          'echeance', coalesce(verifie_le, cree_le) + interval '14 days'
        ) order by coalesce(verifie_le, cree_le) desc) from base where type <> 'enquete'), '[]'::jsonb)
    )
  );
end $$;
revoke execute on function public.etab_tableau_de_bord() from public, anon;
grant  execute on function public.etab_tableau_de_bord() to authenticated;

-- Contrôle
select count(*) filter (where epuisement is not null) as reponses_personnel,
       round(avg(epuisement), 1) as epuisement_moyen, round(avg(leadership), 1) as leadership_moyen,
       count(*) filter (where part_comprendre is not null) as reponses_partenariat,
       round(avg((part_comprendre + part_ecoute + part_decision) / 3.0), 1) as partenariat_moyen,
       count(*) filter (where qvt is not null) as reponses_qvt, round(avg(public.cw_qvt_soc(qvt)), 1) as coherence_travail_moyenne,
       count(*) filter (where ressources is not null) as reponses_ressources, round(avg(public.cw_sc_pat(ressources)), 1) as coherence_patients_moyenne
from public.recits where type = 'enquete';
