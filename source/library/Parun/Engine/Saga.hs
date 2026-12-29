{-# LANGUAGE Safe #-}

-- | CR 715, Saga cards: the chapter ability (CR 715.2), the lore counter a Saga
-- enters with (CR 715.3a), the turn-based action that advances it (CR 505.4 /
-- 703.4f / 715.3c) and the state-based action that sacrifices it (CR 704.5s /
-- 715.4).
--
-- Casing on Subtype.Saga is casing on the RULEBOOK. Nothing here asks which
-- EFFECT a chapter ability carries, only which NUMBER its chapter symbol
-- prints.
--
-- Imports no Parun.Engine.Projection, deliberately:
-- Projection.intrinsicReplacementsOf reads `entryReplacementsOf` below, so it
-- would be a cycle.
--
-- READ AHEAD (CR 702.155 / 715.3b) is in two halves that must be read together:
-- `entryReplacementsOf` mints CR 715.3b's rewrite instead of CR 715.3a's, and
-- `chapterTriggers` narrows CR 715.2b's "at least N" for the turn the Saga
-- entered.
--
-- BEDTIME STORY, a playtest keyword no CR rule names, is read here too:
-- `entryReplacementsOf` mints no CR 715.3a row for it, and `loreStepOf` moves
-- its Saga's CR 715.3c counter to the end step.
module Parun.Engine.Saga where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Game as Game
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.CountersPlaced as CountersPlaced
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EntryR as EntryR
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 715.2b's threshold crossing: did a count going from `before` to `after`
-- pass chapter `n`? "At least N", not "exactly N": two lore counters from
-- nothing fire I and II together.
--
-- Shared with Parun.Engine.Event.Delayed.matchesTrigger, which the SBA below
-- has to agree with exactly: a drift would sacrifice a Saga with an ability
-- still waiting to go on the stack (CR 704.5s).
crossed :: Natural.Natural -> Natural.Natural -> Natural.Natural -> Bool
crossed before after n = before < n && n <= after

-- | CR 702.155a: is this permanent's chapter triggering restricted right now?
-- It has read ahead, and this is the turn it entered on. MEMBERSHIP of the
-- keyword and not a count (CR 702.155c).
--
-- "The turn it entered" is read off the turn's event log (CR 608.2i); a Saga
-- that flickered is a new object (CR 400.7), so only its own entry matches.
readAheadRestricted :: PC.ProjectedCharacteristics -> GameState.GameState -> ObjectId.ObjectId -> Bool
readAheadRestricted pc gs oid =
  Map.member Keyword.ReadAhead (PC.keywords pc)
    && Game.enteredThisTurn oid gs

-- | CR 715.2b narrowed by CR 702.155a: does a chapter ability numbered `n`
-- trigger off a placement taking its Saga's lore counters from `before` to
-- `after`? Under `restricted` (`readAheadRestricted`) "at least N" becomes
-- "exactly N", so a Saga entering on chapter II skips chapter I.
--
-- ONE function for the trigger matcher and for `awaitingChapter` below, for
-- `crossed`'s reason: CR 704.5s would otherwise sacrifice a Saga entering on
-- its final chapter before that chapter reached the stack.
--
-- `after == n` is asked BEFORE `restricted`, so a caller passing an expensive
-- projection pays for it only where the two readings differ.
chapterTriggers :: Bool -> Natural.Natural -> Natural.Natural -> Natural.Natural -> Bool
chapterTriggers restricted before after n = crossed before after n && (after == n || not restricted)

-- | CR 715.2 / 715.2a: is this a chapter ability, and if so which chapter?
--
-- The whole of what the rules core knows about one. CR 715.2 calls a chapter
-- symbol a keyword ability representing a triggered ability, and CR 715.2b
-- spells that triggered ability out -- so a chapter ability is not a separate
-- kind of card data here, it is an ordinary entry in `triggeredAbilities` whose
-- condition is the one rule 715.2b writes. CR 715.2c's shorthand for two
-- chapters needs no representation at all: that rule says the shorthand MEANS
-- two abilities, so a card prints two entries sharing one modal.
chapterOf :: TriggeredAbility.TriggeredAbility card ability -> Maybe Natural.Natural
chapterOf ability = case TriggeredAbility.condition ability of
  TriggerCondition.CountersChange (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Lore)) (CounterMotion.Put _) CounterHolder.Self (Just n) _ _ _) -> Just n
  _ -> Nothing

-- | CR 715.2a: the chapter numbers a permanent's abilities print. Reads the
-- PROJECTED abilities (CR 613.1f), so a Saga an effect has stripped of its
-- abilities has no chapters. Not gated on the Saga subtype, which each caller
-- applies where its own rule states it.
chaptersOf :: PC.ProjectedCharacteristics -> [Natural.Natural]
chaptersOf = Maybe.mapMaybe chapterOf . PC.triggeredAbilities

-- | CR 715.2d: "A Saga's final chapter number is the greatest value among chapter
-- abilities it has. If a Saga somehow has no chapter abilities, its final chapter
-- number is 0."
--
-- The same 0 CR 107.2 gives Parun.Engine.Count's Aggregation.Greatest over an
-- empty set, stated here for this one maximum.
finalChapterOf :: PC.ProjectedCharacteristics -> Natural.Natural
finalChapterOf pc = case chaptersOf pc of
  [] -> 0
  ns -> Foldable.maximum ns

-- | CR 205.3h / 715.1: is this permanent a Saga?
isSaga :: PC.ProjectedCharacteristics -> Bool
isSaga = Set.member Subtype.Saga . PC.subtypes

-- | CR 715.3c / 505.4 / 704.5s: "a Saga ... with one or more chapter
-- abilities".
--
-- The SUBTYPE alone, though CR 505.4 and CR 703.4f say "Saga ENCHANTMENT": an
-- effect that takes the enchantment type away strips Saga with it (CR 205.1a,
-- Parun.Engine.Subtype.correlatedCardTypes), so the two cannot differ.
tracksLore :: PC.ProjectedCharacteristics -> Bool
tracksLore pc = isSaga pc && not (Foldable.null (chaptersOf pc))

-- | CR 715.3a: a Saga without read ahead enters with a lore counter. A
-- replacement effect (CR 614.1c), minted by
-- Parun.Engine.Projection.intrinsicReplacementsOf so the counters join the ones
-- the Saga is entering with and Doubling Season gives it two (CR 614.16).
--
-- Keyed on the SUBTYPE and NOT on `tracksLore`: CR 715.3a says "each Saga",
-- with no word of chapter abilities. But it is an intrinsic ABILITY, so a CR
-- 613.1f wipe takes it (PC.lostAbilities): a Saga stripped as it enters gets no
-- lore counter. The scenario
-- saga/cr-613-1f-history-of-benalia-under-opalescence-and-humility-enters-with-no-lore
-- proves it.
--
-- CR 715.3b's arm is the OTHER branch, never a second row: minting both would
-- enter the Saga with `1 + chosen` lore counters.
--
-- CR 702.155b's TWO sentences are ONE EntryRewrite.ReadAhead row: two rows
-- modifying one entry compete for a CR 616.1e order chosen by the applying
-- player, so the counters could be placed before the number was chosen.
entryReplacementsOf :: PC.ProjectedCharacteristics -> [ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card))]
entryReplacementsOf pc
  | not (isSaga pc) || Set.member AbilityKind.NonManaAbility (PC.lostAbilities pc) = []
  -- CR 614.1c on both branches: the entering object is the ability's own source.
  | Map.member Keyword.ReadAhead (PC.keywords pc) = [ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource EntryRewrite.ReadAhead)]
  -- Bedtime story's "Don't put a lore counter on this Saga as it enters".
  | Map.member Keyword.BedtimeStory (PC.keywords pc) = []
  | otherwise = [ReplacementEffect.EntryR (EntryR.MkEntryR Filter.IsSource (EntryRewrite.WithCounters (WithCounters.one CounterKind.Lore (Quantity.Literal 1))))]

-- | The lore counters on a permanent (CR 715.3). Zero for an object the game does
-- not hold, which is the same answer Parun.Engine.Projection.loyaltyOn gives for
-- rule 306.5c's reading.
loreOn :: ObjectId.ObjectId -> GameState.GameState -> Natural.Natural
loreOn oid gs = case Game.lookupObject oid gs of
  Nothing -> 0
  Just obj -> Map.findWithDefault 0 CounterKind.Lore (Object.counters obj)

-- | When CR 715.3c's turn-based action reaches this Saga: as its controller's
-- precombat main phase begins, or under bedtime story as their end step begins
-- (docs/decisions/bedtime-storys-lore-counter-is-a-turn-based-action.md).
loreStepOf :: PC.ProjectedCharacteristics -> Phase.Phase
loreStepOf pc
  | Map.member Keyword.BedtimeStory (PC.keywords pc) = Phase.Ending EndingStep.EndStep
  | otherwise = Phase.PrecombatMain

-- | CR 505.4 / 703.4f / 715.3c: the Sagas a player puts a lore counter on as
-- `phase` begins, those whose `loreStepOf` it is. Pure; Parun.Engine.Engine
-- performs it.
--
-- Ascending, so the placements and any transcript are deterministic; the
-- counters go on as one action, and the controller orders the chapter abilities
-- they fire (CR 603.3b).
advancing :: Phase.Phase -> (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> PlayerId.PlayerId -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> [ObjectId.ObjectId]
advancing phase controllerOf pid pcs gs =
  let mine oid = case Map.lookup oid pcs of
        Nothing -> False
        Just pc -> tracksLore pc && loreStepOf pc == phase && controllerOf oid == Just pid
   in filter mine (Set.toAscList (GameState.battlefield gs))

-- | CR 704.5s's exemption: is this permanent "the source of a chapter ability
-- that has triggered but not yet left the stack"?
--
-- TWO halves, because the rule says "triggered" and not "is on the stack":
-- Parun.Engine.Engine.performSettle runs the CR 704.5 pass BEFORE
-- placePendingTriggers, so a Saga reaching its final chapter through CR 715.3c
-- meets this check with its last chapter ability still in the unscanned event
-- log.
--
-- The stack half compares OBJECT IDS, so a Saga that flickered is not the
-- source of the old one's ability (CR 400.7).
--
-- The unscanned events arrive as an ARGUMENT, because Parun.Engine.Event.Core
-- owns TurnRegisters.scannedThrough and this module sits below it.
awaitingChapter :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [GameEvent.GameEvent] -> GameState.GameState -> ObjectId.ObjectId -> Bool
awaitingChapter pcs events gs oid =
  let chapters = foldMap chaptersOf (Map.lookup oid pcs)
      -- On the stack: an ability object whose source is this permanent and
      -- whose condition is a chapter symbol. The `chapterOf` conjunct is CR
      -- 704.5s's own word, and a regression fence: only a Saga with some other
      -- triggered ability (CR 715.1a's Saga creature) would tell it apart.
      onStack sid = case fmap Object.source (Game.lookupObject sid gs) of
        Just (Source.OfTrigger triggered) -> TriggeredAbilitySource.source triggered == oid && Maybe.isJust (chapterOf (TriggeredAbilitySource.ability triggered))
        _ -> False
      -- Triggered but not yet placed: an unscanned CR 122.6 placement on this
      -- permanent that crossed one of its chapters, through the trigger
      -- matcher's own `chapterTriggers`, so a chapter read ahead stopped from
      -- triggering must not exempt the Saga.
      --
      -- The `restricted` half is a REGRESSION FENCE: a read-ahead Saga reaches
      -- CR 704.5s's threshold only at the chapter it chose, which the equality
      -- admits anyway.
      restricted = Foldable.any (\pc -> readAheadRestricted pc gs oid) (Map.lookup oid pcs)
      pending event = case event of
        GameEvent.CountersPut (CountersPlaced.MkCountersPlaced _ target CounterKind.Lore before after _) ->
          target == oid && Foldable.any (chapterTriggers restricted before after) chapters
        _ -> False
   in Foldable.any onStack (Game.allStacks gs) || Foldable.any pending events

-- | CR 704.5s / 715.4: the Sagas whose controllers sacrifice them, paired with
-- the sacrificing player, ascending. Pure, taking the pre-pass projection so
-- Parun.Engine.Sba can judge it against the same board as every other CR 704.5
-- clause (CR 704.3).
sacrificing :: (ObjectId.ObjectId -> Maybe PlayerId.PlayerId) -> Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> [GameEvent.GameEvent] -> GameState.GameState -> [(PlayerId.PlayerId, ObjectId.ObjectId)]
sacrificing controllerOf pcs events gs =
  let done oid = case Map.lookup oid pcs of
        Nothing -> Nothing
        Just pc
          | tracksLore pc,
            loreOn oid gs >= finalChapterOf pc,
            not (awaitingChapter pcs events gs oid) ->
              fmap (\pid -> (pid, oid)) (controllerOf oid)
          | otherwise -> Nothing
   in Maybe.mapMaybe done (Set.toAscList (GameState.battlefield gs))
