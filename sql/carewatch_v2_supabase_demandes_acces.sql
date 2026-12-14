-- =============================================================================
-- CareWatch · Fin des codes d'invitation, demandes d'accès aux comptes (14 décembre 2026)
-- Le site est ouvert à tout le monde sans code depuis le 6 décembre 2026.
-- 1. Tous les codes d'invitation sont désactivés et ne peuvent plus être vérifiés.
-- 2. Le formulaire « Demander un accès » réutilise la table demandes_invitation.
--    Une demande approuvée ne crée plus de code d'invitation : l'équipe ouvre ensuite
--    le compte dans « Comptes de l'équipe et des établissements » (code d'accès de 14 jours).
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque.
-- =============================================================================

-- 1. Codes d'invitation désactivés
update public.invitations set actif = false where actif;
do $$ begin
  revoke execute on function public.verifier_invitation(text) from anon, authenticated;
exception when undefined_function then null; end $$;
do $$ begin
  revoke execute on function public.verifier_invitation(text, text) from anon, authenticated;
exception when undefined_function then null; end $$;

-- 2. Décision sur une demande d'accès : approuver ou refuser, sans code d'invitation
create or replace function public.admin_demande_traiter(p_id uuid, p_decision text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_d public.demandes_invitation%rowtype;
begin
  if not public.cw_est_admin() then raise exception 'Accès refusé' using errcode = '42501'; end if;
  select * into v_d from public.demandes_invitation where id = p_id for update;
  if v_d.id is null then return jsonb_build_object('ok', false, 'erreur', 'Demande introuvable'); end if;
  if v_d.statut <> 'en_attente' then return jsonb_build_object('ok', false, 'erreur', 'Demande déjà traitée'); end if;
  if p_decision not in ('approuver', 'refuser') then return jsonb_build_object('ok', false, 'erreur', 'Décision inconnue'); end if;
  update public.demandes_invitation
     set statut = case when p_decision = 'approuver' then 'approuvee' else 'refusee' end,
         traite_le = now(), traite_par = auth.uid()
   where id = p_id;
  return jsonb_build_object('ok', true, 'email', v_d.email, 'nom', v_d.nom);
end $$;
revoke execute on function public.admin_demande_traiter(uuid, text) from public, anon;
grant execute on function public.admin_demande_traiter(uuid, text) to authenticated;

-- Contrôle : codes encore actifs (doit être vide)
select code, attribue_a from public.invitations where actif;
