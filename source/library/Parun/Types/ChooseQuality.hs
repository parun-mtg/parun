{-# LANGUAGE Safe #-}

module Parun.Types.ChooseQuality where

import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's ChooseQuality arm: CR 608.2d's choice
-- of a quality as a spell or ability resolves, and whose choice it is.
data ChooseQuality = MkChooseQuality
  { quality :: ChosenQuality.ChosenQuality Keyword.Keyword,
    -- | CR 607.2d: whether another ability of the source refers to the choice
    -- (Shapeshifter's "the last chosen number"), or a later resolution of this
    -- one does (The Toymaker's Trap's "that hasn't been chosen"), which then
    -- stands until the next one. Otherwise it is the resolving ability's own "of your choice"
    -- and ends with the resolution (Distorting Lens).
    linked :: Bool,
    -- | A secret choice (A Killer Among Us's ruling): the chooser is
    -- recorded on the source (PlayerChoice.SecretChooser), so that only they
    -- can reveal it (CostComponent.RevealSecretChoice, GuessSubject.SecretNumber). EachPlayer's are each
    -- hidden from the other choosers until all have chosen, then revealed at once
    -- (Menacing Ogre, Expert-Level Safe, Prisoner's Dilemma).
    secret :: Bool,
    -- | Whose choice it is.
    --
    -- Unprinted: each player choosing anything but a word, one subtype
    -- (Harsh Mercy) or a number; the subtype in secret, at an ordinal past the
    -- first or Distinct; a Distinct word in secret; or a number in the
    -- open. Parun.Codec.ChooseQuality refuses each.
    chooser :: QualityChooser.QualityChooser,
    -- | CR 205.3m: confines a choice of a subtype to those the objects in that
    -- slot have (Volo's Journal's "one of its creature types").
    --
    -- Unprinted: beside any other quality. Parun.Codec.ChooseQuality refuses it.
    among :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
