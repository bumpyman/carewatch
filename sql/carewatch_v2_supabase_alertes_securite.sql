-- =============================================================================
-- CareWatch · Suivi des alertes, suivi du signalement, peur de signaler
-- 1. Alertes de convergence : trois témoignages vérifiés ou plus, même établissement,
--    même service, même motif, sur douze mois. L'établissement inscrit pour chacune
--    une décision, une fonction responsable et une échéance, puis la clôture écrite.
-- 2. Compte public par établissement : alertes ouvertes, alertes sans décision écrite
--    depuis plus de 90 jours, alertes clôturées. Aucun service ni motif n'est publié.
-- 3. Suivi par la personne (numéro + code) : étapes datées et suite donnée aux alertes
--    qui concernent son témoignage.
-- 4. Questionnaire rapide du personnel : sécurité pour signaler (trois questions tirées
--    de l'échelle de sécurité psychologique d'Edmondson, 1999), renoncement à déclarer,
--    mesures défavorables après un signalement, encadrement d'une équipe.
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque.
-- Prérequis : etablissements.sql, personnel.sql.
-- =============================================================================

-- 1. Alertes ------------------------------------------------------------------
create table if not exists public.alertes_suivi (
  etablissement_id text not null,
  service          text not null,
  motif            text not null,
  decision         text,
  responsable      text,          -- fonction ou service, jamais un nom
  echeance         date,
  cloture_le       timestamptz,
  cloture_note     text,
  maj_le           timestamptz not null default now(),
  maj_par          uuid,
  primary key (etablissement_id, service, motif)
);
alter table public.alertes_suivi enable row level security;
revoke all on public.alertes_suivi from public, anon, authenticated;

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
$$;
revoke execute on function public.cw_alertes() from public, anon, authenticated;

create or replace function public.cw_alerte_etat(s public.alertes_suivi, p_derniere timestamptz)
returns text language sql stable as $$
  select case
    when s.cloture_le is not null and p_derniere > s.cloture_le then 'rouverte'
    when s.cloture_le is not null then 'cloturee'
    when s.decision is null then 'a_traiter'
    when s.echeance is not null and s.echeance < current_date then 'en_retard'
    else 'en_cours' end
$$;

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
    where a.etablissement_id = v_etab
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
  if not exists (select 1 from public.cw_alertes() a where a.etablissement_id = v_etab and a.service = v_service and a.motif = v_motif) then
    raise exception 'Alerte introuvable';
  end if;
  if v_decision is null or length(v_decision) < 20 then raise exception 'Décrivez la décision en 20 caractères au moins'; end if;
  if v_resp is null then raise exception 'Indiquez la fonction responsable'; end if;
  begin v_ech := (p->>'echeance')::date; exception when others then v_ech := null; end;
  if v_ech is null then raise exception 'Indiquez une échéance'; end if;
  if v_clore and (v_note is null or length(v_note) < 20) then raise exception 'Décrivez le résultat en 20 caractères au moins pour clore'; end if;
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

-- 2. Compte public par établissement -------------------------------------------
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
    group by a.etablissement_id
  ) t
$$;
revoke execute on function public.alertes_publiques() from public;
grant  execute on function public.alertes_publiques() to anon, authenticated;

-- 3. Lecture par la personne : étapes et suite donnée aux alertes ---------------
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
      select jsonb_agg(jsonb_build_object('motif', a.motif, 'ouverte_le', a.ouverte_le, 'decision', s.decision,
                                          'responsable', s.responsable, 'echeance', s.echeance,
                                          'cloture_le', s.cloture_le, 'cloture_note', s.cloture_note,
                                          'etat', public.cw_alerte_etat(s, a.derniere)))
      from public.cw_alertes() a
      left join public.alertes_suivi s on s.etablissement_id = a.etablissement_id and s.service = a.service and s.motif = a.motif
      where a.etablissement_id = r.etablissement_id
        and a.service = coalesce(nullif(r.service, ''), 'Non précisé')
        and r.motifs_percus ? a.motif
    ), '[]'::jsonb) else '[]'::jsonb end
  );
end $$;
grant execute on function public.lire_recit(text, text) to anon, authenticated;

-- 4. Sécurité pour signaler (personnel) ----------------------------------------
alter table public.recits
  add column if not exists cadre            boolean,
  add column if not exists securite         jsonb,   -- e1 e2 e3, valeurs 1 à 5 ; e1 et e3 inversées
  add column if not exists renonce_declarer text,    -- oui | non | sans_reponse
  add column if not exists represailles     text;    -- oui | non | sans_signalement

create or replace function public.cw_securite(q jsonb) returns numeric language sql immutable as $fn$
  select case when q ?& array['e1','e2','e3'] then
    round((((6 - (q->>'e1')::int) + (q->>'e2')::int + (6 - (q->>'e3')::int)) / 3.0 - 1) * 2.5, 2) end
$fn$;

create or replace function public.soumettre_enquete(p jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_res jsonb;
  v_p   jsonb;
  v_pro boolean := p->>'role' = 'professionnel';
begin
  if p is null or pg_column_size(p) > 20000 then
    raise exception 'Requête trop volumineuse';
  end if;
  if coalesce((p->>'dms_max')::int, 0) < 28 or (p->>'dms_score') is null then
    raise exception 'Les sept questions doivent être renseignées';
  end if;
  v_p := (p - 'description' - 'impact' - 'type' - 'epuisement' - 'leadership' - 'part_comprendre' - 'part_ecoute' - 'part_decision' - 'qvt' - 'ressources'
            - 'cadre' - 'securite' - 'renonce_declarer' - 'represailles')
         || jsonb_build_object('type', 'enquete',
                               'description', case when v_pro then 'Baromètre d’expérience du personnel : réponse sans récit.' else 'Baromètre d’expérience patient : réponse sans récit.' end,
                               'publier_fiche', false, 'lecture_texte_complet', false, 'accepte_recontact_email', false);
  v_res := public.soumettre_recit(v_p);
  update public.recits
     set statut = 'verifie', modifie_le = now(),
         renoncement = case when p->>'renoncement' in ('oui', 'non', 'ne_sait_pas') then p->>'renoncement' end,
         confiance   = case when (p->>'confiance') ~ '^[1-5]$' then (p->>'confiance')::int end,
         epuisement  = case when v_pro and (p->>'epuisement') ~ '^(10|[0-9])$' then (p->>'epuisement')::int end,
         leadership  = case when v_pro and (p->>'leadership') ~ '^(10|[0-9])$' then (p->>'leadership')::int end,
         part_comprendre = case when (p->>'part_comprendre') ~ '^(10|[0-9])$' then (p->>'part_comprendre')::int end,
         part_ecoute     = case when (p->>'part_ecoute')     ~ '^(10|[0-9])$' then (p->>'part_ecoute')::int end,
         part_decision   = case when (p->>'part_decision')   ~ '^(10|[0-9])$' then (p->>'part_decision')::int end,
         qvt        = case when v_pro then public.cw_echelle5(p->'qvt', array['c1','c2','m1','m2','s1','s2','r1','r2','r3','r4','t1','t2','t3']) end,
         ressources = case when p->>'role' in ('patient', 'proche') then public.cw_echelle5(p->'ressources', array['comprendre','gerer','sens','aide','options','preferences','proches']) end,
         cadre      = case when v_pro and p->>'cadre' in ('true', 'false') then (p->>'cadre')::boolean end,
         securite   = case when v_pro then public.cw_echelle5(p->'securite', array['e1','e2','e3']) end,
         renonce_declarer = case when v_pro and p->>'renonce_declarer' in ('oui', 'non', 'sans_reponse') then p->>'renonce_declarer' end,
         represailles     = case when v_pro and p->>'represailles' in ('oui', 'non', 'sans_signalement') then p->>'represailles' end
   where numero = v_res->>'numero' and type = 'enquete';
  return v_res;
end $$;
revoke execute on function public.soumettre_enquete(jsonb) from public;
grant execute on function public.soumettre_enquete(jsonb) to anon, authenticated;

-- Restitution à l'établissement : groupes de moins de 5 réponses masqués
create or replace function public.cw_securite_groupe(p_etab text, p_cadre boolean)
returns jsonb language sql stable security definer set search_path = public, extensions as $$
  with b as (
    select * from public.recits
    where etablissement_id = p_etab and statut in ('verifie', 'publie') and type = 'enquete' and role = 'professionnel'
      and (p_cadre is null or cadre = p_cadre)
      and (securite is not null or renonce_declarer is not null or represailles is not null)
  ), c as (
    select count(*) as n,
           count(public.cw_securite(securite)) as n_sec, avg(public.cw_securite(securite)) as sec,
           count(*) filter (where renonce_declarer in ('oui', 'non')) as n_ren,
           count(*) filter (where renonce_declarer = 'oui') as ren_oui,
           count(*) filter (where represailles in ('oui', 'non')) as n_rep,
           count(*) filter (where represailles = 'oui') as rep_oui
    from b
  )
  select jsonb_build_object(
    'n', n,
    'securite', case when n_sec >= 5 then round(sec, 1) end,
    'renonce_pct', case when n_ren >= 5 then round(100.0 * ren_oui / n_ren) end,
    'represailles_pct', case when n_rep >= 5 then round(100.0 * rep_oui / n_rep) end)
  from c
$$;
revoke execute on function public.cw_securite_groupe(text, boolean) from public, anon, authenticated;

create or replace function public.etab_securite()
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_etab text := public.cw_etablissement_courant();
begin
  if v_etab is null then raise exception 'Accès réservé aux comptes établissement' using errcode = '42501'; end if;
  return jsonb_build_object(
    'ensemble', public.cw_securite_groupe(v_etab, null),
    'cadres',   public.cw_securite_groupe(v_etab, true),
    'equipes',  public.cw_securite_groupe(v_etab, false));
end $$;
revoke execute on function public.etab_securite() from public, anon;
grant  execute on function public.etab_securite() to authenticated;
