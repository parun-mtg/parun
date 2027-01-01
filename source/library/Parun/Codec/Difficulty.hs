{-# LANGUAGE Safe #-}

module Parun.Codec.Difficulty where

import qualified Data.Char as Char
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Difficulty as Difficulty

-- | As `--level` names it: "hard".
codec :: Codec.Codec Difficulty.Difficulty
codec = Arm.enumWith (fmap Char.toLower . drop 2 . show) [minBound .. maxBound]
