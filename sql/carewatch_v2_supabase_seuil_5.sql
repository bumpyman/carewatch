-- =============================================================================
-- CareWatch · Seuil de masquage porté à 5 dans le tableau de bord des établissements
-- Décision du 11 déc. 2026 : aucun indicateur n'est montré à un établissement sous cinq
-- témoignages ou réponses, comme sur les pages publiques et dans la page « Vos données ».
-- Le seuil de convergence des alertes (trois témoignages vérifiés) reste inchangé.
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque.
-- Prérequis : etablissements.sql (cw_est_moderateur), personnel.sql, alertes_securite.sql.
-- Contenu : tableau de bord masqué sous 5 ; alertes vues par le comité dès 3, par l'établissement et le public dès 5.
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

-- =============================================================================
-- Alertes : le comité les voit dès 3 témoignages vérifiés, l'établissement et le public dès 5.
-- Décision du 11 déc. 2026. Sous 5, on pourrait deviner qui a témoigné dans un petit service.
-- =============================================================================

create or replace function public.etab_alertes()
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_etab text := public.cw_etablissement_courant();
begin
  if v_etab is null then raise exception 'Accès réservé aux comptes établissement' using errcode = '42501'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'service', a.service, 'motif', a.motif, 'n', a.n, 'ouverte_le', a.ouverte_le, 'derniere', a.derniere,
      'decision', s.decision, 'responsable', s.responsable, 'echeance', s.echeance,
      'cloture_le', s.cloture_le, 'cloture_note', s.cloture_note, 'maj_le', s.maj_le,
      'etat', public.cw_alerte_etat(s, a.derniere)
    ) order by a.ouverte_le)
    from public.cw_alertes() a
    left join public.alertes_suivi s on s.etablissement_id = a.etablissement_id and s.service = a.service and s.motif = a.motif
    where a.etablissement_id = v_etab and a.n >= 5
  ), '[]'::jsonb);
end $$;
revoke execute on function public.etab_alertes() from public, anon;
grant  execute on function public.etab_alertes() to authenticated;

create or replace function public.etab_alerte_suivre(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_etab     text := public.cw_etablissement_courant();
  v_service  text := coalesce(p->>'service', '');
  v_motif    text := coalesce(p->>'motif', '');
  v_decision text := nullif(trim(coalesce(p->>'decision', '')), '');
  v_resp     text := nullif(trim(coalesce(p->>'responsable', '')), '');
  v_ech      date;
  v_clore    boolean := coalesce((p->>'cloturer')::boolean, false);
  v_note     text := nullif(trim(coalesce(p->>'cloture_note', '')), '');
begin
  if v_etab is null then raise exception 'Accès réservé aux comptes établissement' using errcode = '42501'; end if;
  if not exists (select 1 from public.cw_alertes() a where a.etablissement_id = v_etab and a.service = v_service and a.motif = v_motif and a.n >= 5) then
    raise exception 'Alerte introuvable';
  end if;
  if v_decision is null or length(v_decision) < 20 then raise exception 'Décrivez la décision en 20 caractères au moins'; end if;
  if v_resp is null then raise exception 'Indiquez la fonction responsable'; end if;
  begin v_ech := (p->>'echeance')::date; exception when others then v_ech := null; end;
  if v_ech is null then raise exception 'Indiquez une échéance'; end if;
  if v_clore and (v_note is null or length(v_note) < 20) then raise exception 'Écrivez le bilan en 20 caractères au moins pour clore'; end if;
  insert into public.alertes_suivi (etablissement_id, service, motif, decision, responsable, echeance, cloture_le, cloture_note, maj_le, maj_par)
  values (v_etab, v_service, v_motif, left(v_decision, 1500), left(v_resp, 120), v_ech,
          case when v_clore then now() end, case when v_clore then left(v_note, 1500) end, now(), auth.uid())
  on conflict (etablissement_id, service, motif) do update
    set decision = excluded.decision, responsable = excluded.responsable, echeance = excluded.echeance,
        cloture_le = excluded.cloture_le, cloture_note = excluded.cloture_note, maj_le = now(), maj_par = auth.uid();
  return jsonb_build_object('ok', true);
end $$;
revoke execute on function public.etab_alerte_suivre(jsonb) from public, anon;
grant  execute on function public.etab_alerte_suivre(jsonb) to authenticated;

create or replace function public.alertes_publiques()
returns jsonb language sql stable security definer set search_path = public, extensions as $$
  select coalesce(jsonb_object_agg(etablissement_id, jsonb_build_object(
           'ouvertes', ouvertes, 'sans_decision_90j', sans_decision_90j, 'cloturees', cloturees)), '{}'::jsonb)
  from (
    select a.etablissement_id,
           count(*) filter (where public.cw_alerte_etat(s, a.derniere) <> 'cloturee') as ouvertes,
           count(*) filter (where s.decision is null and a.ouverte_le < now() - interval '90 days') as sans_decision_90j,
           count(*) filter (where public.cw_alerte_etat(s, a.derniere) = 'cloturee') as cloturees
    from public.cw_alertes() a
    left join public.alertes_suivi s on s.etablissement_id = a.etablissement_id and s.service = a.service and s.motif = a.motif
    where a.n >= 5
    group by a.etablissement_id
  ) t
$$;
revoke execute on function public.alertes_publiques() from public;
grant  execute on function public.alertes_publiques() to anon, authenticated;

-- Vue du comité (équipe de modération) : toutes les alertes dès 3 témoignages.
create or replace function public.comite_alertes()
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
begin
  if not public.cw_est_moderateur() then raise exception 'Accès refusé' using errcode = '42501'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'etablissement_id', a.etablissement_id, 'service', a.service, 'motif', a.motif, 'n', a.n, 'ouverte_le', a.ouverte_le,
      'etat', case when a.n < 5 then 'comite' else public.cw_alerte_etat(s, a.derniere) end
    ) order by a.n desc, a.ouverte_le)
    from public.cw_alertes() a
    left join public.alertes_suivi s on s.etablissement_id = a.etablissement_id and s.service = a.service and s.motif = a.motif
  ), '[]'::jsonb);
end $$;
revoke execute on function public.comite_alertes() from public, anon;
grant  execute on function public.comite_alertes() to authenticated;

-- Lecture par la personne : sous 5 témoignages, l'alerte apparaît « en examen par le comité », sans décision.
create or replace function public.lire_recit(p_numero text, p_code text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_emp text := public.cw_empreinte_client();
  v_id  uuid;
  r     public.recits;
begin
  if v_emp is not null then
    perform public.cw_controler_quota('ip:lire:' || v_emp, 60, interval '1 hour');
  end if;
  v_id := public.cw_verifier(p_numero, p_code);
  if v_id is null then return null; end if;
  select * into r from public.recits where id = v_id;
  return jsonb_build_object(
    'numero', r.numero, 'type', r.type, 'statut', r.statut, 'cree_le', r.cree_le, 'modifie_le', r.modifie_le,
    'role', r.role, 'source_professionnel', r.source_professionnel,
    'canton', r.canton, 'etablissement_nom', r.etablissement_nom, 'service', r.service,
    'date_incident', r.date_incident, 'type_incident', r.type_incident,
    'dms_score', r.dms_score, 'dms_max', r.dms_max,
    'recevoir_resultats', r.recevoir_resultats, 'recontact_echange', r.recontact_echange,
    'recontact_etude', r.recontact_etude, 'publier_fiche', r.publier_fiche,
    'usage_recherche', r.usage_recherche,
    'lecture_texte_complet', r.lecture_texte_complet, 'accepte_recontact_email', r.accepte_recontact_email,
    'renoncement', r.renoncement, 'confiance', r.confiance, 'verification_pro', r.verification_pro, 'verifie_le', r.verifie_le,
    'reponse_etablissement', (select jsonb_build_object('texte', texte, 'cree_le', cree_le) from public.reponses_etablissement where numero = r.numero),
    'alertes', case when r.statut in ('verifie', 'publie') and r.type = 'signalement' then coalesce((
      select jsonb_agg(case when a.n < 5 then jsonb_build_object('motif', a.motif, 'ouverte_le', a.ouverte_le, 'etat', 'comite')
                       else jsonb_build_object('motif', a.motif, 'ouverte_le', a.ouverte_le, 'decision', s.decision,
                                          'responsable', s.responsable, 'echeance', s.echeance,
                                          'cloture_le', s.cloture_le, 'cloture_note', s.cloture_note,
                                          'etat', public.cw_alerte_etat(s, a.derniere)) end)
      from public.cw_alertes() a
      left join public.alertes_suivi s on s.etablissement_id = a.etablissement_id and s.service = a.service and s.motif = a.motif
      where a.etablissement_id = r.etablissement_id
        and a.service = coalesce(nullif(r.service, ''), 'Non précisé')
        and r.motifs_percus ? a.motif
    ), '[]'::jsonb) else '[]'::jsonb end
  );
end $$;
grant execute on function public.lire_recit(text, text) to anon, authenticated;
