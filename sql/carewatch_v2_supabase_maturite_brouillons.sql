-- CareWatch : sauvegarde des autoévaluations de maturité en équité sur le serveur
-- À exécuter une fois dans Supabase (SQL Editor). Idempotent.
--
-- Principe
-- - Toute personne qui remplit la grille peut l'enregistrer sur le serveur sans compte.
-- - Le serveur renvoie un code de reprise (16 caractères). Seule son empreinte SHA-256 est conservée.
-- - Avec ce code, la personne reprend la grille sur n'importe quel appareil.
-- - Les brouillons sans modification depuis 12 mois sont effacés automatiquement.
-- - Aucune lecture directe de la table : uniquement par les fonctions ci-dessous.
-- - Les administrateur·rice·s lisent des statistiques agrégées (maturite_brouillons_stats).

create table if not exists public.maturite_brouillons (
  id uuid primary key default gen_random_uuid(),
  code_hash text not null unique,
  etablissement_id text,
  grille_version text,
  niveaux jsonb not null default '{}'::jsonb,
  notes jsonb not null default '{}'::jsonb,
  cree_le timestamptz not null default now(),
  modifie_le timestamptz not null default now()
);
alter table public.maturite_brouillons enable row level security;
revoke all on public.maturite_brouillons from anon, authenticated;

create or replace function public.maturite_brouillon_enregistrer(p_code text, p jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  v_niv jsonb := coalesce(p->'niveaux', '{}'::jsonb);
  v_notes jsonb := coalesce(p->'notes', '{}'::jsonb);
  v_etab text := nullif(left(coalesce(p->>'etablissement_id', ''), 80), '');
  v_ver text := left(coalesce(p->>'grille_version', ''), 10);
  v_n int;
begin
  if jsonb_typeof(v_niv) <> 'object' or jsonb_typeof(v_notes) <> 'object' then
    return jsonb_build_object('ok', false, 'erreur', 'format');
  end if;
  if length(v_niv::text) > 2000 or length(v_notes::text) > 30000 then
    return jsonb_build_object('ok', false, 'erreur', 'trop_long');
  end if;
  -- ménage : brouillons abandonnés depuis plus de 12 mois
  delete from public.maturite_brouillons where user_id is null and modifie_le < now() - interval '12 months';

  if v_code = '' then
    v_code := upper(encode(gen_random_bytes(8), 'hex'));
    insert into public.maturite_brouillons (code_hash, etablissement_id, grille_version, niveaux, notes)
    values (encode(digest(v_code, 'sha256'), 'hex'), v_etab, v_ver, v_niv, v_notes);
  else
    update public.maturite_brouillons
       set etablissement_id = v_etab, grille_version = v_ver, niveaux = v_niv, notes = v_notes, modifie_le = now()
     where code_hash = encode(digest(v_code, 'sha256'), 'hex');
    get diagnostics v_n = row_count;
    if v_n = 0 then return jsonb_build_object('ok', false, 'erreur', 'code_inconnu'); end if;
  end if;
  return jsonb_build_object('ok', true, 'code', v_code);
end $$;

create or replace function public.maturite_brouillon_lire(p_code text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_code text := upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'));
  r public.maturite_brouillons;
begin
  if length(v_code) <> 16 then return jsonb_build_object('ok', false, 'erreur', 'code_inconnu'); end if;
  select * into r from public.maturite_brouillons where code_hash = encode(digest(v_code, 'sha256'), 'hex');
  if not found then return jsonb_build_object('ok', false, 'erreur', 'code_inconnu'); end if;
  return jsonb_build_object('ok', true, 'etablissement_id', r.etablissement_id, 'grille_version', r.grille_version,
    'niveaux', r.niveaux, 'notes', r.notes, 'modifie_le', r.modifie_le);
end $$;

-- Statistiques agrégées, réservées aux administrateur·rice·s
create or replace function public.maturite_brouillons_stats()
returns jsonb language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from public.moderateurs m where m.user_id = auth.uid() and m.role = 'admin') then
    raise exception 'Réservé aux administrateur·rice·s';
  end if;
  return (
    select jsonb_build_object(
      'total', count(*),
      'avec_etablissement', count(*) filter (where etablissement_id is not null),
      'completes', count(*) filter (where (select count(*) from jsonb_object_keys(niveaux)) = 6),
      'modifies_30j', count(*) filter (where modifie_le > now() - interval '30 days'))
    from public.maturite_brouillons);
end $$;

revoke all on function public.maturite_brouillon_enregistrer(text, jsonb) from public;
revoke all on function public.maturite_brouillon_lire(text) from public;
revoke all on function public.maturite_brouillons_stats() from public;
grant execute on function public.maturite_brouillon_enregistrer(text, jsonb) to anon, authenticated;
grant execute on function public.maturite_brouillon_lire(text) to anon, authenticated;
grant execute on function public.maturite_brouillons_stats() to authenticated;

-- ---------------------------------------------------------------------------
-- Ajout du 14 déc. 2026 : sauvegarde liée au compte (administration, établissement)
-- Une grille par compte et par établissement évalué. Aucun code de reprise nécessaire.
alter table public.maturite_brouillons add column if not exists user_id uuid references auth.users(id) on delete cascade;
alter table public.maturite_brouillons alter column code_hash drop not null;
create unique index if not exists maturite_brouillons_compte on public.maturite_brouillons (user_id, coalesce(etablissement_id, ''));

create or replace function public.maturite_compte_enregistrer(p jsonb)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_niv jsonb := coalesce(p->'niveaux', '{}'::jsonb);
  v_notes jsonb := coalesce(p->'notes', '{}'::jsonb);
  v_etab text := nullif(left(coalesce(p->>'etablissement_id', ''), 80), '');
  v_ver text := left(coalesce(p->>'grille_version', ''), 10);
begin
  if v_uid is null then return jsonb_build_object('ok', false, 'erreur', 'non_connecte'); end if;
  if jsonb_typeof(v_niv) <> 'object' or jsonb_typeof(v_notes) <> 'object' then return jsonb_build_object('ok', false, 'erreur', 'format'); end if;
  if length(v_niv::text) > 2000 or length(v_notes::text) > 30000 then return jsonb_build_object('ok', false, 'erreur', 'trop_long'); end if;
  insert into public.maturite_brouillons (user_id, etablissement_id, grille_version, niveaux, notes)
  values (v_uid, v_etab, v_ver, v_niv, v_notes)
  on conflict (user_id, coalesce(etablissement_id, '')) do update
    set grille_version = excluded.grille_version, niveaux = excluded.niveaux, notes = excluded.notes, modifie_le = now();
  return jsonb_build_object('ok', true, 'modifie_le', now());
end $$;

create or replace function public.maturite_compte_lire(p_etablissement_id text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare r public.maturite_brouillons;
begin
  if auth.uid() is null then return jsonb_build_object('ok', false, 'erreur', 'non_connecte'); end if;
  select * into r from public.maturite_brouillons
   where user_id = auth.uid() and coalesce(etablissement_id, '') = coalesce(nullif(p_etablissement_id, ''), '');
  if not found then return jsonb_build_object('ok', true, 'vide', true); end if;
  return jsonb_build_object('ok', true, 'etablissement_id', r.etablissement_id, 'grille_version', r.grille_version,
    'niveaux', r.niveaux, 'notes', r.notes, 'modifie_le', r.modifie_le);
end $$;

-- le ménage des 12 mois ne touche que les brouillons à code (les grilles de compte restent tant que le compte existe)
create or replace function public.maturite_brouillon_menage() returns void language sql security definer set search_path = public as $$
  delete from public.maturite_brouillons where user_id is null and modifie_le < now() - interval '12 months';
$$;
revoke all on function public.maturite_brouillon_menage() from public, anon, authenticated;

revoke all on function public.maturite_compte_enregistrer(jsonb) from public, anon;
revoke all on function public.maturite_compte_lire(text) from public, anon;
grant execute on function public.maturite_compte_enregistrer(jsonb) to authenticated;
grant execute on function public.maturite_compte_lire(text) to authenticated;
