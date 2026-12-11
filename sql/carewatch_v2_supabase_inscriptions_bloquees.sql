-- CareWatch · Blocage des inscriptions non autorisées (11 décembre 2026)
--
-- Constat : depuis le 10 décembre 2026, un robot demande des codes de connexion pour des
-- adresses jetables (domaine euploading.com). Il appelle directement l'API d'authentification
-- de Supabase avec la clé publique du site, sans passer par le contrôle du code d'accès fait
-- dans la page. Supabase crée alors un compte vide et envoie un courriel depuis no-reply@carewat.ch,
-- qui revient en erreur. Ces envois répétés abîment la réputation du domaine carewat.ch.
--
-- Correctif : un « hook » exécuté par Supabase avant toute création de compte. Seules les adresses
-- inscrites dans public.moderateurs_autorises (modération, administration, établissements) peuvent
-- recevoir un compte. Les autres demandes sont refusées avant tout envoi de courriel.
-- Les comptes déjà créés et leur connexion ne changent pas.
-- Pour créer un compte à la main (Authentication > Users > Add user), l'adresse doit d'abord
-- figurer dans public.moderateurs_autorises, sinon la création est refusée.
--
-- 1. Exécuter ce script dans l'éditeur SQL de Supabase.
-- 2. Dans le tableau de bord : Authentication > Hooks > « Before User Created » > Postgres,
--    choisir le schéma public et la fonction hook_avant_creation_compte, puis enregistrer.

create or replace function public.hook_avant_creation_compte(event jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_email text := lower(trim(coalesce(event->'user'->>'email', '')));
begin
  if v_email <> '' and exists (
    select 1 from public.moderateurs_autorises m where lower(trim(m.email)) = v_email
  ) then
    return '{}'::jsonb;
  end if;
  return jsonb_build_object('error', jsonb_build_object(
    'http_code', 403,
    'message', 'Inscription réservée aux personnes invitées par l’équipe CareWatch.'
  ));
end;
$$;

revoke all on function public.hook_avant_creation_compte(jsonb) from public, anon, authenticated;
grant usage on schema public to supabase_auth_admin;
grant execute on function public.hook_avant_creation_compte(jsonb) to supabase_auth_admin;

-- Contrôle : comptes créés dont l'adresse n'est pas autorisée (probablement créés par le robot).
-- Cette requête ne supprime rien.
select u.id, u.email, u.created_at, u.last_sign_in_at
from auth.users u
where not exists (
  select 1 from public.moderateurs_autorises m where lower(trim(m.email)) = lower(trim(u.email))
)
order by u.created_at desc;
