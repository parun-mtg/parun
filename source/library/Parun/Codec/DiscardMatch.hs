{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardMatch where

import qualified Parun.Codec.DiscardCause as DiscardCause
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.DiscardMatch as DiscardMatch

codec :: Codec.Codec DiscardMatch.DiscardMatch
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Only" DiscardCause.codec DiscardMatch.Only (\x -> case x of DiscardMatch.Only y -> Just y; _ -> Nothing),
      Arm.payload "Except" DiscardCause.codec DiscardMatch.Except (\x -> case x of DiscardMatch.Except y -> Just y; _ -> Nothing)
    ]

tagOf :: DiscardMatch.DiscardMatch -> String
tagOf x = case x of
  DiscardMatch.Only {} -> "Only"
  DiscardMatch.Except {} -> "Except"
