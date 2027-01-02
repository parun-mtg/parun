{-# LANGUAGE Safe #-}

module Parun.Codec.PrintingBorder where

import qualified Data.Char as Char
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.PrintingBorder as PrintingBorder

-- | As MTGJSON writes it: "silver".
codec :: Codec.Codec PrintingBorder.PrintingBorder
codec = Arm.enumWith (fmap Char.toLower . drop 2 . show) [minBound .. maxBound]
