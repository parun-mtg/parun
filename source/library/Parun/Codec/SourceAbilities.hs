{-# LANGUAGE Safe #-}

module Parun.Codec.SourceAbilities where

import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.SourceAbilities as SourceAbilities

codec :: Codec.Codec SourceAbilities.SourceAbilities
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Below" (Common.set Keyword.codec) SourceAbilities.Below (\x -> case x of SourceAbilities.Below y -> Just y; _ -> Nothing),
      Arm.payload "SharedBy" SlotName.codec SourceAbilities.SharedBy (\x -> case x of SourceAbilities.SharedBy y -> Just y; _ -> Nothing)
    ]

tagOf :: SourceAbilities.SourceAbilities -> String
tagOf x = case x of
  SourceAbilities.Below {} -> "Below"
  SourceAbilities.SharedBy {} -> "SharedBy"
