{-# LANGUAGE Safe #-}

module Parun.Types.ScenarioFailure where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Check as Check
import qualified Parun.Types.Choices as Choices
import qualified Parun.Types.Discrepancy as Discrepancy
import qualified Parun.Types.Entry as Entry
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Move as Move
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlacedSticker as PlacedSticker
import qualified Parun.Types.Reference as Reference
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.When as When

-- | Why a scenario did not run clean. Malformed boards, prompt drift and a
-- scenario that silently stopped exercising its subject are all ordinary
-- values, never exceptions. Offers are rendered as a scenario would write them.
data ScenarioFailure
  = MkDuplicateLabel Label.Label
  | MkUnknownActivePlayer Label.Label
  | MkUnknownController Label.Label
  | MkUnknownCard CardName.CardName
  | -- | A seat's sticker sheet that no sheet is named (CR 123.2).
    MkUnknownStickerSheet Text.Text
  | -- | A placed sticker no seat's sheets print (CR 123.3a).
    MkUnknownPlacedSticker PlacedSticker.PlacedSticker
  | -- | A card lookup reached card files the registry cannot use.
    MkInvalidCorpus InvalidCorpus.InvalidCorpus
  | -- | A new game's deck list that does not read (Parun.DeckList), by seat.
    MkUnreadableDeck Label.Label Text.Text
  | -- | A placement's protector names no seat (CR 310.9).
    MkUnknownProtector Label.Label
  | -- | A spell on the board's stack whose owner names no seat.
    MkUnknownOwner Label.Label
  | -- | A spell on the board's stack whose cast would have chosen a mode or
    -- target (CR 601.2b-c), which a board cannot name.
    MkUnannouncedSpell CardName.CardName
  | -- | A placement shows a face its card does not have (CR 712.6), card first.
    MkUnknownFace CardName.CardName CardName.CardName
  | -- | A placement attached to a label that names nothing on the board, or to
    -- something CR 301.5 / 303.4 forbid it from being attached to.
    MkIllegalAttachment Label.Label
  | -- | A token placed off the battlefield, where CR 111.7 says it would not exist.
    MkTokenOffBattlefield CardName.CardName
  | -- | A placement exiled with cards of a name (CR 607.2n) outside exile.
    MkExiledWithOutsideExile CardName.CardName
  | -- | An emperor seat on no team, or a second emperor on one team (CR 809.2).
    MkIllegalEmperor Label.Label
  | -- | A seat whose life differs from a teammate's on a board whose teams share
    -- a life total (CR 810.4).
    MkUnsharedLife Label.Label
  | -- | A seat the board's teams and emperors don't allow there (CR 808.2, 809.2,
    -- 809.6a, 811.3; Parun.Engine.Seating.misseated).
    MkMisseated Label.Label
  | -- | A crown names no seat.
    MkUnknownMonarch Label.Label
  | -- | The reference named no object, with whether the board did label
    -- one so -- a stale label and a typo read alike otherwise.
    MkUnknownObject Reference.Reference Bool
  | -- | A label naming a seat where only an object will do.
    MkNotAnObject Reference.Reference
  | -- | A label naming an object where only a seat will do.
    MkNotAPlayer Label.Label
  | -- | The reference resolved, but the prompt did not offer it.
    MkUnofferedObject When.When Text.Text Text.Text [Text.Text]
  | -- | A target entry naming a slot its triggered ability does not have, with
    -- the slots it does.
    MkUnknownSlot When.When Move.Move Text.Text [Text.Text]
  | -- | A source qualifier on a prompt with no source, which nothing matches.
    MkUnexpectedQualifier When.When Text.Text Reference.Reference
  | -- | A prompt no entry answers: the depth of the game asking it (CR
    -- 730.1a), its turn, step and decider, its kind, and what it offered.
    MkUnscheduledPrompt Natural.Natural Natural.Natural Phase.Phase (Maybe Label.Label) Text.Text [Text.Text]
  | MkUnexpectedPrompt When.When Entry.Entry Text.Text [Text.Text]
  | MkActionNotOffered When.When Move.Move [Text.Text]
  | MkAmbiguousAction When.When Move.Move [Text.Text]
  | -- | A move's choices answer none of a prompt's options, listed where known.
    MkUnexpectedActionChoice When.When Move.Move Text.Text [Text.Text]
  | -- | An Answer outside what its prompt offered, not flagged unoffered.
    MkUnofferedAnswer When.When Move.Move Text.Text
  | -- | An Answer flagged unoffered that its prompt did offer.
    MkOfferedAnswer When.When Move.Move Text.Text
  | MkUnusedActionChoices When.When Move.Move Choices.Choices
  | -- | A move the timeline said the engine would refuse, which stood: the
    -- prompt asked next (Nothing when none was), not the one it answered.
    MkUnrefusedMove When.When Move.Move (Maybe Text.Text)
  | -- | A move the timeline took at priority that the engine never made: the
    -- next priority prompt found it unmade (CR 734.1).
    MkUnmadeMove When.When Move.Move
  | -- | Between two priority prompts, the event log failed to account for the
    -- board (Parun.Engine.Ledger), at the depth, turn and step of the later
    -- prompt.
    MkUnloggedChanges Natural.Natural Natural.Natural Phase.Phase (NonEmpty.NonEmpty Discrepancy.Discrepancy)
  | -- | Entries whose moment never came, at least one of them a move, and the
    -- turn and step the run stopped at.
    MkUnreachedEntries Natural.Natural Phase.Phase (Seq.Seq Timed.Timed)
  | -- | Checks whose moment never came: assertions that never ran, which must
    -- never read like ones that ran false.
    MkUnrunChecks Natural.Natural Phase.Phase (Seq.Seq Timed.Timed)
  | -- | A check that ran false, its moment (Nothing for a final check), what
    -- was observed instead, and the entries still queued for earlier steps,
    -- which never ran.
    MkCheckFailed (Maybe When.When) Check.Check Text.Text (Seq.Seq Timed.Timed)
  deriving (Eq, Ord, Show)
