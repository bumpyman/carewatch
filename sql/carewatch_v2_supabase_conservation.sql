-- Conservation des signalements : 1 an (décision du 6 déc. 2026).
-- À exécuter par l'équipe dans l'éditeur SQL de Supabase. Rien n'est supprimé par ce script seul :
-- il crée la fonction, puis la planification est à activer volontairement (dernier bloc).

create or replace function public.cw_purger_recits_anciens()
returns integer language plpgsql security definer set search_path = public as $$
declare
  v_n integer;
begin
  with vieux as (
    select numero from public.recits where cree_le < now() - interval '1 year'
  ), j as (
    delete from public.recits_journal where numero in (select numero from vieux)
  )
  delete from public.recits where numero in (select numero from vieux);
  get diagnostics v_n = row_count;
  return v_n;
end $$;

revoke all on function public.cw_purger_recits_anciens() from public, anon, authenticated;

-- Pour voir combien de signalements seraient concernés, sans rien supprimer :
-- select count(*) from public.recits where cree_le < now() - interval '1 year';

-- Planification quotidienne (extension pg_cron à activer dans Supabase) :
-- select cron.schedule('cw-purge-recits', '17 3 * * *', $$select public.cw_purger_recits_anciens()$$);
