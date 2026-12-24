{-# LANGUAGE Safe #-}

module Parun.Engine.LinkReaders where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Monoid as Monoid
import qualified Data.Set as Set
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource

-- | CR 607.1 / 607.5 / 608.2h: can `source`, live or gone, read what its own
-- effects linked to objects -- the counters they moved
-- (Filter.CounterLinkedToSource) or the permanents they put onto the
-- battlefield (Filter.EnteredWithSource)? Asked of the cards representing it,
-- its projection (CR 613.1: a copy effect, a full text, a grant), else its
-- last known characteristics and copiable values, the delayed triggers it
-- made (CR 603.7), and its abilities on the stack, which keep what they are
-- after the source changes (CR 113.7a, 607.5). Erring towards yes, the safe
-- direction.
-- data/scenarios/tetravus-copied-by-a-clone-turned-into-a-frog-in-response-still-exiles-the-tokens-it-made.json
-- proves the stack clause.
readsOwnLinks :: GameState.GameState -> ObjectId.ObjectId -> Bool
readsOwnLinks = readsOwn Mentions.readsSourceLinks

-- | CR 607.2: can `source` read the cards it exiled? readsOwnLinks' search, for
-- the pile. The scenario
-- gisa-beside-stone-of-erech-lets-the-creatures-controller-keep-it-from-her
-- proves it.
readsOwnExiles :: GameState.GameState -> ObjectId.ObjectId -> Bool
readsOwnExiles = readsOwn Mentions.readsExilePile

-- | CR 607.2a: does `source` read the cards it has ever exiled, their number
-- (Quantity.CardsExiledWithSource), the last (Filter.IsLastExiledWithSource),
-- their keywords (KeywordHolders.EverExiledWithSource) or the cards themselves
-- (EachCardInExiledPile.departed)?
-- readsOwnLinks' search, for reads a card that has left exile is still part of.
-- Parun.FragmentedSpec's departed-link case, the scenario
-- colfenor-s-urn-counts-a-card-that-has-left-exile,
-- soulflayer-keeps-the-flying-of-a-card-that-has-left-exile and
-- Parun.Engine.Production.lastExiledWith's prove it.
countsOwnExiles :: GameState.GameState -> ObjectId.ObjectId -> Bool
countsOwnExiles = readsOwn Mentions.readsExileTally

-- | countsOwnExiles of an object the link belongs to (Binding.linkHolders),
-- among `known`: whether its row outlasts the card's stay in exile.
-- soulflayer-s-copy-keeps-the-flying-of-a-card-that-has-left-exile proves a
-- copy of the spell the card paid for is asked.
linkCounted :: (ObjectId.ObjectId -> Bool) -> GameState.GameState -> ExileLink.ExileLink -> Bool
linkCounted known gs link = Foldable.any (\oid -> known oid && countsOwnExiles gs oid) (Binding.linkHolders link)

-- | Does anything `source` is, was, made or has on the stack answer `asking`?
readsOwn :: Mentions.Asking Monoid.Any -> GameState.GameState -> ObjectId.ObjectId -> Bool
readsOwn asking gs source =
  let projected = Monoid.getAny . Mentions.projectedCharacteristicsNames asking
   in Foldable.any (Monoid.getAny . Mentions.cardNames asking) (Game.cardsOfWithLastKnown source gs)
        || Foldable.or (Game.liveOrLastKnown (\_ -> projected (Projection.project source gs)) (\known -> projected (LastKnown.characteristics known) || projected (LastKnown.copiable known)) source gs)
        || Foldable.any (\entry -> DelayedTrigger.source entry == source && Monoid.getAny (Mentions.delayedTriggerNames asking entry)) (StoredEffects.delayedTriggers (GameState.stored gs))
        || Foldable.any (Monoid.getAny . stackedReads asking source gs) (Game.allStacks gs)

-- | What `oid`, if an ability on the stack whose source is `source`, answers
-- `asking`: its own text and the delayed abilities it declared.
stackedReads :: Mentions.Asking Monoid.Any -> ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId -> Monoid.Any
stackedReads asking source gs oid =
  let granted = Mentions.grantedAbilityNames asking (const mempty)
      triggered = Mentions.triggeredAbilityNames asking (const mempty) granted
   in case fmap Object.source (Game.lookupObject oid gs) of
        Just (Source.OfAbility a) | ActivatedAbilitySource.source a == source -> Mentions.activatedAbilityNames asking (const mempty) granted (ActivatedAbilitySource.ability a) <> foldMap triggered (ActivatedAbilitySource.delayed a)
        Just (Source.OfTrigger t) | TriggeredAbilitySource.source t == source -> triggered (TriggeredAbilitySource.ability t) <> foldMap triggered (TriggeredAbilitySource.delayed t)
        _ -> mempty

-- | CR 607.5: link `entrant` to the source `link` names, for
-- Filter.EnteredWithSource. Adds to the permanent's links rather than
-- replacing them, and writes nothing where the source cannot read it
-- (readsOwnLinks), so a row no reader reaches never parts two permanents
-- (Parun.Engine.Interchangeable.namedByRelation). The scenario
-- "CR 610.3 an Elf Banisher Priest returned is no candidate of its own" under
-- data/scenarios/mana-source/ proves it.
recordEntry :: EntryLink.EntryLink -> ObjectId.ObjectId -> GameState.GameState -> GameState.GameState
recordEntry link entrant gs
  | readsOwnLinks gs (EntryLink.source link) = gs {GameState.enteredWith = Map.insertWith Set.union entrant (Set.singleton link) (GameState.enteredWith gs)}
  | otherwise = gs
