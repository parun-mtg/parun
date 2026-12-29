{-# LANGUAGE Safe #-}

module Parun.Codec.TargetCount where

import qualified Data.Text as Text
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TargetCount as TargetCount

-- | Both invariants Parun.Types.TargetCount states are enforced HERE: a card
-- whose slot takes no target is not a target slot, and one whose minimum
-- exceeds its maximum names no legal number for CR 601.2c to announce. Both
-- tests pass an unbounded count (CR 601.2c's "any number").
isRange :: TargetCount.TargetCount -> Either Text.Text TargetCount.TargetCount
isRange c
  | TargetCount.most c == Just 0 = Left (Text.pack "TargetCount: most must be at least 1")
  | maybe False (TargetCount.least c >) (TargetCount.most c) = Left (Text.pack "TargetCount: least must not exceed most")
  | otherwise = Right c

-- An ABSENT "most" is CR 601.2c's "any number of target ...", the one phrasing
-- with no printed maximum; a null one reads the same. 'Fields.defaulted' writes
-- neither, so an unbounded count round trips as @{"least":0}@.
codec :: Codec.Codec TargetCount.TargetCount
codec =
  Fields.objectWith isRange $
    TargetCount.MkTargetCount
      <$> Fields.required "least" Common.natural TargetCount.least
      <*> Fields.defaulted "most" Nothing (Common.maybe Common.natural) TargetCount.most
