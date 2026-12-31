{-# LANGUAGE Safe #-}

module Parun.Codec.KeywordCount where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Devotion as Devotion
import qualified Parun.Codec.KeywordTally as KeywordTally
import qualified Parun.Codec.PlayerCounterTally as PlayerCounterTally
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.KeywordCount as KeywordCount

-- | Tagged rather than a bare number, Parun.Codec.DevourCount's reason: a
-- restated N carries no number at all. The keyword codec is a PARAMETER; see
-- Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Ord keyword) => Codec.Codec keyword -> Codec.Codec (KeywordCount.KeywordCount keyword)
codec keywordCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "Fixed" Common.natural KeywordCount.Fixed (\x -> case x of KeywordCount.Fixed y -> Just y; _ -> Nothing),
      Arm.nullary "Power" KeywordCount.Power,
      Arm.payload "Tally" (KeywordTally.codec keywordCodec) KeywordCount.Tally (\x -> case x of KeywordCount.Tally y -> Just y; _ -> Nothing),
      Arm.payload "PlayerCounters" PlayerCounterTally.codec KeywordCount.PlayerCounters (\x -> case x of KeywordCount.PlayerCounters y -> Just y; _ -> Nothing),
      Arm.payload "LifeTotal" PlayerRef.codec KeywordCount.LifeTotal (\x -> case x of KeywordCount.LifeTotal y -> Just y; _ -> Nothing),
      Arm.payload "ObjectCounters" (CounterKind.codec keywordCodec) KeywordCount.ObjectCounters (\x -> case x of KeywordCount.ObjectCounters y -> Just y; _ -> Nothing),
      Arm.payload "Devotion" Devotion.codec KeywordCount.Devotion (\x -> case x of KeywordCount.Devotion y -> Just y; _ -> Nothing)
    ]

tagOf :: KeywordCount.KeywordCount keyword -> String
tagOf x = case x of
  KeywordCount.Fixed {} -> "Fixed"
  KeywordCount.Power {} -> "Power"
  KeywordCount.Tally {} -> "Tally"
  KeywordCount.PlayerCounters {} -> "PlayerCounters"
  KeywordCount.LifeTotal {} -> "LifeTotal"
  KeywordCount.ObjectCounters {} -> "ObjectCounters"
  KeywordCount.Devotion {} -> "Devotion"
