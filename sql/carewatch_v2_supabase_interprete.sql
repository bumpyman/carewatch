-- =============================================================================
-- CareWatch · Refus d'interprète (langue des signes ou autre langue), 14 déc. 2026
-- Question facultative du signalement, comptée par établissement.
-- À coller dans SQL Editor puis Run. Ré-exécutable sans risque. Prérequis : etablissements.sql.
-- =============================================================================

alter table public.recits add column if not exists interprete text
  check (interprete is null or interprete in ('refuse_lsf', 'refuse_langue', 'non', 'sans_objet'));

-- Complément d'un récit par son auteur·rice (numéro + code) : renoncement, confiance, interprète, vérification pro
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

-- Contrôle
select interprete, count(*) from public.recits group by 1 order by 2 desc;
