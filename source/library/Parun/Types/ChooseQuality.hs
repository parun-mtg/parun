{-# LANGUAGE Safe #-}

module Parun.Types.ChooseQuality where

import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.SubtypesHeld as SubtypesHeld

-- | The payload of Parun.Types.Effect's ChooseQuality arm: CR 608.2d's choice
-- of a quality as a spell or ability resolves, and whose choice it is.
data ChooseQuality = MkChooseQuality
  { quality :: ChosenQuality.ChosenQuality Keyword.Keyword,
    -- | CR 607.2d: kept for a linked ability or a later resolution, or else ends with this one.
    linked :: Bool,
    -- | Secret: its SecretChooser alone can reveal it; EachPlayer's are revealed once all chose.
    secret :: Bool,
    -- | Whose choice it is.
    --
    -- Unprinted: each player choosing anything but a word, one subtype
    -- (Harsh Mercy) or a number; the subtype in secret, at an ordinal past the
    -- first or Distinct; a Distinct word in secret; or a number in the
    -- open. Parun.Codec.ChooseQuality refuses each.
    chooser :: QualityChooser.QualityChooser,
    -- | CR 205.3m / 105.2: confines a choice of subtype or colours to those a slot's objects have.
    --
    -- Unprinted: beside any other quality. Parun.Codec.ChooseQuality refuses it.
    among :: Maybe SubtypesHeld.SubtypesHeld
  }
  deriving (Eq, Ord, Show)
