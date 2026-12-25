{-# LANGUAGE Safe #-}

-- CR 502.3 / 101.2 / 613.11: the continuous effects that FORBID CR 502.3's
-- untap, cap how many permanents it untaps, leave it to the active player,
-- confine it to a card type they choose, or untap a permanent in another
-- player's untap step.
-- One of the modules on the axis CR 613.11 reaches past the layer system
-- (alongside Parun.Engine.PlayerEffect, Parun.Engine.BlockRequirement,
-- Parun.Engine.AttackRequirement, Parun.Engine.CombatRestriction,
-- Parun.Engine.AttackCost and Parun.Engine.ObjectRestriction). None is a layer,
-- and no layer of Parun.Engine.Projection rewrites them.
--
-- The only reader of Parun.Types.UntapRestriction. Its caller asks for a SET OF
-- IDS and never learns which card produced it.
--
-- Every hold but one names the untap step's turn-based action and nothing else,
-- so an Effect.Untap during the turn (CR 701.26b) is untouched by it -- the
-- printed reading, not a shortcut. UntapHold.Never is the exception, asked at
-- every untap through `cantBecomeUntapped`.
--
-- The printed carrier, and the stored Untap rows beside it: the rows a
-- resolution leaves behind (Parun.Types.ActiveObjectProhibition, Wall of Stolen
-- Identity's linked trigger), unioned in so the caller never learns which road
-- a prohibition took, and beside those a stun counter an effect says can't be
-- removed (CR 122.1d). The one-shot prohibitions stored on the victim
-- (Object.doesNotUntapFor, written by Effect.DoesNotUntapNext, and
-- Object.exertedBy, written by CR 508.1g's exert payment) are not gathered here
-- and could not be: they are fields on the VICTIM rather than on anything the
-- battlefield and command-zone walk below would reach. Engine.untapAll subtracts them beside
-- this module's answer.
module Parun.Engine.UntapRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.Condition as Condition
import qualified Parun.Engine.CounterRestriction as CounterRestriction
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Engine.Vanguard as Vanguard
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.UntapHold as UntapHold
import qualified Parun.Types.UntapRestriction as UntapRestriction
import qualified Parun.Types.UntapScope as UntapScope

-- CR 502.3 with CR 101.2: each restriction in force right now over
-- `candidates`, by its `hold`, with the candidates it names:
-- UntapHold.Forbidden is what DOESN'T UNTAP (Tsabo's Web's second sentence,
-- Meekstone's whole text), UntapHold.AtMost what no more than so many of may
-- untap (Static Orb), UntapHold.Elective what its controller MAY leave tapped
-- (Amber Prison's first sentence), UntapHold.DuringOthersSteps what untaps
-- in the untap step of a player in its relation to the source's controller
-- (Seedborn Muse, Horizon Boughs), and only in such a step,
-- UntapHold.OfChosenType what untaps only if it has the card type the active player chooses (Storage Matrix), and UntapHold.Never
-- what can't become untapped at all (Blossombind). `untapRestrictions` in
-- data/cards is the
-- carrier, and this answers for every card that fills it. One entry per
-- restriction rather than a union, because a cap counts its own set (CR 101.2:
-- Static Orb and Winter Orb each hold, neither adding to the other).
--
-- Parun.Engine.ObjectRestriction.restricted's body, gate for gate, and
-- every step of its argument holds here unchanged: the same CR 305.7 and CR
-- 613.1f ability losses are asked of the SOURCE, the same CR 612.1 word swap is
-- applied to its affected set, and CR 613.11 is why the set is read against the
-- FULL projection rather than a layer-bounded one. CR 611.3a's "as long as"
-- (`while`) is asked once per restriction, as AttackRequirement's is, with the
-- same word swap. `pcs` is `gs`'s whole-board projection.
gathered :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [ObjectId.ObjectId] -> GameState.GameState -> [(UntapHold.UntapHold, Set.Set ObjectId.ObjectId)]
gathered pcs candidates gs =
  let anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- One grant walk for the whole walk, it and `pcs` both unforced until
      -- some permanent actually reaches `named`.
      grants = Projection.controlGrants gs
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
      fromGrant source = Foldable.concatMap (fromRestriction source []) (RuleAbilities.untapRestrictions (grantedRules source))
      fromPermanent source = case RuleAbilities.untapRestrictions (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> []
        restrictions ->
          if Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            then Foldable.concatMap (fromRestriction source (Projection.readerTextChanges source gs)) restrictions
            else []
      inForce source changes restriction = case UntapRestriction.while restriction of
        Nothing -> True
        Just condition ->
          Condition.holds
            (Projection.fullView gs)
            (Projection.sourceContext gs (Projection.controllerOf source gs) source)
            gs
            source
            (if Foldable.null changes then condition else Projection.rewriteCondition changes condition)
      -- CR 502.3: the step is every active player's (CR 805.4), so it is in
      -- the relation only when each of them is. "Each other player's" is then
      -- never a step its controller shares, "each opponent's" never a
      -- teammate's (CR 102.3), and "each player's" (Horizon Boughs, whose
      -- planar controller is active, CR 901.6) every step.
      othersStep source restriction = case UntapRestriction.hold restriction of
        UntapHold.DuringOthersSteps relation ->
          maybe
            True
            (\controller -> Foldable.all (PlayerRelation.holds (Game.teams gs) relation controller) (Turn.activePlayers gs))
            (Projection.controllerOf source gs)
        _ -> True
      fromRestriction source changes restriction
        | othersStep source restriction && inForce source changes restriction =
            let affected = UntapRestriction.affected restriction
             in [(UntapRestriction.hold restriction, Set.fromList (filter (named source (if Foldable.null changes then affected else Projection.rewriteAffected changes affected)) candidates))]
        | otherwise = []
      -- CR 611.2b: a stored row is in force from the moment its window opens
      -- (Expiry.begun) until Expiry's sweep drops it. Every one is a "can't":
      -- of the untap step's untap, or of every untap (Spider-Woman, Secret
      -- Agent; CR 701.26b).
      stored scope = RestrictedCreatures.prohibited (Prohibition.Untap scope) candidates gs
      -- CR 114.4: an emblem's abilities function in the command zone (Teferi,
      -- Who Slows the Sunset's). CombatRestriction.gathered's command-zone
      -- branch, gate for gate: CR 113.6p's list rather than the whole zone, and
      -- no liveness gate or CR 612.1 word swap, nothing in the pool reaching an
      -- object there.
      fromCommandZone source
        | Vanguard.functionsFromCommandZone source gs = Foldable.concatMap (fromRestriction source []) (RuleAbilities.untapRestrictions (Projection.ruleAbilitiesOf source gs))
        | otherwise = []
      -- Fear of Sleep Paralysis's rulings of 2024-09-20 with CR 122.1d: a stun
      -- counter that can't be removed is an untap that can't happen (CR 614.17b).
      -- docs/decisions/whether-a-permanent-whose-stun-counter-cant-be-removed-can-untap.md
      stunned candidate = Projection.stunCounters candidate gs > 0 && CounterRestriction.prohibited CounterAct.Remove candidate CounterKind.Stun gs
   in (UntapHold.Forbidden, stored UntapScope.UntapStep <> heldWholeStep candidates gs)
        : (UntapHold.Never, stored UntapScope.AnyUntap <> Set.fromList (filter stunned candidates))
        : Foldable.concatMap (\source -> fromPermanent source <> fromGrant source) (Set.toList (GameState.battlefield gs))
          <> Foldable.concatMap fromCommandZone (Set.toList (GameState.command gs))

-- CR 502.3 / 101.2: the `candidates` a stored row keeps from untapping in this
-- untap step whoever controls them (UntapScope.WholeUntapStep: Blinding Beam,
-- its ruling of 2013-06-07), so what holds another player's permanents back
-- from an UntapHold.DuringOthersSteps untap.
-- docs/decisions/whether-that-players-next-untap-step-holds-a-permanent-another-player-untaps-then.md
-- says which wordings those are.
heldWholeStep :: [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
heldWholeStep = RestrictedCreatures.prohibited (Prohibition.Untap UntapScope.WholeUntapStep)

-- CR 502.3 / 101.2: which of `offered` untap, given the active player's
-- `chosen` and the caps (UntapHold.AtMost) in force. Every cap holds at once
-- and none adds to another, so two Static Orbs still leave two (its ruling).
-- Two passes in `offered`'s order: what was chosen, kept
-- while every cap still allows it, which is how an answer naming too many is
-- cut back; then every offered permanent that
-- is not `elective` and that the caps still allow: CR 502.3 untaps all of a
-- player's permanents but those an effect keeps tapped, and a cap keeps tapped
-- only what exceeds it (CR 101.2). Maximal, not the largest set: Smoke's ruling
-- lets an animated land be the one creature and the one land.
settle :: [(Natural.Type.Natural, Set.Set ObjectId.ObjectId)] -> Set.Set ObjectId.ObjectId -> [ObjectId.ObjectId] -> Set.Set ObjectId.ObjectId -> Set.Set ObjectId.ObjectId
settle caps elective offered chosen =
  let fits taken oid = Foldable.all (\(n, counted) -> not (Set.member oid counted) || Natural.length (Set.intersection counted taken) < n) caps
      add taken oid = if fits taken oid then Set.insert oid taken else taken
      kept = Foldable.foldl' add Set.empty (filter (\x -> Set.member x chosen) offered)
   in Foldable.foldl' add kept (filter (\oid -> not (Set.member oid elective) && not (Set.member oid kept)) offered)

-- CR 701.26b with CR 101.2: does an effect in force say `oid` can't become
-- untapped (UntapHold.Never: Blossombind, a stored row's
-- UntapScope.AnyUntap, or a stun counter that can't be removed)? Asked by
-- Parun.Engine.Event's untap funnel, so the untap step, Effect.Untap and CR
-- 107.6's untap symbol all see it.
cantBecomeUntapped :: ObjectId.ObjectId -> GameState.GameState -> Bool
cantBecomeUntapped oid gs = Foldable.any (\(hold, named) -> hold == UntapHold.Never && Set.member oid named) (gathered (Projection.projectAll gs) [oid] gs)
