-- Mesure du parcours de signalement : combien de personnes arrivent à chaque étape.
-- Le site envoie un « +1 » à l'arrivée sur une étape. Rien d'autre n'est envoyé : pas d'identifiant,
-- pas de cookie, pas d'adresse IP, pas de contenu. La base garde un total par jour, par parcours et par étape.
-- À coller dans l'éditeur SQL de Supabase, puis Run. Ré-exécutable sans risque.

create table if not exists public.parcours_mesure (
  jour     date     not null default current_date,
  parcours text     not null,      -- 'signalement' (patient·e, proche, témoin) ou 'signalement_pro' (professionnel·le)
  etape    smallint not null,      -- numéro de l'étape, à partir de 1
  n        integer  not null default 0,
  primary key (jour, parcours, etape)
);
alter table public.parcours_mesure enable row level security;
revoke all on public.parcours_mesure from public, anon, authenticated;

create or replace function public.parcours_compter(p_parcours text, p_etape integer)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_parcours not in ('signalement', 'signalement_pro') or p_etape is null or p_etape not between 1 and 12 then
    return;
  end if;
  insert into public.parcours_mesure (jour, parcours, etape, n) values (current_date, p_parcours, p_etape, 1)
  on conflict (jour, parcours, etape) do update set n = public.parcours_mesure.n + 1;
end $$;
revoke all on function public.parcours_compter(text, integer) from public;
grant  execute on function public.parcours_compter(text, integer) to anon, authenticated;

-- Lecture réservée à l'équipe de modération (compte avec second facteur).
create or replace function public.admin_parcours_mesure(p_jours integer default 30)
returns table(parcours text, etape smallint, arrivees bigint)
language plpgsql stable security definer set search_path = public, extensions as $$
begin
  if not public.cw_est_moderateur() then
    raise exception 'Accès réservé à la modération' using errcode = '42501';
  end if;
  return query
    select m.parcours, m.etape, sum(m.n)::bigint
    from public.parcours_mesure m
    where m.jour >= current_date - greatest(coalesce(p_jours, 30), 1)
    group by m.parcours, m.etape
    order by m.parcours, m.etape;
end $$;
revoke all on function public.admin_parcours_mesure(integer) from public, anon;
grant  execute on function public.admin_parcours_mesure(integer) to authenticated;

-- Pour lire le résultat vous-même dans l'éditeur SQL, sans passer par le site (30 derniers jours) :
--   select parcours, etape, sum(n) as arrivees
--   from public.parcours_mesure
--   where jour >= current_date - 30
--   group by parcours, etape order by parcours, etape;
-- Lecture : l'étape 1 donne le nombre de personnes qui ouvrent le formulaire. Chaque étape suivante donne le nombre
-- de celles qui y arrivent. La baisse entre deux étapes indique où les personnes abandonnent.
-- Limite : sans identifiant, une personne qui ferme puis rouvre le formulaire est comptée à nouveau.
