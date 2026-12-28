{-# LANGUAGE Safe #-}

-- | CR 733.3: a fragmented loop, where each player involved takes an
-- independent action and the game returns to a state it was in before. The
-- active player, or the first involved player in turn order from them, must
-- then make a different game choice -- at the priority grain CR 733.1 names,
-- a different action -- so the loop does not continue.
--
-- Not a choice made for anyone: the rule narrows the named player's menu, and
-- CR 733.5 keeps Pass on it.
--
-- UNDER-DETECTION is the safe direction throughout. A state this module fails
-- to recognise as a repeat leaves the menu as it was, so every approximation
-- here errs towards seeing no loop.
module Parun.Engine.Fragmented where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Word as Word
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Binding as Binding
import qualified Parun.Engine.Count as Count
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.LinkReaders as LinkReaders
import qualified Parun.Engine.MoveDuration as MoveDuration
import qualified Parun.Engine.Planechase as Planechase
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Word64 as Word64
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Chosen as Chosen
import qualified Parun.Types.Completion as Completion
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterLink as CounterLink
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.Fingerprint as Fingerprint
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.History as History
import qualified Parun.Types.HistoryRead as HistoryRead
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KnownPrintings as KnownPrintings
import qualified Parun.Types.LastKnown as LastKnown
import qualified Parun.Types.LifeDirection as LifeDirection
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.ModeSelection as ModeSelection
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectChoices as ObjectChoices
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.RoomIndex as RoomIndex
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.Source as Source
import qualified Parun.Types.StateDigest as StateDigest
import qualified Parun.Types.StickerPlacement as StickerPlacement
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TextBox as TextBox
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Text.Read as Read

-- | The game state as CR 733.3 compares it: the whole record, by its derived
-- Show, less the fields below, with every object id and timestamp renumbered
-- by rank. A RECORD UPDATE rather than a field list, so a field added later is
-- compared by default and can only ever prevent a detection --
-- Parun.Engine.Interchangeable.objects' posture, whole-Object Eq less the
-- timestamp.
--
-- Renumbered because a zone change makes a new object (CR 400.7) that no card
-- or player can tell from the old one but by what the history says of it, and a
-- stamp is read only for its order (CR 613.7). By rank, so every map and set
-- keyed by either keeps its order, and the renaming is the identity on two
-- states that hold the same ids. A rank is relative to what the state holds, so
-- a loop is caught only from the lap whose new objects rank as the last lap's
-- did -- an under-detection.
-- docs/decisions/when-a-re-created-object-is-the-same-game-state.md.
--
-- Dropped as bookkeeping no card reads: GameState.bookkeeping whole -- the id,
-- timestamp, printing and event group supplies, the grow-only printing
-- interning and Oracle caches, CR 104.4b's tallies, CR 733.3's own
-- `repeatPicks`, which a RepeatIf's runs compare digests to fill, CR 734.1's
-- `undone`, which only a client reads, and CR 603.12's `fellShort`; CR 104.4b's
-- `loopInvolvement`; and the scan state keyed off the log (`scannedThrough`,
-- `damageScannedThrough`, `stackedIn`, a delayed entry's `armedIn`, a player
-- row's `began`, read against the activations below alone) with
-- GameState.snapshots whole. Its
-- `lastKnown` and `stackArchive` are keyed by ids that have left (CR 400.7), so
-- only the entries of the ids the rest of
-- the state holds are compared.
--
-- Dropped as a cost, not a difference: History.pastTurns, which only the turn
-- handoff writes, so two states of one turn hold the same list.
--
-- Dropped as history a card CAN read: `events` and `activationsThisTurn`.
-- Compared, no state could recur, since every action appends to both; so they
-- ride along uncompared, and `lapIsRead` asks whether anything in the game
-- reads what the loop appended to them.
--
-- Trimmed to what its sources read: `counteredWith`, each link compared only
-- where its source can read it (CR 607.1, LinkReaders.readsOwnLinks). A Grim
-- Poppet's lap beside a Cyclopean Tomb still recurs; the Tomb's own does not.
-- `enteredWith` needs no reader trim: LinkReaders.recordEntry writes no row
-- its source cannot read as it writes it.
--
-- Trimmed to the ids the rest of the state holds, as `lastKnown` is (CR
-- 400.7): the rows of `movedUntil` (CR 610.3), `exiledWith`, `enteredWith`
-- and `counteredWith`, keyed by the moved or linked object; of `notes`
-- and `notedThisTurn` (CR 607.1, 607.2e), `notedCards` (CR 707.14) and `namedCopyChoices` (CR 707.13),
-- keyed by the noting source; of `haunting` (CR 702.55b), `encoded` (CR
-- 702.99b) and `exilePiles` (CR 406.4), keyed by the card in exile; and the
-- stored rows fixed to TheseObjects (CR 611.2c), each kept while it names one
-- such id. None of them applies to a departed object, but for an `exiledWith`
-- row whose source counts it (LinkReaders.countsOwnExiles), kept while the
-- state holds the source, and what reads one -- a
-- dies trigger, an ability on the stack -- holds its id. The Animate Dead
-- loop scenario in data/scenarios/fragmented proves the entry and fixed rows,
-- and Parun.FragmentedSpec's departed-link and departed-note cases the others.
digest :: GameState.GameState -> StateDigest.StateDigest
digest gs =
  let (effects, objects, reacquire) = canonicalStamps gs
      unlinked =
        gs
          { GameState.turn = untallied (GameState.turn gs),
            -- CR 807.4b: each parked Grand Melee turn's the same way, so a
            -- lap on one stack reads as one while another turn runs too.
            GameState.parkedTurns = fmap untallied (GameState.parkedTurns gs),
            GameState.counteredWith = Map.filter (not . Set.null) (fmap (Set.map (\link -> link {CounterLink.acquisition = reacquire (CounterLink.acquisition link)}) . Set.filter (LinkReaders.readsOwnLinks gs . CounterLink.source)) (GameState.counteredWith gs)),
            -- Only a countdown shield's key is read, and its row, compared here, shrinks as it grows.
            GameState.damagePreventedBy = Map.empty,
            GameState.loopInvolvement = Map.empty,
            -- Written only at the turn handoff, and the digest keeps turnNumber.
            GameState.history = (GameState.history gs) {History.pastTurns = Seq.empty},
            GameState.bookkeeping = Game.blankBookkeeping,
            GameState.snapshots = Game.blankSnapshots,
            GameState.cardsPlayed = Map.empty,
            -- Canonical rather than dropped, so CR 733.3's own example recurs,
            -- and a loop that moves a counter back.
            GameState.stored = (GameState.stored gs) {StoredEffects.continuousEffects = effects, StoredEffects.delayedTriggers = fmap (\entry -> entry {DelayedTrigger.armedIn = EventGroup.first}) (StoredEffects.delayedTriggers (GameState.stored gs)), StoredEffects.playerEffects = fmap (\row -> row {ActivePlayerEffect.began = EventGroup.first}) (StoredEffects.playerEffects (GameState.stored gs))},
            GameState.objects = objects,
            GameState.exiledWith = fmap (\link -> link {ExileLink.acquisition = reacquire (ExileLink.acquisition link)}) (GameState.exiledWith gs),
            GameState.enteredWith = fmap (Set.map (\link -> link {EntryLink.acquisition = reacquire (EntryLink.acquisition link)})) (GameState.enteredWith gs),
            GameState.movedUntil = fmap (\watch -> watch {ReturnWatch.link = (ReturnWatch.link watch) {EntryLink.acquisition = reacquire (EntryLink.acquisition (ReturnWatch.link watch))}}) (GameState.movedUntil gs),
            -- Canonical rather than dropped: a payment leaves an empty pool
            -- behind where there was no entry, and no card tells the two apart.
            GameState.manaPool = Map.filter (not . Foldable.null . Mana.unwrap) (GameState.manaPool gs)
          }
      fixedTo row = case ContinuousEffect.affected row of
        Affected.TheseObjects oids -> Just oids
        _ -> Nothing
      unkeyed = without blankRendered (show unlinked {GameState.turn = unnoted (GameState.turn unlinked), GameState.parkedTurns = fmap unnoted (GameState.parkedTurns unlinked), GameState.movedUntil = Map.empty, GameState.exiledWith = Map.empty, GameState.enteredWith = Map.empty, GameState.counteredWith = Map.empty, GameState.notes = Map.empty, GameState.notedCards = Map.empty, GameState.namedCopyChoices = Map.empty, GameState.haunting = Map.empty, GameState.encoded = Map.empty, GameState.exilePiles = Map.empty, GameState.stored = (GameState.stored unlinked) {StoredEffects.continuousEffects = filter (Maybe.isNothing . fixedTo) effects}})
      unnoted registers = registers {TurnRegisters.notedThisTurn = Map.empty}
      linked = rankedIds unkeyed
      watched = Map.restrictKeys (GameState.movedUntil unlinked) linked
      -- A departed card's row stays where its source counts it (CR 607.2a).
      exiled = Map.filterWithKey (\oid link -> Set.member oid linked || (not (Set.disjoint (Binding.linkHolders link) linked) && LinkReaders.countsOwnExiles gs (ExileLink.source link))) (GameState.exiledWith unlinked)
      entered = Map.restrictKeys (GameState.enteredWith unlinked) linked
      countered = Map.restrictKeys (GameState.counteredWith unlinked) linked
      noted = Map.restrictKeys (fmap (Map.mapKeys reacquire) (GameState.notes unlinked)) linked
      notedNumbers = Map.restrictKeys (fmap (Set.map (Bifunctor.first reacquire)) (Turn.keyedThisTurn Set.union TurnRegisters.notedThisTurn unlinked)) linked
      notedCards = Map.restrictKeys (GameState.notedCards unlinked) linked
      named = Map.restrictKeys (fmap (Map.mapKeys reacquire) (GameState.namedCopyChoices unlinked)) linked
      haunts = Map.restrictKeys (GameState.haunting unlinked) linked
      encodings = Map.restrictKeys (GameState.encoded unlinked) linked
      piles = Map.restrictKeys (GameState.exilePiles unlinked) linked
      live row = maybe True (not . Set.disjoint linked) (fixedTo row)
      shown = unkeyed <> show (filter (Maybe.isJust . fixedTo) (filter live effects), watched, exiled, entered, countered) <> show (noted, notedNumbers, notedCards, named, haunts, encodings, piles)
      held = rankedIds shown
      -- What the log says of each held id, as the readers keyed by one ask it
      -- (`readers`), so a renamed id is the same object only where the
      -- history answers for it as for the one it renames. This turn's
      -- arrivals: an earlier turn's are read only by a FromAnywhere ref,
      -- whose printing reads HistoryRead.Moves (`readers`), so a lap that
      -- moves anything is read, and one that moves nothing holds no earlier
      -- turn's departed id it did not hold before.
      told oid = (Game.arrivalsOf WhichTurn.ThisTurn oid gs, Maybe.isJust (Game.entryGroup oid gs), Maybe.isJust (Game.departedIn oid gs), Count.revealedInPlace gs oid, Count.revealedArriving gs oid, Count.wasMilled gs oid, Count.wasSurveilled gs oid)
      departed = show (fmap (\known -> known {LastKnown.perpetual = []}) (Map.restrictKeys (Snapshots.lastKnown (GameState.snapshots gs)) held), Map.restrictKeys (Snapshots.stackArchive (GameState.snapshots gs)) held, Map.restrictKeys (GameState.cardsPlayed gs) held, fmap told (Set.toAscList held))
      rendered = shown <> departed
      ids = ranked objectIdTag rendered
      logs registers = (TurnRegisters.events registers, TurnRegisters.activationsThisTurn registers)
   in StateDigest.MkStateDigest
        { StateDigest.cheap =
            ( ( TurnRegisters.priority (GameState.turn unlinked),
                TurnRegisters.passed (GameState.turn unlinked),
                Foldable.length (TurnRegisters.stack (GameState.turn unlinked)),
                TurnRegisters.phase (GameState.turn unlinked)
              ),
              -- Off `gs`, as the renaming keeps every key and is dear to force.
              ( Map.size (GameState.objects gs),
                Foldable.length (GameState.battlefield unlinked),
                GameState.manaPool unlinked,
                fmap Foldable.length (GameState.hand unlinked)
              )
            ),
          StateDigest.fingerprint = fingerprint unlinked {GameState.objects = GameState.objects gs},
          StateDigest.canonical = renumber ids (ranked timestampTag rendered) rendered,
          StateDigest.objectRanks = ids,
          StateDigest.events = TurnRegisters.events (GameState.turn gs),
          StateDigest.activations = TurnRegisters.activationsThisTurn (GameState.turn gs),
          StateDigest.parkedLogs = fmap logs (GameState.parkedTurns gs)
        }

-- | A hash of the fields of `unlinked`, a state as `digest` leaves it before
-- the id-keyed trims, that its `canonical` renders with no object id or
-- timestamp in them, so two states it renders alike hash alike. Objects are
-- the state's own, reading nothing `canonicalStamps` rewrites, and are
-- summed, not folded, so their order -- which a renaming (CR 400.7) changes --
-- is not read; a sum rather than an xor, which would cancel two alike.
-- Partial: a field left out costs a comparison its render, never a detection.
-- Parun.FragmentedSpec's Animate Dead case and data/scenarios/fragmented's
-- Blinking Spirit ones prove a
-- renaming leaves it equal, and its Islands case that alike objects do not
-- cancel.
fingerprint :: GameState.GameState -> Fingerprint.Fingerprint
fingerprint unlinked =
  let natural = Natural.toWord64Saturating
      int = natural . Int.toNaturalSaturating
      ordered :: [Word.Word64] -> Word.Word64
      ordered = Foldable.foldl' Word64.combine 0
      object obj =
        Word64.mix
          ( ordered
              [ natural (PlayerId.unwrap (Object.owner obj)),
                source (Object.source obj),
                maybe 0 (Word64.mix . natural . RoomIndex.unwrap) (Object.ventureRoom obj),
                int (fromEnum (Object.zone obj)),
                int (fromEnum (Object.tapped obj)),
                natural (Object.damage obj),
                natural (Foldable.sum (Object.counters obj)),
                int (Map.size (Object.counters obj)),
                int (fromEnum (Object.flipped obj))
              ]
          )
      printed :: Word.Word64 -> PrintingId.PrintingId -> Word.Word64
      printed tag printing = Word64.combine tag (natural (PrintingId.unwrap printing))
      -- Which kind of object, and which printing where it names one by id
      -- alone; an ability's source, which names an object, is left out.
      source from = case from of
        Source.OfCard printing -> printed 1 printing
        Source.OfMeld _ -> 2
        Source.OfMerge _ -> 3
        Source.OfToken printing -> printed 4 printing
        Source.OfAbility _ -> 5
        Source.OfTrigger _ -> 6
        Source.OfEmblem printing -> printed 7 printing
        Source.OfSpellCopy printing -> printed 8 printing
        Source.OfCardCopy printing -> printed 9 printing
        Source.OfInherentTrigger _ -> 10
      player p = ordered [natural (Integer.toNaturalSaturating (Player.life p)), natural (Integer.toNaturalSaturating (negate (Player.life p))), natural (Foldable.sum (Player.counters p))]
      sizes :: Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId) -> Word.Word64
      sizes = Map.foldl' (\h oids -> Word64.combine h (int (Foldable.length oids))) 0
   in Fingerprint.MkFingerprint
        ( ordered
            [ Map.foldl' (\h obj -> h + object obj) 0 (GameState.objects unlinked),
              Map.foldl' (\h p -> Word64.combine h (player p)) 0 (GameState.players unlinked),
              sizes (GameState.library unlinked),
              sizes (GameState.graveyard unlinked),
              int (Set.size (GameState.exile unlinked)),
              int (Set.size (GameState.command unlinked))
            ]
        )

-- | The blank Bookkeeping the digest puts in place of the state's, as the
-- derived Show writes it. Cut from the rendering, so its zero id and
-- timestamp supplies rank with no object 0, which a recurrence may hold
-- re-created under a later id (CR 400.7). Parun.FragmentedSpec's first-object
-- case proves it.
blankRendered :: String
blankRendered = show Game.blankBookkeeping

-- | `rendered` less the first occurrence of `needle`.
without :: String -> String -> String
without needle rendered = case List.stripPrefix needle rendered of
  Just rest -> rest
  Nothing -> case rendered of
    [] -> []
    c : rest -> c : without needle rest

-- | A turn's registers less what the digest drops: its logs and their
-- watermarks, which `lapIsRead` asks after instead, and the trail of the loop
-- doing the comparing.
untallied :: TurnRegisters.TurnRegisters -> TurnRegisters.TurnRegisters
untallied registers =
  registers
    { TurnRegisters.events = Seq.empty,
      TurnRegisters.activationsThisTurn = Seq.empty,
      TurnRegisters.scannedThrough = 0,
      TurnRegisters.damageScannedThrough = 0,
      TurnRegisters.stackedIn = Map.empty,
      -- CR 807.5b: groups of `events`, so dropped with them.
      TurnRegisters.stackCaused = Set.empty,
      -- One value for a whole turn, and the digest keeps turnNumber.
      TurnRegisters.asTurnBegan = Nothing,
      TurnRegisters.loopTrail = LoopTrail.empty
    }

-- How the derived Show renders an object id and a timestamp, up to the
-- number.
objectIdTag :: String
objectIdTag = "MkObjectId {unwrap = "

timestampTag :: String
timestampTag = "MkTimestamp {unwrap = "

-- The object ids `rendered` shows. Each was rendered from an id, so each fits.
rankedIds :: String -> Set.Set ObjectId.ObjectId
rankedIds = Set.fromList . fmap ObjectId.MkObjectId . Maybe.mapMaybe Natural.toWord64 . Map.keys . ranked objectIdTag

-- Each number `tag` precedes in `rendered`, by its rank among them.
ranked :: String -> String -> Map.Map Natural.Natural Int
ranked tag rendered = Map.fromDistinctAscList (zip (Set.toAscList (Set.fromList (tagged tag rendered))) [0 ..])

-- Every number `tag` precedes in `rendered`.
tagged :: String -> String -> [Natural.Natural]
tagged tag rendered = case rendered of
  [] -> []
  _ : rest -> case List.stripPrefix tag rendered of
    Just after ->
      let (digits, more) = span Char.isDigit after
       in maybe id (:) (Read.readMaybe digits) (tagged tag more)
    Nothing -> tagged tag rest

-- | `rendered` with each object id and timestamp written as its rank in `ids`
-- and `stamps`, and one neither ranks marked as raw, so it matches no rank.
renumber :: Map.Map Natural.Natural Int -> Map.Map Natural.Natural Int -> String -> String
renumber ids stamps rendered =
  let number ranks after =
        let (digits, more) = span Char.isDigit after
            written = case Read.readMaybe digits >>= (\x -> Map.lookup x ranks) of
              Just rank -> show rank
              Nothing -> '?' : digits
         in written <> renumber ids stamps more
   in case rendered of
        [] -> []
        c : rest -> case (List.stripPrefix objectIdTag rendered, List.stripPrefix timestampTag rendered) of
          (Just after, _) -> objectIdTag <> number ids after
          (_, Just after) -> timestampTag <> number stamps after
          _ -> c : renumber ids stamps rest

-- | A game choice made in the state `here` digests, as CR 733.3 compares it:
-- its object ids renumbered as `here`'s are (`digest`). So the same choice of a
-- re-created object, made in a recurrence of `here`, is the same choice.
choiceKey :: (Show choice) => StateDigest.StateDigest -> choice -> String
choiceKey here = renumber (StateDigest.objectRanks here) Map.empty . show

-- | CR 733.3 over the stamps an action leaves behind -- the stored continuous
-- effects (CR 611.2a) and the counters' (CR 613.7c) -- as the game can tell
-- them apart. A row is dropped where a later one from the same source, over
-- the same fixed set (CR 611.2c) and ending with it, `erases` it, which leaves
-- nothing it did standing (CR 613.7); a counter stamp, where the object has no
-- counters of its kind, which leaves it inert. The rest stamped after every
-- other stamp CR 613.7 orders them against (`layeredStamps`) are then
-- restamped in order from just above the latest of those, since only their
-- order is ever read (`digest` drops Bookkeeping.nextTimestamp).
--
-- data/scenarios/fragmented's Mist Dragon scenarios prove both halves for the
-- rows, its Arcanum Wings one the floor, and its Grim Poppet ones both for the
-- counters. Also answers the restamping of an acquisition, for the links
-- keyed by one (GameState.exiledWith, GameState.enteredWith).
canonicalStamps :: GameState.GameState -> ([ContinuousEffect.ContinuousEffect Card.Card], Map.Map ObjectId.ObjectId Object.Object, Acquisition.Acquisition -> Acquisition.Acquisition)
canonicalStamps gs =
  let -- When a perpetual effect began is read only by what a client remembers
      -- of a hand (Parun.Engine.PlayerView.knownHand), so no card reads it.
      rows = fmap Expiry.undated (StoredEffects.continuousEffects (GameState.stored gs))
      live obj = obj {Object.counterTimestamps = Map.filterWithKey (\kind _ -> Map.findWithDefault 0 kind (Object.counters obj) > 0) (Object.counterTimestamps obj)}
      objects = fmap live (GameState.objects gs)
      erased row = Foldable.any (supersedes row) rows
      supersedes row later =
        ContinuousEffect.timestamp later > ContinuousEffect.timestamp row
          && ContinuousEffect.source later == ContinuousEffect.source row
          && ContinuousEffect.affected later == ContinuousEffect.affected row
          && ContinuousEffect.expiry later == ContinuousEffect.expiry row
          && erases (ContinuousEffect.modification later) (ContinuousEffect.modification row)
      kept = filter (not . erased) rows
      floor_ = Foldable.maximum (Timestamp.MkTimestamp 0 : layeredStamps gs)
      -- CR 607.5's no-duration copy stamps (Object.acquisition) move too; a
      -- stored copy row's stamp is under the floor, so a stored result or a
      -- choice keyed by one is left as it stands. A REGRESSION FENCE: no test
      -- loops a no-duration copy.
      copiedAt obj = case Object.acquisition obj of
        Acquisition.Copied ts -> [ts]
        Acquisition.Lent _ -> []
        Acquisition.Own -> []
      movable = fmap ContinuousEffect.timestamp kept <> foldMap (Map.elems . Object.counterTimestamps) objects <> foldMap copiedAt objects
      above = Set.fromList (filter (> floor_) movable)
      reacquire acquisition = case acquisition of
        Acquisition.Copied ts -> Acquisition.Copied (restamp ts)
        Acquisition.Lent _ -> acquisition
        Acquisition.Own -> Acquisition.Own
      rekey :: Chosen.Chosen a -> ObjectChoices.ObjectChoices -> ObjectChoices.ObjectChoices
      rekey field = Game.overChoicesIn field (Map.mapKeys reacquire)
      restamp ts = case Set.lookupIndex ts above of
        Just rank -> Timestamp.MkTimestamp (Timestamp.unwrap floor_ + 1 + Int.toNaturalSaturating rank)
        Nothing -> ts
      -- CR 612.5: a regression fence, as copiedAt is.
      reboxed box = box {TextBox.acquisition = reacquire (TextBox.acquisition box)}
   in ( fmap (\row -> row {ContinuousEffect.timestamp = restamp (ContinuousEffect.timestamp row), ContinuousEffect.textBoxes = fmap (fmap reboxed) (ContinuousEffect.textBoxes row)}) kept,
        fmap (\obj -> obj {Object.counterTimestamps = fmap restamp (Object.counterTimestamps obj), Object.acquisition = reacquire (Object.acquisition obj), Object.storedResults = Map.mapKeysWith (Map.unionWith (+)) reacquire (Object.storedResults obj), Object.chosen = Game.everyChoice rekey (Object.chosen obj)}) objects,
        reacquire
      )

-- | Does `later`, applied after `earlier` to the same objects, leave nothing
-- `earlier` did? A keyword removal (CR 613.1f) erases an earlier removal of
-- keywords it `takes` all of, and an earlier grant of one it takes: a
-- protection grant is rebaked (Parun.Engine.Keyword.grantedBy), so a removal of
-- one keyword erases only a grant of one carrying no payload to rebake (a
-- familyless one, or trample), where a family removal takes whatever the rebake
-- made of it. A grant erases nothing, two grants of
-- a keyword counting twice (Parun.Engine.Projection.applyModification). An
-- all-abilities removal erases every earlier row `wiped` names.
--
-- A later identical type SET erases nothing: under Opalescence the earlier
-- one is what its grant depends on (CR 613.8a), so dropping it reorders the
-- grant (data/scenarios/projection's second Soul Sculptor activation).
--
-- data/scenarios/fragmented's Mist Dragon scenarios prove a removal of one keyword
-- erasing a removal and a grant of it, its Shadowspear case a family removal
-- erasing another, and its Synthetic Hushing Adept case an all-abilities
-- removal erasing another. A family removal erasing a removal of one keyword
-- or a grant, the family guard, and an all-abilities removal erasing any
-- other row, are a regression fence: no test loops them.
erases :: Modification.Modification ability -> Modification.Modification ability -> Bool
erases later earlier = case (later, earlier) of
  -- One narrowed to a kind (Blood Sun) erases nothing: an earlier row may
  -- write a mana ability it leaves.
  (Modification.LoseAllAbilities Nothing, _) -> wiped earlier
  (Modification.LoseAllAbilities (Just _), _) -> False
  (_, Modification.LoseKeyword keyword) -> takes later keyword
  (Modification.LoseKeywordFamily g, Modification.LoseKeywordFamily f) -> g == f
  (Modification.LoseKeyword lost, Modification.GainKeyword keyword) -> lost == keyword && Foldable.all (== KeywordFamily.Trample) (Keyword.familyOf keyword)
  (_, Modification.GainKeyword keyword) -> takes later keyword
  _ -> False

-- | Is all of what this layer-6 row writes emptied by a later all-abilities
-- removal (Parun.Engine.Projection.applyModification's LoseAllAbilities arm)?
-- Every removal, and a grant whose list that arm empties. Not a quoted
-- ability's grant, whose kind this cannot see, and not CR 702.184c's station
-- toughness, which that arm leaves standing.
wiped :: Modification.Modification ability -> Bool
wiped m = case m of
  Modification.LoseAllAbilities _ -> True
  Modification.LoseNamedAbility _ -> True
  Modification.LoseKeyword _ -> True
  Modification.LoseKeywordFamily _ -> True
  Modification.LoseEnchant _ -> True
  Modification.GainKeyword _ -> True
  Modification.GainKeywordAtManaCost _ -> True
  Modification.GainEnchant _ -> True
  Modification.GainCastingPermission _ -> True
  _ -> False

-- | Does `removal` take `keyword` away (CR 613.1f)? A removal of one keyword
-- takes what Parun.Engine.Keyword.leftAfterLosing leaves nothing of, a family
-- removal every keyword of the family (CR 702.11e, 702.14a); anything else,
-- none.
takes :: Modification.Modification ability -> Keyword.Type.Keyword -> Bool
takes removal keyword = case removal of
  Modification.LoseKeyword lost -> Maybe.isNothing (Keyword.leftAfterLosing lost keyword)
  Modification.LoseKeywordFamily f -> Keyword.familyOf keyword == Just f
  _ -> False

-- Every stamp CR 613.7 orders a stored continuous effect or a counter
-- against, bar those two kinds themselves: each object's own (CR 613.7a,
-- 613.7d), its stickers' (613.7k) and the moments it was turned over or became
-- a world, and each stored copy effect's.
layeredStamps :: GameState.GameState -> [Timestamp.Timestamp]
layeredStamps gs =
  Foldable.concatMap
    ( \obj ->
        Object.timestamp obj
          : fmap StickerPlacement.timestamp (Foldable.toList (Object.stickers obj))
            <> Maybe.maybeToList (Object.turnedOverAt obj)
            <> Maybe.maybeToList (Object.worldSince obj)
    )
    (Map.elems (GameState.objects gs))
    <> fmap ActiveCopy.timestamp (StoredEffects.copyEffects (GameState.stored gs))

-- | CR 733.3's example makes "nothing in the game cares how many times an
-- ability has been activated" the precondition: does anything in the game
-- read the history appended between `there`, a state the loop passed through,
-- and `gs`, the same state again? Asked of what was appended rather than of
-- the whole history, so a reader of events the loop never writes -- Khabál
-- Ghoul's deaths -- leaves the loop detectable. History that is not an
-- extension of `there`'s counts as read. Every running Grand Melee turn's
-- log is asked (CR 807.4b), each a turn's own.
lapIsRead :: StateDigest.StateDigest -> GameState.GameState -> Bool
lapIsRead there gs =
  let lap (events, activations) registers = (,) <$> appended events (TurnRegisters.events registers) <*> appended activations (TurnRegisters.activationsThisTurn registers)
      appended :: (Eq a) => Seq.Seq a -> Seq.Seq a -> Maybe (Seq.Seq a)
      appended before after =
        let (prefix, rest) = Seq.splitAt (Seq.length before) after
         in if prefix == before then Just rest else Nothing
   in case sequenceA (lap (StateDigest.events there, StateDigest.activations there) (GameState.turn gs) : Map.elems (Map.intersectionWith lap (StateDigest.parkedLogs there) (GameState.parkedTurns gs))) of
        Just laps
          | Map.keysSet (StateDigest.parkedLogs there) == Map.keysSet (GameState.parkedTurns gs) ->
              let events = foldMap fst laps
                  activations = foldMap snd laps
                  wrote reading = case reading of
                    HistoryRead.Activations -> not (Seq.null activations)
                    _ -> Foldable.any (records reading . LoggedEvent.event) events
               in Foldable.any wrote (readers gs)
        _ -> True

-- | Every reader of the history in the game, as what it reads. Every
-- printing, in every zone and outside the game, through Bookkeeping.printings,
-- which interns them all, as Parun.Engine.Interchangeable.Mentions classifies
-- it; a token or copy spec nests inside its creator's face.
--
-- Read sites needing no classification: the readers of the CURRENT action's
-- own events (Parun.Engine.Resolve.Effect, Parun.Engine.Cost's reversal and mana
-- triggers, the trigger scan, the CR 704.5h watermark); readers keyed by an
-- id (Parun.Engine.Game.arrivalsOf, entryGroup,
-- Parun.Engine.Count.revealedInPlace, revealedArriving, wasMilled,
-- wasSurveilled, Parun.Engine.Game.departedIn), whose answers `digest` compares, or
-- that mints a new one (Parun.Engine.Event.Reveal.forgetShown); and
-- Parun.Engine.PlayerView's witnessed log, which no rule reads.
-- Parun.Engine.Engine.beginTurnOf's fold of the casts, damage and attacks
-- feeds readers classified here, and CR 732.2a's day and night, the rules'
-- own reader of the casts.
readers :: GameState.GameState -> Set.Set HistoryRead.HistoryRead
readers gs =
  -- The rules' own readers: Parun.Engine.Planechase.rollCost (CR 901.9),
  -- Parun.Engine.Speed's once-each-turn trigger (CR 702.179d), minted for any
  -- player with a speed and limited off the AbilityTriggered log, and
  -- Parun.Engine.Daytime's untap-step check of the casts (CR 732.2a), once it
  -- is day or night.
  Set.fromList
    ( ( do
          Monad.guard (Planechase.isPlanechase gs)
          [HistoryRead.PlanarRolls]
      )
        <> ( do
               Monad.guard (Foldable.any (Maybe.isJust . Player.speed) (GameState.players gs))
               [HistoryRead.Triggers]
           )
        <> (Monad.guard (Maybe.isJust (GameState.daytime gs)) *> [HistoryRead.Casts])
    )
    <> foldMap (Mentions.cardNames historyReads . Printing.card) (KnownPrintings.byId (Bookkeeping.printings (GameState.bookkeeping gs)))

-- The history question, asked of every leaf.
historyReads :: Mentions.Asking (Set.Set HistoryRead.HistoryRead)
historyReads =
  Mentions.MkAsking
    { Mentions.names = const Set.empty,
      Mentions.context = Set.empty,
      Mentions.slotRead = const Set.empty,
      Mentions.keyed = Set.empty,
      Mentions.history = Set.singleton,
      Mentions.prevention = Set.empty,
      Mentions.sourceLinks = Set.empty,
      Mentions.exilePile = Set.empty,
      Mentions.exileTally = Set.empty,
      Mentions.defending = Set.empty,
      Mentions.host = Set.empty,
      Mentions.aimed = const Set.empty,
      Mentions.status = Set.empty,
      Mentions.ownStatus = Set.empty,
      Mentions.melded = id
    }

-- | Does this logged event record part of what `reading` reads? Through the read
-- site's own projection wherever it has one. TurnRegisters.activationsThisTurn
-- records the activations that read reads, mana abilities included, so
-- GameEvent.AbilityActivated does not.
records :: HistoryRead.HistoryRead -> GameEvent.GameEvent -> Bool
records reading event = case reading of
  HistoryRead.Activations -> False
  HistoryRead.Attacks -> attackerDeclared event
  HistoryRead.Acts acts -> actedAmong acts event
  HistoryRead.Blockers -> blocked event
  HistoryRead.Blocks -> Maybe.isJust (Game.blockedAttacker event)
  HistoryRead.BlockPairs -> becameBlocking event
  HistoryRead.Casts -> Maybe.isJust (Game.castOf event)
  HistoryRead.CoinFlips -> coinFlipped event
  HistoryRead.Convokes -> convoked event
  HistoryRead.CounterMoves -> countersMoved event
  HistoryRead.Counterings -> spellOrAbilityCountered event
  HistoryRead.Crimes -> Maybe.isJust (Game.criminal event)
  HistoryRead.Damage -> dealtDamage event
  HistoryRead.Deaths -> Maybe.isJust (Game.diedChange event)
  HistoryRead.Discards -> Maybe.isJust (Game.discardOf event)
  HistoryRead.Enlists -> enlisted event
  HistoryRead.Entries -> Maybe.isJust (Game.enteredBattlefieldChange event)
  HistoryRead.Expenditures -> expended event
  HistoryRead.Instructions acts -> Maybe.isJust (Game.instructedAmong acts event)
  HistoryRead.LandPlays -> landPlayed event
  HistoryRead.LifeGains -> Maybe.isJust (Game.lifeChangeOf LifeDirection.Gained event)
  HistoryRead.LifeLosses -> Maybe.isJust (Game.lifeChangeOf LifeDirection.Lost event)
  HistoryRead.LoyaltyActivations -> loyaltyActivated event
  HistoryRead.MonarchChanges -> becameMonarch event
  HistoryRead.Mills -> milled event
  HistoryRead.Moves -> moved event
  HistoryRead.PlanarRolls -> planarDieRolled event
  HistoryRead.Planeswalks -> MoveDuration.isPlaneswalk event
  HistoryRead.Regenerations -> Maybe.isJust (Game.regeneratedOf event)
  HistoryRead.Resolutions -> Maybe.isJust (Game.abilityResolved event)
  HistoryRead.Sacrifices -> sacrificed event
  HistoryRead.PairedActs PairedAction.Crew -> crewed event
  HistoryRead.PairedActs PairedAction.Exploit -> exploited event
  HistoryRead.PermanentActs action -> permanentActed action event
  HistoryRead.TapsToPay -> tappedToPay event
  HistoryRead.StepBegins -> stepBegan event
  HistoryRead.Targetings -> becameTarget event
  HistoryRead.Taps -> Maybe.isJust (Game.tappedOf event)
  HistoryRead.TapsForMana -> Maybe.isJust (Game.tappedForManaOf event)
  HistoryRead.Triggers -> abilityTriggered event

-- The zone changes, and a player leaving the game: what a Scope.InHistory
-- fold can answer for, bar the casts.
moved :: GameEvent.GameEvent -> Bool
moved event = case event of
  GameEvent.Moved {} -> True
  GameEvent.CardArrived {} -> True
  GameEvent.LeftTheGame {} -> True
  _ -> False

expended :: GameEvent.GameEvent -> Bool
expended event = case event of
  GameEvent.Expended {} -> True
  _ -> False

landPlayed :: GameEvent.GameEvent -> Bool
landPlayed event = case event of
  GameEvent.LandPlayed {} -> True
  _ -> False

becameMonarch :: GameEvent.GameEvent -> Bool
becameMonarch event = case event of
  GameEvent.BecameMonarch {} -> True
  _ -> False

attackerDeclared :: GameEvent.GameEvent -> Bool
attackerDeclared event = case event of
  GameEvent.AttackerDeclared {} -> True
  _ -> False

blocked :: GameEvent.GameEvent -> Bool
blocked event = case event of
  GameEvent.BlocksDeclared {} -> True
  _ -> False

becameBlocking :: GameEvent.GameEvent -> Bool
becameBlocking event = case event of
  GameEvent.BecameBlocking {} -> True
  _ -> False

dealtDamage :: GameEvent.GameEvent -> Bool
dealtDamage event = case event of
  GameEvent.DamageDealt {} -> True
  _ -> False

actedAmong :: Set.Set PlayerAction.PlayerAction -> GameEvent.GameEvent -> Bool
actedAmong acts event = Foldable.any (\acted -> Set.member (PlayerActed.action acted) acts) (Game.actOf event)

permanentActed :: PermanentAction.PermanentAction -> GameEvent.GameEvent -> Bool
permanentActed action event = fmap fst (Game.permanentActOf event) == Just action

countersMoved :: GameEvent.GameEvent -> Bool
countersMoved event = case event of
  GameEvent.CountersPut {} -> True
  GameEvent.PlayerCountersPut {} -> True
  GameEvent.PlayerCountersRemoved {} -> True
  GameEvent.CountersRemoved {} -> True
  _ -> False

milled :: GameEvent.GameEvent -> Bool
milled event = case event of
  GameEvent.Milled {} -> True
  _ -> False

-- A creature crewing a vehicle, and a vehicle becoming crewed.
becameTarget :: GameEvent.GameEvent -> Bool
becameTarget event = case event of
  GameEvent.BecameTarget {} -> True
  _ -> False

crewed :: GameEvent.GameEvent -> Bool
crewed event = case event of
  GameEvent.Crewed {} -> True
  GameEvent.BecameCrewed {} -> True
  _ -> False

-- No test observes it: a loop would have to exploit each time round.
exploited :: GameEvent.GameEvent -> Bool
exploited event = case event of
  GameEvent.Exploited {} -> True
  _ -> False

-- No test observes it: only a loop spanning combat phases enlists (CR 508.1g).
enlisted :: GameEvent.GameEvent -> Bool
enlisted event = case event of
  GameEvent.Enlisted {} -> True
  _ -> False

convoked :: GameEvent.GameEvent -> Bool
convoked event = case event of
  GameEvent.Convoked {} -> True
  _ -> False

spellOrAbilityCountered :: GameEvent.GameEvent -> Bool
spellOrAbilityCountered event = case event of
  GameEvent.SpellCountered {} -> True
  GameEvent.AbilityCountered {} -> True
  _ -> False

sacrificed :: GameEvent.GameEvent -> Bool
sacrificed event = case event of
  GameEvent.PermanentSacrificed {} -> True
  _ -> False

tappedToPay :: GameEvent.GameEvent -> Bool
tappedToPay event = case event of
  GameEvent.TappedToPay {} -> True
  _ -> False

loyaltyActivated :: GameEvent.GameEvent -> Bool
loyaltyActivated event = case event of
  GameEvent.AbilityActivated a -> AbilityFacts.loyalty (AbilityWasActivated.facts a) == LoyaltyKind.LoyaltyAbility
  _ -> False

stepBegan :: GameEvent.GameEvent -> Bool
stepBegan event = case event of
  GameEvent.StepBegan {} -> True
  _ -> False

abilityTriggered :: GameEvent.GameEvent -> Bool
abilityTriggered event = case event of
  GameEvent.AbilityTriggered {} -> True
  _ -> False

coinFlipped :: GameEvent.GameEvent -> Bool
coinFlipped event = case event of
  GameEvent.CoinFlipped {} -> True
  _ -> False

planarDieRolled :: GameEvent.GameEvent -> Bool
planarDieRolled event = case event of
  GameEvent.PlanarDieRolled {} -> True
  _ -> False

-- | CR 733.3: the game choices `pid`, asked at `gs` (digested as `here`), may
-- not make, so a fragmented loop does not continue: the actions refused
-- outright, and the activations and casts refused as completed with, each
-- as `choiceKey` and `completionKey` write it. Both empty unless
-- `here` repeats a state this loop has seen, nothing in the game reads the
-- history the loop appended since (`lapIsRead`), and `pid` is the player the
-- rule names.
--
-- "Involved in the loop" is the players who took a non-Pass action (CR 733.1,
-- 733.5) since the state FIRST occurred: a shorter loop nested inside a longer
-- one through the same state (a no-op lap by one player) must not hide the
-- longer one's players. Forbidden is every choice `pid` made at ANY prior
-- occurrence, not only the last, each having led back here: CR 733.3's "so the
-- loop does not continue" refuses A, B, A, B too. A `choiceless` action is
-- refused as a whole, by CR 733.3's example ("anything other than activating
-- that creature's ability again"), and an activation, a mana ability's among
-- them (CR 605.3a), or a cast, as it was completed -- announced and paid -- so
-- aiming it elsewhere (CR 601.2c) or paying it another way (CR 601.2g/h) is
-- still a choice to make. A choice made later in the lap -- as the object
-- resolves (CR 608.2d), or for a trigger it causes -- is a game choice of its
-- own, and leaves this one as it was. Pass never is (CR 733.5). Parun.FragmentedSpec's
-- control case is the board where the nesting happens; data/scenarios/fragmented's
-- Grim Poppet scenario is the announcement, its Freed from the Real ones the
-- payment and the mana ability, its Fatestitcher one a choice at resolution,
-- and its Blinking Spirit ones a cast of a re-created object (CR 400.7).
-- docs/decisions/what-a-fragmented-loop-forbids-and-who-is-involved.md.
forbidden :: StateDigest.StateDigest -> GameState.GameState -> PlayerId.PlayerId -> LoopTrail.LoopTrail -> (Set.Set String, Set.Set (String, (Maybe String, StateDigest.StateDigest)))
forbidden here gs pid loopTrail =
  case Map.findWithDefault [] here (LoopTrail.seen loopTrail) of
    [] -> (Set.empty, Set.empty)
    occurrences ->
      let choices = LoopTrail.choices loopTrail
          firstSeen = Foldable.minimum occurrences
          acted (_, _, action, _) = action /= Action.Pass
          involved = Set.fromList (fmap (\(_, who, _, _) -> who) (filter acted (Foldable.toList (Seq.drop firstSeen choices))))
          named = Foldable.find (\x -> Set.member x involved) (Game.turnOrderFrom (TurnRegisters.activePlayer (GameState.turn gs)) gs)
          made = fmap (\(there, _, action, completed) -> (there, action, completed)) (filter (\(_, who, _, _) -> who == pid) (Maybe.mapMaybe (\x -> Seq.lookup x choices) occurrences))
          taken =
            Set.fromList
              (fmap (\(there, action, _) -> choiceKey there action) (filter (\(_, action, _) -> choiceless action) made))
          completedWith =
            Set.fromList
              ( do
                  (there, action, Just completion) <- made
                  pure (choiceKey there action, completionKey there completion)
              )
          unread = case Seq.lookup firstSeen choices of
            Just (there, _, _, _) -> not (lapIsRead there gs)
            Nothing -> False
       in if named == Just pid && unread then (taken, completedWith) else (Set.empty, Set.empty)

-- | What an activation or a cast made in the state `here` digests was
-- completed with, as CR 733.3 compares it: the announcement renumbered as
-- `here`'s ids are (`choiceKey`), and the payment, digested already.
completionKey :: StateDigest.StateDigest -> Completion.Completion -> (Maybe String, StateDigest.StateDigest)
completionKey here completion = (fmap (choiceKey here) (Completion.announcement completion), Completion.paid completion)

-- | Is `action` the whole of the game choice (CR 733.1), so refusing it
-- refuses only the choice that continued the loop? An activation with no
-- target, a single mode, no X and no cost but nothing to pay; never Pass (CR
-- 733.5). Refused from the menu, where an activation with more to announce or
-- pay is refused by how it was completed instead (`forbidden`).
choiceless :: Action.Action -> Bool
choiceless action = case action of
  Action.Activate _ ability ->
    let modal = ActivatedAbility.modal ability
        cost = ActivatedAbility.cost ability
     in Foldable.all (Map.null . Mode.targetSlots) (Modal.modes modal)
          && Seq.length (Modal.modes modal) == 1
          && Modal.selection modal == ModeSelection.ChooseExactly 1
          && Foldable.null (ActivatedAbility.maximumX ability)
          && maybe True (Foldable.null . ManaCost.unwrap) (Cost.mana cost)
          && Foldable.null (Cost.components cost)
          && Foldable.null (ActivatedAbility.costChoices ability)
  _ -> False

-- | CR 601.2g/h: a payment as the game choice it completes, read off the
-- state `gs` it left -- the mana abilities activated, the mana spent, the
-- objects each component took -- digested, less `paidFor`, the ability object
-- it paid for, whose id is new every lap. The same choices leave the same
-- state; different ones leaving it too are indistinguishable. A difference only
-- the history shows is one `lapIsRead` finds no reader of.
paid :: Maybe ObjectId.ObjectId -> GameState.GameState -> StateDigest.StateDigest
paid paidFor gs = case paidFor of
  Nothing -> digest gs
  Just oid ->
    digest
      gs
        { GameState.objects = Map.delete oid (GameState.objects gs),
          GameState.turn =
            (GameState.turn gs)
              { TurnRegisters.stack = filter (/= oid) (TurnRegisters.stack (GameState.turn gs))
              }
        }

-- | Note that `pid`, asked at `here`, chose `action`. Held as pending until
-- the next prompt, since an action CR 734.1 reversed -- a refused
-- activation among them -- leaves the game in the state it was taken in and
-- never happened. A REGRESSION FENCE: the Grim Poppet case reverses one, but
-- counting it changes nothing that case refuses, so no test observes the
-- hold; it keeps a reversed attempt from counting its player as involved.
record :: StateDigest.StateDigest -> PlayerId.PlayerId -> Action.Action -> LoopTrail.LoopTrail -> LoopTrail.LoopTrail
record here pid action loopTrail = loopTrail {LoopTrail.pending = Just (here, pid, action, Nothing)}

-- | Note what the pending activation was completed with, once it has been.
complete :: Maybe Completion.Completion -> LoopTrail.LoopTrail -> LoopTrail.LoopTrail
complete completed loopTrail =
  loopTrail {LoopTrail.pending = fmap (\(there, pid, action, _) -> (there, pid, action, completed)) (LoopTrail.pending loopTrail)}

-- | Commit the pending choice, unless the game is still in the state it was
-- made in. Both functions above take a trail settled against `here`.
settle :: StateDigest.StateDigest -> LoopTrail.LoopTrail -> LoopTrail.LoopTrail
settle here loopTrail = case LoopTrail.pending loopTrail of
  Nothing -> loopTrail
  Just (there, pid, action, completed)
    | there == here -> loopTrail {LoopTrail.pending = Nothing}
    | otherwise ->
        let at = Seq.length (LoopTrail.choices loopTrail)
         in loopTrail
              { LoopTrail.choices = LoopTrail.choices loopTrail |> (there, pid, action, completed),
                LoopTrail.seen = Map.insertWith (<>) there [at] (LoopTrail.seen loopTrail),
                LoopTrail.pending = Nothing
              }
