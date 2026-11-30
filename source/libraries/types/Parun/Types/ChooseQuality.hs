{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ChooseQuality where

import qualified Data.Data as Data
import qualified Parun.Types.ChosenQuality as ChosenQuality
import qualified Parun.Types.QualityChooser as QualityChooser

-- | The payload of Parun.Types.Effect's ChooseQuality arm: CR 608.2d's choice
-- of a quality as a spell or ability resolves, and whose choice it is.
data ChooseQuality = MkChooseQuality
  { quality :: ChosenQuality.ChosenQuality,
    -- | CR 607.2d: whether another ability of the source refers to the choice
    -- (Shapeshifter's "the last chosen number"), which then stands until the
    -- next one. Otherwise it is the resolving ability's own "of your choice"
    -- and ends with the resolution (Distorting Lens).
    linked :: Bool,
    -- | A secret choice (A Killer Among Us's ruling): the chooser is
    -- recorded on the source (PlayerChoice.SecretChooser), so that only they
    -- can reveal it (CostComponent.RevealSecretChoice).
    secret :: Bool,
    -- | Whose choice it is.
    --
    -- Unprinted: each player choosing anything but a word, or in secret.
    -- Parun.Codec.ChooseQuality refuses either.
    chooser :: QualityChooser.QualityChooser
  }
  deriving (Data.Data, Eq, Ord, Show)
