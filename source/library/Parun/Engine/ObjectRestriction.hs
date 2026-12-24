{-# LANGUAGE Safe #-}

-- CR 101.2 / 613.11: the continuous effects that FORBID a permanent one game
-- action -- a sacrifice (CR 701.21a), being turned face up (CR 708), phasing
-- in (CR 702.26c), transforming (CR 701.27a), gaining a designation (CR
-- 701.60a), being regenerated (CR 701.19c) or another player gaining control
-- of it (CR 613.1b).
-- One of the modules on the axis CR 613.11 reaches past the layer system
-- (alongside Parun.Engine.PlayerEffect, Parun.Engine.BlockRequirement,
-- Parun.Engine.AttackRequirement, Parun.Engine.CombatRestriction and
-- Parun.Engine.AttackCost). None is a layer, and no layer of
-- Parun.Engine.Projection rewrites them.
--
-- The only reader of Parun.Types.ObjectRestriction. Every caller asks for a
-- SET OF IDS -- or for one id's answer -- and never learns which card produced
-- it.
--
-- WHERE THE ANSWER IS ASKED is two kinds of place per action, and both are
-- needed. For a sacrifice, CR 101.2 makes the "can't" beat the "can", so a
-- prohibited permanent must
-- neither be OFFERED as a sacrifice (Parun.Engine.Replacement.sacrificeCandidates,
-- which is what CR 118.3's payability count and every sacrifice prompt read)
-- nor be sacrificed by an instruction that named it without asking
-- (Parun.Engine.Event.Core.sacrificeIn, the CR 701.21 funnel). Gating only the first
-- would leave every targeted sacrifice in the pool going through. For turning
-- face up, likewise: CR 116.2b's special action must not be offered
-- (Parun.Engine.FaceDown.canTurnFaceUp) and an effect must not turn the
-- permanent over (Parun.Engine.Event.Core.turnFaceUpByEffect). Gaining a designation
-- has one test, Parun.Engine.Resolve.Common.mayGainDesignation, which the
-- Effect.Designate arm, its "may" and the choice of what to mark all read.
-- Transforming is never
-- offered either; Parun.Engine.Event.Status.restrictsTransform gates every
-- instruction, and Parun.Engine.Daytime.dueToTurn the CR 702.145c/f sweep.
-- Regeneration is a replacement, not an offer, so its one place is the
-- destruction funnel's Parun.Engine.Event.Damage.strengthen, beside the
-- stored Prohibition.Regenerate. A control change is never offered as such:
-- its places are the three that install one, Resolve.Common.controllable
-- (installControl's narrowing and its "may"), Resolve.Common.exchangeSides
-- and the GainControl cost's pool
-- (Parun.Engine.Cost.controllablePoolGiven), through `uncontrollable`, and
-- layer 2's outcome (Projection.View.controllerOfGiven), through
-- `barredGainers` as Parun.Engine.Event.Record.sampleControl stores it.
module Parun.Engine.ObjectRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectRestriction as ObjectRestriction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RestrictedAction as RestrictedAction
import qualified Parun.Types.RuleAbilities as RuleAbilities

-- CR 101.2: which of `candidates` an effect in force right now says can't
-- undergo `action` -- Garland, Royal Kidnapper's "can't be sacrificed", Unable
-- to Scream's "can't be turned face up", Airtight Alibi's "can't become
-- suspected", Bound by Moonsilver's "can't ... transform".
--
-- A set of ids and not a per-candidate predicate, for the reason
-- Parun.Engine.CombatRestriction.restricted gives: a caller narrowing a whole
-- battlefield asks this once and tests against the answer, where a predicate
-- would re-walk the battlefield per candidate.
restricted :: RestrictedAction.RestrictedAction -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
restricted action candidates gs = Set.fromList (fmap fst (restrictedWhere (\_ printed -> if printed == action then Just () else Nothing) candidates gs))

-- CR 101.2 / 701.21a: which of `candidates` can't be sacrificed, by a printed
-- prohibition or one a resolution stored (Call for Aid). Every sacrifice gate
-- asks this rather than `restricted`. No player is a parameter, since only a
-- permanent's controller can sacrifice it: a row stopping one player covers what
-- that player controls.
unsacrificeable :: [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
unsacrificeable candidates gs = Set.union (RestrictedCreatures.prohibited Prohibition.Sacrifice candidates gs) (restricted RestrictedAction.Sacrifice candidates gs)

-- The same question about one permanent, `prohibited`'s shape.
cantBeSacrificed :: ObjectId.ObjectId -> GameState.GameState -> Bool
cantBeSacrificed oid gs = Set.member oid (unsacrificeable [oid] gs)

-- CR 613.1b with CR 101.2: which of `candidates` `gainer` can't gain control of
-- -- Guardian Beast's "other players can't gain control of them".
uncontrollable :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
uncontrollable gainer candidates gs = Map.keysSet (Map.filter (Set.member gainer) (barredGainers candidates gs))

-- The players each of `candidates` bars from gaining control of it, those still
-- in the game in the printed relation to the prohibition's controller, its CR
-- 109.5 "you". One walk for every player, which is what
-- Parun.Engine.Event.Record.sampleControl asks at every sample. The
-- guardian-beast scenarios under data/scenarios prove it.
barredGainers :: [ObjectId.ObjectId] -> GameState.GameState -> Map.Map ObjectId.ObjectId (Set.Set PlayerId.PlayerId)
barredGainers candidates gs =
  let bars you printed = case (printed, you) of
        (RestrictedAction.GainControl relation, Just y) -> Just (Set.fromList (filter (PlayerRelation.holds (Game.teams gs) relation y) (Game.stillPlaying gs)))
        _ -> Nothing
   in Map.fromListWith Set.union (restrictedWhere bars candidates gs)

-- The walk every question shares: `bars` is asked of each printed action with
-- the prohibition's controller, and what it answers is paired with each
-- candidate the prohibition names.
restrictedWhere :: (Maybe PlayerId.PlayerId -> RestrictedAction.RestrictedAction -> Maybe a) -> [ObjectId.ObjectId] -> GameState.GameState -> [(ObjectId.ObjectId, a)]
restrictedWhere bars candidates live =
  let -- CR 614.17a: with what left in the event an entry under way is in. Proved
      -- by the scenario
      -- sacrifice-restriction/cr-614-17a-goblin-welder-sacrificing-assault-suit-lets-caprichrome-devour-nothing-it-equipped.
      gs = Game.entryBoard live
      -- Hoisted out of the walk as AttackRequirement.instances hoists them, and
      -- both unforced until some permanent actually declares a prohibition.
      anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- One whole-board projection and one grant walk for the whole walk, both
      -- unforced until some permanent actually reaches `named`.
      pcs = Projection.projectAll gs
      grants = Projection.controlGrants gs
      -- CR 613.11 puts these effects after every layer, so the affected set is
      -- read against the FULL projection -- the opposite of Projection.affects's
      -- callers inside the layer fold, which read characteristics as of their
      -- own layer.
      named source affected candidate =
        Projection.affectsOn
          pcs
          grants
          source
          candidate
          affected
          gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      inForce source = maybe True (Condition.holds (Projection.fullView gs) (Projection.sourceContext gs (Projection.controllerOf source gs) source) gs source)
      fromGrant source = Foldable.concatMap (fromRestriction source []) (RuleAbilities.objectRestrictions (grantedRules source))
      fromPermanent source = case RuleAbilities.objectRestrictions (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> []
        restrictions ->
          -- The same two ability losses AttackRequirement.instances asks
          -- about: CR 305.7's basic-land subtype set, and CR 604.2 against a
          -- CR 613.1f layer-6 removal. Why CR 613.6 cannot rescue a
          -- restriction that has started to apply is argued in
          -- BlockRequirement.instances, as is why CR 613.11 also lets the CR
          -- 305.7 gate, liveAfterLayers, read the finished projection.
          if Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            then
              -- CR 612.1's word swap over the SOURCE's own text, computed here
              -- rather than hoisted beside anySetter, the placement
              -- CombatRestriction.restricted argues for: readerTextChanges
              -- folds the whole continuous-effect list, and the empty case
              -- above already turned away every permanent that prints no
              -- prohibition.
              Foldable.concatMap (fromRestriction source (Projection.readerTextChanges source gs)) restrictions
            else []
      fromRestriction source changes restriction = case bars (Projection.controllerOf source gs) (ObjectRestriction.action restriction) of
        Nothing -> []
        Just answer
          -- CR 611.3a: an "as long as" is asked live, AttackCost.inForce's
          -- reading, with the restricting permanent as source and "you".
          | not (inForce source (ObjectRestriction.while restriction)) -> []
          | otherwise ->
              let affected = ObjectRestriction.affected restriction
               in fmap (\x -> (x, answer)) (filter (named source (if Foldable.null changes then affected else Projection.rewriteAffected changes affected)) candidates)
   in -- CR 614.17a / 614.12a: an as-enters sacrifice is chosen before anything
      -- entering with it is there to forbid it. Proved by the scenario
      -- counter-restriction/cr-614-17d-garland-returned-beside-mycoloth-lets-it-devour-a-stolen-creature.
      Foldable.concatMap (\source -> fromPermanent source <> fromGrant source) (Projection.establishedSources gs)

-- The same question about ONE permanent, for the callers that hold a victim
-- rather than a candidate list: both roads that turn a permanent face up, the
-- transform and regeneration gates, and the designate arm. The sacrifice ones,
-- the CR 701.21 funnel among them, ask `cantBeSacrificed`.
--
-- Not a cheaper computation, just a narrower one -- the walk above is over the
-- battlefield either way, and the candidate list it filters is the singleton.
prohibited :: RestrictedAction.RestrictedAction -> ObjectId.ObjectId -> GameState.GameState -> Bool
prohibited action oid gs = Set.member oid (restricted action [oid] gs)
