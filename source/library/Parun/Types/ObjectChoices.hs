{-# LANGUAGE Safe #-}

module Parun.Types.ObjectChoices where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerChoice as PlayerChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 607.2d: the choices made for one object, each keyed by the acquisition
-- of the choosing ability (CR 607.5): a linked pair a copy effect brings never
-- made the choice it reads, and an absent key is that undefined choice
-- (CR 607.5a).
--
-- (data/scenarios/copy/cr-607-5a-a-painter-s-servant-mirrorweave-copies-adds-no-colour-until-the-copy-ends.json)
--
-- Strict for LastKnown, which must hold no thunk that would retain its board.
data ObjectChoices = MkObjectChoices
  { -- | CR 614.1c: the colours chosen as it entered, read off the source, never the affected.
    colors :: !(Map.Map Acquisition.Acquisition (Set.Set Color.Color)),
    -- | CR 105.2c: the acquisitions whose choice of colours picked colorless; read with `colors`.
    colorless :: !(Map.Map Acquisition.Acquisition ()),
    -- | CR 614.1c / 607.2e: the subtypes chosen or noted, in order, or per player in APNAP order.
    subtype :: !(Map.Map Acquisition.Acquisition (NonEmpty.NonEmpty ChosenSubtype.ChosenSubtype)),
    -- | CR 614.1c / 608.2d: the card types chosen, in the order chosen.
    cardType :: !(Map.Map Acquisition.Acquisition (NonEmpty.NonEmpty CardType.CardType)),
    -- | CR 201.4: the card names chosen, keyed by who chose each; none matches no card (CR 201.2a).
    --
    -- A choice replaces the chooser's earlier one unless ChooseCardName.earlier
    -- keeps it
    -- (data/scenarios/resolve/cr-201-4-608-2c-a-second-activation-of-petra-sphinx-forgets-the-name-the-first-o.json).
    names :: !(Map.Map Acquisition.Acquisition (Map.Map PlayerId.PlayerId (Set.Set CardName.CardName))),
    -- | CR 614.1c / 701.27i / 702.174a: the players chosen, keyed by which choice, gifts included.
    players :: !(Map.Map Acquisition.Acquisition (Map.Map PlayerChoice.PlayerChoice PlayerId.PlayerId)),
    -- | CR 607.2d / 607.2g: the number last chosen, or all a Distinct choice made, the latest last.
    number :: !(Map.Map Acquisition.Acquisition (NonEmpty.NonEmpty Natural.Natural)),
    -- | CR 101.4 / 607.2f: the 1-based position of the word each player last chose.
    numberBy :: !(Map.Map Acquisition.Acquisition (Map.Map PlayerId.PlayerId Natural.Natural)),
    -- | CR 607.2d: the objects last chosen by a ChoosePermanents.linked choice.
    objects :: !(Map.Map Acquisition.Acquisition (Set.Set ObjectId.ObjectId)),
    -- | CR 607.2d: the keyword last chosen, payload and all.
    keyword :: !(Map.Map Acquisition.Acquisition Keyword.Keyword),
    -- | CR 607.2d: the watermark, the set and the artist last chosen, as Parun.Types.PrintedQuality says each is written.
    printed :: !(Map.Map Acquisition.Acquisition (Map.Map PrintedQuality.PrintedQuality Text.Text)),
    -- | CR 607.2d: the card of the Oracle reference last chosen (Polis the Planeshifter's plane).
    card :: !(Map.Map Acquisition.Acquisition PrintingId.PrintingId)
  }
  deriving (Eq, Ord, Show)

-- | Nothing chosen.
empty :: ObjectChoices
empty =
  MkObjectChoices
    { colors = Map.empty,
      colorless = Map.empty,
      subtype = Map.empty,
      cardType = Map.empty,
      names = Map.empty,
      players = Map.empty,
      number = Map.empty,
      numberBy = Map.empty,
      objects = Map.empty,
      keyword = Map.empty,
      printed = Map.empty,
      card = Map.empty
    }
