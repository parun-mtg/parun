{-# LANGUAGE Safe #-}

module Parun.Types.AsCopy where

import qualified Data.Sequence as Seq
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | CR 707.5 / 614.1c: the payload of the @AsCopy@ arm of
-- Parun.Types.EntryRewrite ("you may have this permanent enter as a copy of
-- [...]"), of Parun.Types.TurnUpRewrite (CR 614.1e, Vesuvan Shapeshifter) and
-- of Parun.Types.AttachRewrite (Dinosaur Headdress).
--
-- The Filter is the printed noun phrase after "a copy of". It is NOT the
-- rewrite's @matching@ field, which says which ENTERING permanent the
-- replacement modifies (CR 614.12): Clone writes @HasCardType Creature@ for the
-- one and @IsSource@ for the other. Both are read with the replacement's source
-- as "this". The zone the candidates come from is `among`.
--
-- The exceptions are CR 707.9's "except ..." clause, empty for a plain Clone.
-- They ride the copy, so declining the "may" applies none of them.
data AsCopy ability effect = MkAsCopy
  { eligible :: Filter.Filter Keyword.Keyword,
    -- | CR 202.3 / 601.2h: the number `eligible`'s Filter.Measures
    -- EnclosingAmount operand compares against, read against the replacement's
    -- source as the offer is made (Mockingbird's "the amount of mana spent to
    -- cast this creature"). Nothing for a printing stating none.
    amount :: Maybe Quantity.Quantity,
    -- | CR 707.9: the parts of the "except ..." clause, each applying always
    -- or under a CR 707.9f condition (Parun.Types.CopyClause). Empty for a plain
    -- Clone.
    clauses :: [CopyClause.CopyClause ability],
    -- | CR 614.1d: Vesuva's "you may have this land enter TAPPED as a copy of
    -- any land on the battlefield". On the copy rather than a second
    -- EntryRewrite.EntersTapState, which would tap a Vesuva that DECLINED it.
    -- Not a CopyException, since CR 707.2 excludes status from the copiable
    -- values.
    tapped :: Bool,
    -- | CR 707.9g / 603.11: the triggered ability linked to this replacement,
    -- "When you do, ..." in the same paragraph (Wall of Stolen Identity). Empty
    -- for none. Its effects read the copied object under
    -- Parun.Engine.Binding.copiedObject.
    --
    -- On the replacement because the copy overwrites the permanent's own
    -- abilities (CR 707.2); Parun.Engine.Event.Copy.becomeCopyAs arms it as a
    -- reflexive entry only where a copy was made.
    whenYouDo :: Seq.Seq effect,
    -- | CR 707.5's domain: the battlefield for "any creature on the
    -- battlefield" (Clone), every graveyard for "any creature card in a
    -- graveyard" (Superior Spider-Man), all of exile for "a creature card in
    -- exile" (The Master, Formed Anew), the craft materials for "an exiled
    -- creature card used to craft this Equipment" (Dinosaur Headdress), the
    -- cards this entry exiled for "one of those cards" (The Mimeoplasm).
    among :: CopyDomain.CopyDomain,
    -- | CR 611.2a: how long the copy lasts (Vesuvan Shapeshifter's "until this
    -- creature is turned face down"), Nothing for a printing stating none.
    -- BecomeCopy.duration's field and read the same way: Nothing stamps the
    -- copy, a stated duration stores it as a Parun.Types.ActiveCopy row that can
    -- end.
    duration :: Maybe Duration.Duration,
    -- | Which object becomes the copy: the entering one (Clone), or what it is
    -- attached to (Metamorphic Alteration). Onto its host and with no
    -- `duration`, the copy is a static ability's (CR 611.3a), stored to follow
    -- the host for as long as the source exists (CopyCoverage.SourceHost).
    recipient :: CopyRecipient.CopyRecipient,
    -- | Clone's printed "you may", False for a printed "choose"
    -- (Metamorphic Alteration's "choose a creature") or a mandatory "enter as
    -- a copy" (Essence of the Wild).
    optional :: Bool
  }
  deriving (Eq, Ord, Show)
