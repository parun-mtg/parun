{-# LANGUAGE Safe #-}

-- CR 602.5 / 101.2 / 613.11: the continuous effects that forbid an activation,
-- printed at an object, past the layer system. The only reader of
-- Parun.Types.ActivationProhibition, the printed carrier, and of the stored
-- rows a resolution leaves behind (Parun.Types.ActiveObjectProhibition's
-- Activate).
--
-- Two places must ask, parun having no single "may this permanent act" funnel:
-- CR 117.1b's window is Parun.Engine.Activate's activatableGiven and CR
-- 605.3a's two mana windows are Parun.Engine.Cost's manaActivations. Gating
-- only the first would leave every mana ability going through.
--
-- The ability's facts (CR 605.1a's kind among them) are the caller's to state,
-- only the caller holding the ability. A row's criteria are asked of them by
-- Filter.abilityMeets.
module Parun.Engine.ActivationProhibition where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.IgnoredAbility as IgnoredAbility
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivationProhibition as ActivationProhibition
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.TextWord as TextWord

-- Every activation prohibition some permanent on the battlefield states right
-- now, each paired with its source and with CR 612.1's word swap over that
-- source's own text.
--
-- A row's criteria are not applied here. `cantActivateGiven` asks about one
-- activation window and `namedSubjects` about the whole ability, so which rows
-- survive is the reader's question.
gathered :: GameState.GameState -> [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], ActivationProhibition.ActivationProhibition)]
gathered gs =
  let -- Hoisted out of the walk as ObjectRestriction.restricted hoists
      -- them, and both unforced until some permanent actually declares a
      -- prohibition.
      anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.namedAbilityRemoval gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = fmap (\prohibition -> (source, [], prohibition)) (RuleAbilities.activationProhibitions (grantedRules source))
      fromPermanent source = case RuleAbilities.activationProhibitions (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> []
        prohibitions ->
          -- CR 305.7's basic-land subtype set, and CR 604.2 against a CR 613.1f
          -- layer-6 removal. Parun.Engine.BlockRequirement.instances argues why
          -- CR 613.6 cannot rescue a prohibition that has started to apply, and
          -- why CR 613.11 lets the CR 305.7 gate, liveAfterLayers, read the
          -- finished projection.
          --
          -- The CR 613.1f half is asked per row, by its name. A regression
          -- fence here: no card names a prohibition for removal.
          let kept = filter (\prohibition -> not (removed (ActivationProhibition.name prohibition) source)) prohibitions
           in if Projection.liveAfterLayers anySetter source gs && not (Foldable.null kept)
                then
                  -- CR 612.1's word swap over the SOURCE's own text, computed here
                  -- rather than hoisted beside anySetter, the placement
                  -- CombatRestriction.restricted argues for: readerTextChanges
                  -- folds the whole continuous-effect list, and the empty case
                  -- above already turned away every permanent that prints no
                  -- prohibition.
                  fmap (\prohibition -> (source, Projection.readerTextChanges source gs, prohibition)) kept
                else []
   in Foldable.concatMap (\source -> fromPermanent source <> fromGrant source) (Set.toList (GameState.battlefield gs))

-- CR 602.5 with CR 101.2: which of `candidates` an effect in force right now
-- says can't have an activated ability with these facts activated.
--
-- A set of ids and not a per-candidate predicate, which would re-walk the
-- battlefield per candidate.
--
-- `rows` must be `gathered gs`'s own answer, and `pcs` and `grants` the same
-- board's, which a per-ability loop takes once rather than per ability.
cantActivateGiven :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], ActivationProhibition.ActivationProhibition)] -> AbilityFacts.AbilityFacts -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
cantActivateGiven pcs grants rows facts candidates gs =
  let -- The row's criteria asked of the ability's facts (Filter.abilityMeets):
      -- Realmbreaker's Grasp's "unless they're mana abilities" leaves
      -- NonManaAbility (CR 605.1a).
      --
      -- CR 116.2d: a permanent whose controller has paid to ignore the ability
      -- stating this prohibition may have its abilities activated again
      -- (Volrath's Curse).
      fromProhibition (source, changes, prohibition) =
        if Filter.abilityMeets (ActivationProhibition.criteria prohibition) facts
          then
            filter
              (\candidate -> named pcs grants source changes prohibition candidate gs && not (IgnoredAbility.ignoredForSubject candidate source (ActivationProhibition.name prohibition) gs))
              candidates
          else []
      -- CR 611.2a / 613.11: the stored rows a resolution left behind. Every
      -- activated ability, unlike a printed row: Parun.Types.Prohibit carries
      -- no criteria. And no CR 116.2d filter: a stored row carries no name for
      -- a payment to refer to.
      storedSubjects = RestrictedCreatures.prohibited Prohibition.Activate candidates gs
   in Set.fromList (Foldable.concatMap fromProhibition rows) <> storedSubjects

-- The permanents that `source`'s ability named `name` forbids activations on
-- right now, for Parun.Engine.Ignore, which unions it with
-- Parun.Engine.CombatRestriction.namedSubjects: Volrath's Curse states both
-- carriers in one sentence under one name.
--
-- Every activated ability whatever the row's criteria: one payment lifts
-- whatever the ability states.
--
-- The ignore is not applied: CR 116.2d forbids no repeat, so the offer has to
-- stand after it has been taken.
namedSubjects :: ObjectId.ObjectId -> AbilityName.AbilityName -> GameState.GameState -> [ObjectId.ObjectId]
namedSubjects source name gs =
  let pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      candidates = Set.toList (GameState.battlefield gs)
      fromProhibition (rowSource, changes, prohibition)
        | rowSource == source,
          ActivationProhibition.name prohibition == Just name =
            filter (\candidate -> named pcs grants source changes prohibition candidate gs) candidates
        | otherwise = []
   in Foldable.concatMap fromProhibition (gathered gs)

-- CR 613.11 puts these effects after every layer, so the affected set is read
-- against the FULL projection -- the opposite of Projection.affects's callers
-- inside the layer fold, which read characteristics as of their own layer.
--
-- CR 612.1 again, on the other half of the same printed sentence: the AFFECTED
-- set is rewritten before it is asked.
named :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> ObjectId.ObjectId -> [(TextWord.TextWord, TextWord.TextWord)] -> ActivationProhibition.ActivationProhibition -> ObjectId.ObjectId -> GameState.GameState -> Bool
named pcs grants source changes prohibition candidate gs =
  let affected = ActivationProhibition.affected prohibition
   in Projection.affectsOn
        pcs
        grants
        source
        candidate
        (if Foldable.null changes then affected else Projection.rewriteAffected changes affected)
        gs

-- `prohibited` given a board the caller has already walked (cantActivateGiven).
prohibitedGiven :: Map.Map ObjectId.ObjectId ProjectedCharacteristics.ProjectedCharacteristics -> [Projection.ControlGrant] -> [(ObjectId.ObjectId, [(TextWord.TextWord, TextWord.TextWord)], ActivationProhibition.ActivationProhibition)] -> AbilityFacts.AbilityFacts -> ObjectId.ObjectId -> GameState.GameState -> Bool
prohibitedGiven pcs grants rows facts oid gs = Set.member oid (cantActivateGiven pcs grants rows facts [oid] gs)
