{-# LANGUAGE Safe #-}

module Parun.Types.Source where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource

-- | What is behind an object. A card-shaped source names its interned printing by id.
data Source
  = -- | CR 108: a card, named by its entry in Bookkeeping.printings.
    OfCard PrintingId.PrintingId
  | -- | CR 701.42a: a melded permanent, read by its result printing but for mana value (CR 202.3c).
    OfMeld MeldSource.MeldSource
  | -- | CR 731.2: a merged permanent's components, top first; reads resolve through the head.
    OfMerge (NonEmpty.NonEmpty ShownComponent.ShownComponent)
  | -- | CR 111.3/111.6: a token, its characteristics interned as a card's though it isn't one.
    OfToken PrintingId.PrintingId
  | -- | CR 602: an activated ability on the stack.
    OfAbility ActivatedAbilitySource.ActivatedAbilitySource
  | -- | CR 603.3: a triggered ability on the stack.
    OfTrigger TriggeredAbilitySource.TriggeredAbilitySource
  | -- | CR 114: an emblem, its abilities interned as a Card's; never a permanent (CR 114.5).
    OfEmblem PrintingId.PrintingId
  | -- | CR 707.10 / 112.1a: a copy of a spell, by the copied printing; its snapshot has its values.
    OfSpellCopy PrintingId.PrintingId
  | -- | CR 707.10a: a copy of a card, by printing; it survives on the battlefield too (CR 704.5e).
    OfCardCopy PrintingId.PrintingId
  | -- | CR 726.2 / CR 702.179d: a triggered ability with no object source.
    OfInherentTrigger InherentTriggerSource.InherentTriggerSource
  deriving (Eq, Ord, Show)
