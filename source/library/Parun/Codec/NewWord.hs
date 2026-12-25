{-# LANGUAGE Safe #-}

module Parun.Codec.NewWord where

import qualified Parun.Codec.TextWord as TextWord
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.NewWord as NewWord

codec :: Codec.Codec NewWord.NewWord
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Another" (Common.set TextWord.codec) NewWord.Another (\x -> case x of NewWord.Another y -> Just y; _ -> Nothing),
      Arm.payload "Exactly" TextWord.codec NewWord.Exactly (\x -> case x of NewWord.Exactly y -> Just y; _ -> Nothing)
    ]

tagOf :: NewWord.NewWord -> String
tagOf x = case x of
  NewWord.Another {} -> "Another"
  NewWord.Exactly {} -> "Exactly"
