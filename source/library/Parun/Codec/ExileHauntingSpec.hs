{-# LANGUAGE Safe #-}

module Parun.Codec.ExileHauntingSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExileHaunting as ExileHaunting
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExileHaunting as ExileHaunting
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExileHaunting" $ do
  -- CR 702.55's haunt. BOTH fields are a SlotName, so the fixture names them
  -- differently on purpose: only an asymmetric case catches a codec that
  -- exiled the wrong object and haunted the wrong one.
  Spec.it s "MkExileHaunting, both keys" $
    CommonSpec.assertCodec
      s
      ExileHaunting.codec
      ( ExileHaunting.MkExileHaunting
          { ExileHaunting.card = SlotName.MkSlotName (Text.pack "haunter"),
            ExileHaunting.host = SlotName.MkSlotName (Text.pack "haunted")
          }
      )
      " {\"card\":\"haunter\",\"host\":\"haunted\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ExileHaunting.codec
