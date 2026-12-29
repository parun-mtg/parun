{-# LANGUAGE Safe #-}

module Parun.Types.Source where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.InherentTriggerSource as InherentTriggerSource
import qualified Parun.Types.MeldSource as MeldSource
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ShownComponent as ShownComponent
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource

-- | What is behind an object. The card-shaped constructors name their printing
-- by id rather than carrying it (#1592), so the rules distinction between them
-- is the only distinction left: a card, a melded permanent, a token, an emblem
-- and a copy of a spell are different things under CR 108, CR 701.42a, CR 111,
-- CR 114 and CR 707.10, and the engine cases on which of them it has.
data Source
  = -- | CR 108: a card, named by its entry in Bookkeeping.printings.
    OfCard PrintingId.PrintingId
  | -- | CR 701.42a: a melded permanent, whose payload's result printing is what
    -- every characteristic read resolves through (CR 713.5c), its mana value
    -- coming from the components' front faces (CR 202.3c).
    --
    -- Not OfCard, which cannot say WHICH cards represent it, as CR 713.8
    -- (leaving the battlefield) and CR 701.27h ask. Still a card for CR 108.2's
    -- purposes.
    OfMeld MeldSource.MeldSource
  | -- | CR 731.2: a merged permanent, its components in TOP-TO-BOTTOM order, so
    -- the head is the topmost component every characteristic read resolves
    -- through (CR 731.2a), and says whether this is a token (CR 731.2d,
    -- Parun.Engine.Game.sourceIsToken).
    --
    -- Not OfMeld, which reads an interned combined face that is no component of
    -- it (CR 713.5c) and sums its front faces for the mana value (CR 202.3c).
    -- The two share Parun.Engine.Game.componentsOf (CR 713.8, 731.3).
    --
    -- The permanent's own STATUS is Object.facing (CR 731.2e); each component
    -- keeps its own beside it (Parun.Types.ShownComponent), which turns with
    -- the permanent (CR 731.2f, Parun.Engine.Game.withFacing). A flipped or
    -- turned component is a reading stamped at the merge (CR 731.2h, 731.2i;
    -- Parun.Engine.Binding.setMergeCopy, turnCopy).
    OfMerge (NonEmpty.NonEmpty ShownComponent.ShownComponent)
  | -- | CR 111.3/111.6: a token -- a permanent not represented by a card. Its
    -- characteristics ARE a Card (CR 111.3: effect-defined values are functionally
    -- equivalent to printed ones), interned like any other printing, and carrying
    -- no print-level data because a token is not a card (CR 111.6).
    OfToken PrintingId.PrintingId
  | -- | CR 602: an activated ability on the stack, which
    -- Parun.Types.ActivatedAbilitySource carries and documents.
    OfAbility ActivatedAbilitySource.ActivatedAbilitySource
  | -- | CR 603.3: a triggered ability on the stack, which
    -- Parun.Types.TriggeredAbilitySource carries and documents.
    OfTrigger TriggeredAbilitySource.TriggeredAbilitySource
  | -- | CR 114: an emblem -- an object in the command zone whose only
    -- characteristics are its abilities (CR 114.3). Its characteristics ARE a
    -- Card and are interned like a token's; unlike a token it is never a permanent
    -- (CR 114.5) and never on the battlefield. Owned and controlled by the player
    -- who created it (CR 114.2 / 109.4c).
    OfEmblem PrintingId.PrintingId
  | -- | CR 707.10 / 112.1a: a copy of a spell -- itself a spell, with no card
    -- associated with it. Names the copied spell's printing the way the three
    -- card-shaped constructors do, so every characteristic read resolves as
    -- theirs does; the copiable values themselves come from the snapshot
    -- Parun.Engine.Binding.setOwnCopy stamps, exactly as they do for a token copy.
    --
    -- ITS OWN CONSTRUCTOR, and neither of the two it resembles: OfCard would make
    -- CR 704.5e's "a copy of a spell in a zone other than the stack ceases to
    -- exist" unaskable, and OfToken is CR 111.1 token-ness, which a copy of a
    -- spell acquires only as CR 707.10f's permanent is put onto the battlefield
    -- (Parun.Engine.Event's zone-change funnel rewrites it there).
    OfSpellCopy PrintingId.PrintingId
  | -- | CR 707.10a's other copy: a copy of a CARD. CR 723.3c's names an
    -- interned printing holding the prepare spell's characteristics as its one
    -- face; CR 707.12's names the COPIED card's own printing; CR 707.13's,
    -- created outside the game (Garth One-Eye), the printing the Oracle card
    -- reference answered with.
    --
    -- Not OfSpellCopy: a copy of a SPELL ceases to exist outside the stack,
    -- where a copy of a CARD survives on the battlefield too (CR 704.5e). A
    -- cast one that resolves as a permanent becomes a token (CR 608.3f).
    --
    -- CR 723.3c's exception keeps one in EXILE, and Parun.Engine.Sba reads
    -- Object.preparedCopyOf for it; a CR 707.12 copy nobody casts is swept.
    OfCardCopy PrintingId.PrintingId
  | -- | CR 726.2 / CR 702.179d: a triggered ability with no object source, which
    -- Parun.Types.InherentTriggerSource carries and documents.
    OfInherentTrigger InherentTriggerSource.InherentTriggerSource
  deriving (Eq, Ord, Show)
