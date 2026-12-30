{-# LANGUAGE Safe #-}

module Parun.Types.TokenCopy where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics

-- | CR 707.1 / 707.8a: what a copy token is minted with, read off the object
-- it copies.
data TokenCopy = MkTokenCopy
  { -- | CR 707.2: the copied object's copiable values, the token's from the instant it exists.
    values :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 707.8a: the same with the copied object turned over; Nothing where it can't turn.
    turned :: Maybe ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 707.8a: the face the token enters with up, as the copied object's; Nothing for front.
    face :: Maybe CardName.CardName
  }
  deriving (Eq, Ord, Show)
