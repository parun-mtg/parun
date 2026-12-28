{-# LANGUAGE Safe #-}

module Parun.Codec.Rarity where

import qualified Data.Char as Char
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Rarity as Rarity

-- | As MTGJSON writes it: "mythic".
codec :: Codec.Codec Rarity.Rarity
codec = Arm.enumWith (fmap Char.toLower . drop 2 . show) [minBound .. maxBound]
