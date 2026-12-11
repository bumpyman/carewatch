-- =============================================================================
-- CareWatch · Seuil de masquage porté à 5 dans le tableau de bord des établissements
-- Décision du 11 déc. 2026 : aucun indicateur n'est montré à un établissement sous cinq
-- témoignages ou réponses, comme sur les pages publiques et dans la page « Vos données ».
-- Le seuil de convergence des alertes (trois témoignages vérifiés) reste inchangé.
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque.
-- Prérequis : personnel.sql, alertes_securite.sql.
-- =============================================================================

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
        'epuisement', (select case when count(*) >= 5 then round(avg(epuisement), 1) end from base where epuisement is not null),
        'leadership', (select case when count(*) >= 5 then round(avg(leadership), 1) end from base where leadership is not null),
        'n_part_patients', (select count(*) from base where role in ('patient', 'proche') and part_comprendre is not null and part_ecoute is not null and part_decision is not null),
        'partenariat_patients', (select case when count(*) >= 5 then round(avg((part_comprendre + part_ecoute + part_decision) / 3.0), 1) end from base where role in ('patient', 'proche') and part_comprendre is not null and part_ecoute is not null and part_decision is not null),
        'n_part_personnel', (select count(*) from base where role = 'professionnel' and part_comprendre is not null and part_ecoute is not null and part_decision is not null),
        'n_qvt', (select count(*) from base where public.cw_qvt_soc(qvt) is not null),
        'qvt_soc', (select case when count(*) >= 5 then round(avg(public.cw_qvt_soc(qvt)), 1) end from base where public.cw_qvt_soc(qvt) is not null),
        'qvt_ress', (select case when count(*) >= 5 then round(avg(public.cw_qvt_ress(qvt)), 1) end from base where public.cw_qvt_ress(qvt) is not null),
        'qvt_stress', (select case when count(*) >= 5 then round(avg(public.cw_qvt_stress(qvt)), 1) end from base where public.cw_qvt_stress(qvt) is not null),
        'n_sc_patients', (select count(*) from base where public.cw_sc_pat(ressources) is not null),
        'sc_patients', (select case when count(*) >= 5 then round(avg(public.cw_sc_pat(ressources)), 1) end from base where public.cw_sc_pat(ressources) is not null),
        'partenariat_personnel', (select case when count(*) >= 5 then round(avg((part_comprendre + part_ecoute + part_decision) / 3.0), 1) end from base where role = 'professionnel' and part_comprendre is not null and part_ecoute is not null and part_decision is not null),
        'a_repondre', (select count(*) from base where type <> 'enquete' and reponse is null),
        'repondus', (select count(*) from base where reponse is not null),
        'repondus_14j', (select count(*) from base where reponse is not null and reponse_le <= coalesce(verifie_le, cree_le) + interval '14 days'),
        'en_retard', (select count(*) from base where type <> 'enquete' and reponse is null and coalesce(verifie_le, cree_le) < now() - interval '14 days')
      ),
      'par_service', coalesce((select jsonb_agg(jsonb_build_object('service', service, 'n', case when n >= 5 then n end, 'masque', n < 5,
                        'ressenti', case when n >= 5 then round(ressenti, 2) end, 'positifs', case when n >= 5 then positifs end,
                        'epuisement', case when n_personnel >= 5 then round(epuisement, 1) end,
                        'leadership', case when n_personnel >= 5 then round(leadership, 1) end,
                        'partenariat', case when n_part_pat >= 5 then round(part_pat, 1) end,
                        'partenariat_personnel', case when n_part_pro >= 5 then round(part_pro, 1) end,
                        'qvt_soc', case when n_qvt >= 5 then round(qvt_soc, 1) end,
                        'qvt_ress', case when n_qvt >= 5 then round(qvt_ress, 1) end,
                        'qvt_stress', case when n_qvt >= 5 then round(qvt_stress, 1) end,
                        'sc_pat', case when n_sc >= 5 then round(sc_pat, 1) end) order by n desc) from par_service), '[]'::jsonb),
      'par_motif', coalesce((select jsonb_agg(jsonb_build_object('motif', motif, 'n', case when n >= 5 then n end, 'masque', n < 5) order by n desc) from par_motif), '[]'::jsonb),
      'par_mois', coalesce((select jsonb_agg(jsonb_build_object('mois', mois, 'n', n, 'ressenti', case when n >= 5 then round(ressenti, 2) end) order by mois) from par_mois), '[]'::jsonb),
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
