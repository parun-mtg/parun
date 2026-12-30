{-# LANGUAGE Safe #-}

-- CR 101.2 / 400.4a / 613.11: the continuous effects that FORBID an object from
-- entering the battlefield. None is a layer (CR 613.11). Each caller asks a
-- Bool about one entry and never learns which card produced it.
--
-- Parun.Engine.Event.Core.runEntry asks of the permanent as it would exist on
-- the battlefield (CR 614.17d), before and after CR 616.1's entry loop.
-- Parun.Engine.Event.Core.changeZoneWithCause, the funnel every battlefield
-- MOVE reaches, asks of the card in the zone it is leaving (Grafdigger's Cage's
-- ruling). CR 111.5's token takes no move, so Event.createTokens asks
-- separately, passing Zone.Battlefield as the origin.
module Parun.Engine.EntryRestriction where

import qualified Data.Foldable as Foldable
import qualified Data.Set as Set
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.Rewrite as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.EntryRestriction as EntryRestriction
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.Zone as Zone

-- CR 101.2 with CR 400.4a: does an effect in force right now say that `oid`,
-- entering from `origin`, CAN'T ENTER THE BATTLEFIELD (Grafdigger's Cage)?
-- Parun.Engine.ObjectRestriction.restricted's body, gate for gate; CR 613.11 is
-- why the affected set is read against the FULL projection.
--
-- `origin` is passed in rather than read off the object:
-- Parun.Engine.Event.Core.changeZoneWithCause asks after CR 616.1's replacement
-- loop has settled the event (CR 614.6), where the object is still in the zone
-- it is leaving, Event.runEntry about an object materialized on the battlefield
-- but still entering, and Event.createTokens about a token already there.
prohibited :: ObjectId.ObjectId -> Zone.Zone -> GameState.GameState -> Bool
prohibited oid origin gs =
  let anySetter = Projection.anySetsLandSubtype gs
      removed = Projection.abilityRemoval gs
      -- The object's projection and the grant walk, taken once for every
      -- source rather than once per source; both unforced until some
      -- permanent actually reaches `named`.
      view = Projection.project oid gs
      grants = Projection.controlGrants gs
      -- CR 613.11 puts these effects after every layer, so the affected set is
      -- read against the FULL projection.
      named source affected =
        Projection.affectsUnder
          grants
          source
          oid
          affected
          view
          gs
      -- CR 613.1f: what a stored grant gave the permanent, whose gates
      -- Projection.grantedRuleAbilities has asked already, with no CR 612.1
      -- word swap (CR 612.3) -- CombatRestriction.gathered's reading.
      grantedRules = Projection.grantedRuleAbilities gs
      fromGrant source = Foldable.any (fromRestriction source []) (RuleAbilities.entryRestrictions (grantedRules source))
      fromPermanent source = case RuleAbilities.entryRestrictions (Projection.ruleAbilitiesOf source gs) of
        -- Every permanent in almost every game.
        [] -> False
        restrictions ->
          Projection.liveAfterLayers anySetter source gs
            && not (removed source)
            && Foldable.any (fromRestriction source (Projection.readerTextChanges source gs)) restrictions
      -- Two of the three gates above are REGRESSION FENCES, copied from
      -- Parun.Engine.ObjectRestriction: CR 305.7's anySetter gate and the CR
      -- 612.1 rewrite below. The CR 604.2 ability-loss gate IS proven, by
      -- data/scenarios/entry-restriction's Titania's Song scenario.
      fromRestriction source changes restriction =
        let affected = EntryRestriction.affected restriction
         in Set.member origin (EntryRestriction.origins restriction)
              -- Proved by the scenario
              -- entry-restriction/cr-614-17d-worms-of-the-earth-entering-as-a-land-is-not-barred-by-itself.
              && Projection.prohibitionStands gs source affected
              && named source (if Foldable.null changes then affected else Projection.rewriteAffected changes affected)
      -- CR 611.2a: a resolution's stored row, which outlives its source (Bad
      -- Wolf Bay planeswalks away in the same resolution). Proved by
      -- data/scenarios/planechase's Bad Wolf Bay scenario.
      stored = Set.member oid (RestrictedCreatures.prohibited (Prohibition.EnterFrom origin) [oid] gs)
   in -- CR 614.17a / 614.17d: a permanent entering beside `oid` has no effect
      -- that already exists (Projection.abilitySources). Proved by the scenario
      -- entry-restriction/cr-614-17d-open-the-vaults-returns-urza-s-saga-beside-worms-of-the-earth.
      stored || Foldable.any (\source -> fromPermanent source || fromGrant source) (Projection.abilitySources gs)

-- CR 608.2d with CR 614.17d: would `oid`, put onto the battlefield under
-- `under` as it now is, be refused there before any replacement applied (CR
-- 614.17c)? The first ask of Event.runEntry's `barred`, made ahead of the move
-- for a pick of what moves; `prohibited` on the card where it is stays the
-- caller's own ask. Its own "can't" counts as it would there
-- (entry-restriction/cr-608-2d-show-and-tell-offers-worms-of-the-earth-entering-as-a-land).
-- Proved for the rest by the scenarios
-- entry-restriction/cr-608-2d-aurora-awakener-under-worms-offers-no-land-card and
-- out-of-the-tombs/cr-608-2d-out-of-the-tombs-offers-no-creature-card-that-can-t-enter.
prohibitedArrival :: Maybe PlayerId.PlayerId -> ObjectId.ObjectId -> GameState.GameState -> Bool
prohibitedArrival under oid gs = case Game.lookupObject oid gs of
  Nothing -> False
  Just obj -> prohibited oid (Object.zone obj) (Game.amidEntry Nothing (Scratch.enteringBeside (GameState.scratch gs)) oid (Game.arrivingUnder under oid gs))
