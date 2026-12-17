-- Conservation des signalements : version 2 (remplace la fonction de carewatch_v2_supabase_conservation.sql).
-- Règle : un signalement est effacé un an après son dépôt (décision du 6 déc. 2026).
-- Changements par rapport à la version 1 :
--   1. La réponse de l'établissement à un signalement (table reponses_etablissement) est effacée avec lui.
--      Sinon elle resterait sans signalement, avec son numéro.
--   2. Le nombre de signalements effacés chaque jour est inscrit dans un journal, sans aucun contenu.
-- À coller dans l'éditeur SQL de Supabase, puis Run. Rien n'est effacé par ce script seul :
-- la planification quotidienne (dernier bloc) est à activer volontairement.

create table if not exists public.cw_purge_journal (
  jour date primary key default current_date,
  n    integer not null default 0
);
alter table public.cw_purge_journal enable row level security;
revoke all on public.cw_purge_journal from public, anon, authenticated;

create or replace function public.cw_purger_recits_anciens()
returns integer language plpgsql security definer set search_path = public as $$
declare
  v_n integer;
begin
  with vieux as (
    select numero from public.recits where cree_le < now() - interval '1 year'
  ), j as (
    delete from public.recits_journal where numero in (select numero from vieux)
  ), r as (
    delete from public.reponses_etablissement where numero in (select numero from vieux)
  )
  delete from public.recits where numero in (select numero from vieux);
  get diagnostics v_n = row_count;
  insert into public.cw_purge_journal (jour, n) values (current_date, v_n)
  on conflict (jour) do update set n = public.cw_purge_journal.n + excluded.n;
  return v_n;
end $$;
revoke all on function public.cw_purger_recits_anciens() from public, anon, authenticated;

-- 1. Pour voir combien de signalements seraient effacés, sans rien supprimer :
--    select count(*) from public.recits where cree_le < now() - interval '1 year';
--
-- 2. Planification quotidienne à 3 h 17 (extension pg_cron à activer dans Supabase) :
--    select cron.schedule('cw-purge-recits', '17 3 * * *', $$select public.cw_purger_recits_anciens()$$);
--
-- POINT À DÉCIDER AVANT D'ACTIVER LA PLANIFICATION
-- Les indicateurs publics (indice d'équité, évolution dans le temps) se calculent à partir des signalements.
-- Après effacement, l'historique de plus d'un an disparaît des courbes. Le cahier des charges du Volet 1 prévoit
-- de ne garder ensuite que des agrégats. Pour garder l'évolution, il faudrait enregistrer chaque trimestre,
-- avant l'effacement, un total par établissement (nombre de témoignages vérifiés, ressenti moyen, retours positifs),
-- sans aucun contenu. Dites-moi si vous le souhaitez, et je prépare ce script.
