-- =============================================================================
-- CareWatch · Retrait de l'autoévaluation de test « Hôpital Riviera-Chablais »
-- Remplie pour tester la grille, elle s'affichait comme une vraie autoévaluation publiée.
-- À coller dans SQL Editor puis Run.
-- =============================================================================

-- 1. Voir les autoévaluations publiées avant le retrait
select etablissement_id, stade_declare, grille_version, cree_le, modifie_le
from public.maturite_autoevaluations order by modifie_le desc;

-- 2. Retirer celle de test
delete from public.maturite_autoevaluations where etablissement_id = 'vd-riviera';

-- 3. Contrôle : la ligne vd-riviera ne doit plus apparaître
select etablissement_id, stade_declare, modifie_le from public.maturite_autoevaluations;
