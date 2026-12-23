{-# LANGUAGE Safe #-}

module Parun.Codec.KeywordCost where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Cost as Cost
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.KeywordCost as KeywordCost

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (KeywordCost.KeywordCost keyword)
codec keywordCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "Stated" (Cost.codec keywordCodec) KeywordCost.Stated (\x -> case x of KeywordCost.Stated y -> Just y; _ -> Nothing),
      Arm.payload "ManaCostReducedBy" ManaCost.codec KeywordCost.ManaCostReducedBy (\x -> case x of KeywordCost.ManaCostReducedBy y -> Just y; _ -> Nothing)
    ]

tagOf :: KeywordCost.KeywordCost keyword -> String
tagOf x = case x of
  KeywordCost.Stated {} -> "Stated"
  KeywordCost.ManaCostReducedBy {} -> "ManaCostReducedBy"
