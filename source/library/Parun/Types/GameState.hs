{-# LANGUAGE Safe #-}

module Parun.Types.GameState where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CounterLink as CounterLink
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.EntryLink as EntryLink
import qualified Parun.Types.ExileLink as ExileLink
import qualified Parun.Types.ExtraTurn as ExtraTurn
import qualified Parun.Types.History as History
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Noted as Noted
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.OutsideObject as OutsideObject
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerControl as PlayerControl
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.RestartSignal as RestartSignal
import qualified Parun.Types.Result as Result
import qualified Parun.Types.ReturnWatch as ReturnWatch
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Snapshots as Snapshots
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.TurnMarker as TurnMarker
import qualified Parun.Types.TurnRegisters as TurnRegisters

data GameState = MkGameState
  { -- | CR 100.6a: what crosses a restart and a subgame (Parun.Types.MatchScope).
    match :: MatchScope.MatchScope,
    objects :: Map.Map ObjectId.ObjectId Object.Object,
    library :: Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId),
    hand :: Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId),
    graveyard :: Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId),
    -- | CR 400.1's battlefield, minus its phased-out permanents, which `phasedOut` holds.
    battlefield :: Set.Set ObjectId.ObjectId,
    -- | CR 702.26b: the phased-out permanents, apart so that no battlefield reader sees them.
    phasedOut :: Map.Map ObjectId.ObjectId PhasedOut.PhasedOut,
    exile :: Set.Set ObjectId.ObjectId,
    -- | CR 400.1: the command zone, shared rather than per-player.
    command :: Set.Set ObjectId.ObjectId,
    -- | CR 400.1 / 407: the ante zone, shared rather than per-player.
    ante :: Set.Set ObjectId.ObjectId,
    -- | CR 718.2 / 901.3 / 904.3 and the Unstable FAQ: each player's supplementary decks by kind.
    --
    -- Their cards are in the command zone (Object.zone) but not in `command`,
    -- which holds what is face up there. A player keyed with an empty deck is
    -- one who brought that deck (Parun.Engine.Archenemy.isArchenemy).
    sideDecks :: Map.Map SideDeck.SideDeck (Map.Map PlayerId.PlayerId (Seq.Seq ObjectId.ObjectId)),
    -- | CR 500: the turn being worked; Grand Melee's others are on `parkedTurns` (CR 807.4b).
    turn :: TurnRegisters.TurnRegisters,
    players :: Map.Map PlayerId.PlayerId Player.Player,
    -- | CR 730.4: the cards outside this game that sit in a game on hold.
    outsideObjects :: Map.Map ObjectId.ObjectId OutsideObject.OutsideObject,
    -- | CR 730.4a: the outer ids this game has brought in, in crossing order.
    broughtIn :: Seq.Seq ObjectId.ObjectId,
    -- | CR 800.4a / 407.3: cards that left with a departed owner who did not begin with them.
    departedCards :: Map.Map ObjectId.ObjectId Object.Object,
    -- | CR 106.4. Absent from the map means an empty pool.
    manaPool :: Map.Map PlayerId.PlayerId Mana.Mana,
    -- | What one resolution, entry, announcement or check holds; strict for `snapshots`' reason.
    scratch :: !Scratch.Scratch,
    -- | CR 611.2 / 603.7 / 614: every row a resolution stored (Parun.Engine.Stored walks them).
    stored :: StoredEffects.StoredEffects,
    -- | CR 603.12: what an instruction may write whether or not it happened.
    bookkeeping :: Bookkeeping.Bookkeeping,
    -- | CR 603.10 / 608.2h: the game at earlier moments; strict, a thunk retaining each state.
    snapshots :: !(Snapshots.Snapshots GameState),
    -- | CR 730.5: slots a resolution filled after its own object ceased, by its id; never pruned.
    detachedBindings :: Map.Map ObjectId.ObjectId (Map.Map SlotName.SlotName Binding.Binding),
    -- | The seating order (CR 800.5) rotated so the starting player is first (CR 103.1).
    --
    -- Never shortened: CR 800.4a and 800.4m need a departed player's seat. Who
    -- is still in is Game.stillPlaying.
    seating :: [PlayerId.PlayerId],
    -- | CR 101.4: whether the turn order now runs opposite to `seating`, itself unchanged.
    turnOrderReversed :: Bool,
    -- | CR 500.7 / 805.4: turns begun this game, by kind (all as TurnKind.AnyTurn) and player.
    turnsBegun :: Map.Map TurnKind.TurnKind (Map.Map PlayerId.PlayerId Natural.Natural),
    result :: Maybe Result.Result,
    -- | CR 728.4: raised while a restart has replaced this game underneath the frames running it.
    restartSignal :: RestartSignal.RestartSignal,
    -- | CR 400.11 / 707.13: objects in `objects` that are outside the game, in no zone.
    outsideCopies :: Set.Set ObjectId.ObjectId,
    -- | CR 400.11 / 701.23j: the card outside the game each of those objects stands for.
    outsideFinds :: Map.Map ObjectId.ObjectId OutsideCard.OutsideCard,
    -- | CR 601.3 / 707.13: `outsideCopies` standing in for a StoredEffects.copyCasts row's copy.
    copyStandIns :: Map.Map ObjectId.ObjectId Timestamp.Timestamp,
    -- | CR 707.13: the card names each object's ability has chosen, by acquisition (CR 607.5).
    namedCopyChoices :: Map.Map ObjectId.ObjectId (Map.Map Acquisition.Acquisition (Set.Set CardName.CardName)),
    -- | CR 707.14: the card whose name an effect noted as each object entered; a copy knows none.
    notedCards :: Map.Map ObjectId.ObjectId PrintingId.PrintingId,
    -- | CR 607.1 / 607.2e: what a linked ability recorded for each object (CR 607.5).
    notes :: Map.Map ObjectId.ObjectId (Map.Map Acquisition.Acquisition Noted.Noted),
    -- | CR 801.16: nextTimestamp as each player was last involved (Parun.Engine.Game.involve).
    loopInvolvement :: Map.Map PlayerId.PlayerId Timestamp.Timestamp,
    drewFromEmpty :: Set.Set PlayerId.PlayerId,
    -- | CR 305.2a: how many lands each player has played this turn, cleared at their untap step.
    landsPlayed :: Map.Map PlayerId.PlayerId Natural.Natural,
    -- | CR 305.1 / 601.2a: who played each card, by its ids before and after the play (CR 400.7h).
    --
    -- Never cleared: a delayed trigger may ask on a later turn (CR 603.7).
    cardsPlayed :: Map.Map ObjectId.ObjectId PlayerId.PlayerId,
    -- | CR 401.6: each library's top card as the last settle found it revealed to every player.
    revealedTops :: Map.Map PlayerId.PlayerId ObjectId.ObjectId,
    -- | CR 801.2c: the players who left the game this turn, whose seats still count toward range.
    departedThisTurn :: Set.Set PlayerId.PlayerId,
    -- | CR 724.1: pending player-controlling effects by the player to be controlled, oldest first.
    --
    -- Every row is kept: an earlier one works again once the later ones are
    -- gone (CR 724.1a).
    pendingControl :: Map.Map PlayerId.PlayerId (NonEmpty.NonEmpty PlayerControl.PlayerControl),
    -- | CR 724: who is being controlled right now, by the controlled player, oldest first.
    --
    -- A STACK: CR 724.1a leaves an overwritten effect existing, so it works
    -- again when the later one lapses. A player with no control has no key.
    control :: Map.Map PlayerId.PlayerId (NonEmpty.NonEmpty PlayerControl.PlayerControl),
    -- | CR 726.1 / 726.3: who holds each crown; a crown nobody holds has no key.
    crowns :: Map.Map Crown.Crown PlayerId.PlayerId,
    -- | CR 727.1 / 727.3: the initiative, the monarch's sibling designation.
    initiative :: Maybe PlayerId.PlayerId,
    -- | CR 732.1: day or night, or neither before the first; only Parun.Engine.Daytime writes it.
    daytime :: Maybe Daytime.Daytime,
    -- | CR 608.2i: what this game did that outlives the turn's log.
    history :: History.History,
    -- | CR 615.5 / 615.13: how much damage each object's printed prevention effect has stopped.
    --
    -- Never cleared: a next end step can come on a later turn.
    damagePreventedBy :: Map.Map ObjectId.ObjectId Natural.Natural,
    -- | CR 610.3: objects moved "until" an event, by the incarnation the move minted.
    movedUntil :: Map.Map ObjectId.ObjectId ReturnWatch.ReturnWatch,
    -- | CR 702.55b: what each haunting card haunts, by exiled incarnation; kept once that dies.
    haunting :: Map.Map ObjectId.ObjectId ObjectId.ObjectId,
    -- | CR 702.99b: the creature each card with cipher is encoded on, by exiled incarnation.
    encoded :: Map.Map ObjectId.ObjectId ObjectId.ObjectId,
    -- | CR 607.2: the object each exiled card is linked to, and the exiling ability (CR 607.2a).
    --
    -- Written as a difference over GameState.exile, never a case over the
    -- opcode, but for EntryRewrite.ExileFromGraveyard (rule 614.14), whose
    -- entering permanent no diff can find. A card that left exile keeps its row
    -- where its source reads it (Parun.Engine.LinkReaders.countsOwnExiles).
    exiledWith :: Map.Map ObjectId.ObjectId ExileLink.ExileLink,
    -- | CR 400.7 / 607.5: what put each permanent onto the battlefield or assimilated it.
    --
    -- A SET, since a permanent that entered with one source can be assimilated
    -- with another. Written only where the source can read it
    -- (Parun.Engine.LinkReaders.recordEntry).
    enteredWith :: Map.Map ObjectId.ObjectId (Set.Set EntryLink.EntryLink),
    -- | CR 400.7 / 607.1: the sources whose effects put counters on or took them off each object.
    --
    -- Written off the instruction's counter events, never a case over the
    -- opcode.
    counteredWith :: Map.Map ObjectId.ObjectId (Set.Set CounterLink.CounterLink),
    -- | CR 406.4: which pile each face-down exiled card is in, one per execution of an instruction.
    exilePiles :: Map.Map ObjectId.ObjectId Timestamp.Timestamp,
    -- | CR 607.2n: the name of the cards each card exiled before the game was exiled with.
    exiledBeforeGame :: Map.Map ObjectId.ObjectId CardName.CardName,
    -- | CR 500.7: the extra turns created and not yet taken, most recently created first.
    extraTurns :: [ExtraTurn.ExtraTurn],
    -- | CR 500.7: the extra turns waiting for their taker's next turn, most recently created first.
    awaitingExtraTurns :: [ExtraTurn.ExtraTurn],
    -- | CR 807.4: a Grand Melee game's turn markers in number order; empty in every other game.
    turnMarkers :: [TurnMarker.TurnMarker],
    -- | CR 807.4b / 807.5: every running Grand Melee turn but `turn`, by its marker's number.
    parkedTurns :: Map.Map Natural.Natural TurnRegisters.TurnRegisters
  }
  deriving (Eq, Ord, Show)
