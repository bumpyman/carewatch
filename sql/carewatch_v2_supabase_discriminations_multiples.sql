-- =============================================================================
-- CareWatch · Discriminations multiples, 14 déc. 2026
-- Refus d'interprète, service spécialisé, motifs croisés par établissement.
-- Contient aussi carewatch_v2_supabase_interprete.sql : exécuter ce fichier suffit.
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque. Prérequis : etablissements.sql.
-- =============================================================================

alter table public.recits add column if not exists interprete text
  check (interprete is null or interprete in ('refuse_lsf', 'refuse_langue', 'non', 'sans_objet'));

alter table public.recits add column if not exists service_specialise text
  check (service_specialise is null or service_specialise in ('oui', 'non', 'ne_sait_pas'));

-- Complément d'un récit par son auteur·rice (numéro + code) : renoncement, confiance, interprète, service spécialisé, vérification pro
create or replace function public.recit_completer(p_numero text, p_code text, p jsonb)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  v_id     uuid;
  v_numero text := upper(trim(coalesce(p_numero, '')));
  v_verif  text := nullif(trim(coalesce(p->>'verification_pro', '')), '');
  v_secret text;
begin
  v_id := public.cw_verifier(p_numero, p_code);
  if v_id is null then return jsonb_build_object('ok', false, 'erreur', 'Numéro ou code incorrect'); end if;
  if p ? 'renoncement' then
    if p->>'renoncement' not in ('oui', 'non', 'ne_sait_pas') then raise exception 'Valeur de renoncement inconnue'; end if;
    update public.recits set renoncement = p->>'renoncement' where id = v_id;
  end if;
  if p ? 'interprete' then
    if p->>'interprete' not in ('refuse_lsf', 'refuse_langue', 'non', 'sans_objet') then raise exception 'Valeur inconnue pour l''interprète'; end if;
    update public.recits set interprete = p->>'interprete' where id = v_id;
  end if;
  if p ? 'specialise' then
    if p->>'specialise' not in ('oui', 'non', 'ne_sait_pas') then raise exception 'Valeur inconnue pour le service spécialisé'; end if;
    update public.recits set service_specialise = p->>'specialise' where id = v_id;
  end if;
  if p ? 'confiance' then
    if (p->>'confiance')::int not between 1 and 5 then raise exception 'Confiance entre 1 et 5'; end if;
    update public.recits set confiance = (p->>'confiance')::int where id = v_id;
  end if;
  if v_verif is not null then
    select valeur into v_secret from public.cw_config where cle = 'secret_verification';
    if v_verif !~ '^email_(institutionnel|professionnel):[a-z0-9.-]+$' then raise exception 'Vérification invalide'; end if;
    if encode(extensions.hmac((v_verif || '|' || v_numero)::bytea, v_secret::bytea, 'sha256'), 'hex') <> lower(coalesce(p->>'jeton', '')) then
      raise exception 'Jeton de vérification invalide';
    end if;
    update public.recits set verification_pro = v_verif where id = v_id;
    insert into public.recits_journal (numero, action) values (v_numero, 'verification_pro');
  end if;
  return jsonb_build_object('ok', true);
end $$;
grant execute on function public.recit_completer(text, text, jsonb) to anon, authenticated;

-- Comptes publics par établissement, dès 5 réponses à la question (récits vérifiés ou publiés)
create or replace function public.interprete_refus_publics()
returns jsonb language sql stable security definer set search_path = public, extensions as $$
  select coalesce(jsonb_object_agg(etablissement_id, jsonb_build_object(
           'repondu', repondu, 'besoin', besoin, 'refus_lsf', refus_lsf, 'refus_langue', refus_langue)), '{}'::jsonb)
  from (
    select etablissement_id,
           count(*) as repondu,
           count(*) filter (where interprete <> 'sans_objet') as besoin,
           count(*) filter (where interprete = 'refuse_lsf') as refus_lsf,
           count(*) filter (where interprete = 'refuse_langue') as refus_langue
    from public.recits
    where statut in ('verifie', 'publie') and etablissement_id is not null and interprete is not null
    group by etablissement_id
    having count(*) >= 5
  ) t;
$$;
grant execute on function public.interprete_refus_publics() to anon, authenticated;


-- Motifs croisés : par établissement et pour tout CareWatch (clé _tous), dès 5 signalements avec motif.
-- Paires de motifs affichées dès 5 signalements, 5 paires au plus. Récits vérifiés ou publiés.
create or replace function public.motifs_croises_publics()
returns jsonb language sql stable security definer set search_path = public, extensions as $$
  with base as (
    select coalesce(etablissement_id, '') as etab, motifs_percus, service_specialise
    from public.recits
    where statut in ('verifie', 'publie')
      and jsonb_typeof(motifs_percus) = 'array' and jsonb_array_length(motifs_percus) > 0
  ),
  cles as (
    select etab as cle, motifs_percus, service_specialise from base where etab <> ''
    union all
    select '_tous', motifs_percus, service_specialise from base
  ),
  tot as (
    select cle, count(*) as n,
           count(*) filter (where jsonb_array_length(motifs_percus) >= 2) as multi,
           count(*) filter (where service_specialise = 'oui') as spe_oui,
           count(*) filter (where service_specialise is not null) as spe_rep
    from cles group by cle having count(*) >= 5
  ),
  paires as (
    select c.cle, a.m as a, b.m as b, count(*) as n
    from cles c, jsonb_array_elements_text(c.motifs_percus) a(m), jsonb_array_elements_text(c.motifs_percus) b(m)
    where a.m < b.m
    group by 1, 2, 3 having count(*) >= 5
  ),
  top as (
    select cle, jsonb_agg(jsonb_build_object('a', a, 'b', b, 'n', n) order by n desc) as p
    from (select *, row_number() over (partition by cle order by n desc, a, b) as rk from paires) x
    where rk <= 5 group by cle
  )
  select coalesce(jsonb_object_agg(t.cle, jsonb_build_object(
           'n', t.n, 'multi', t.multi, 'spe_oui', t.spe_oui, 'spe_rep', t.spe_rep,
           'paires', coalesce(top.p, '[]'::jsonb))), '{}'::jsonb)
  from tot t left join top on top.cle = t.cle;
$$;
grant execute on function public.motifs_croises_publics() to anon, authenticated;

-- Contrôle
select public.motifs_croises_publics() -> '_tous' as tout_carewatch;
