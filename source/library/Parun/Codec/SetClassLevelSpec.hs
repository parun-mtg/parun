{-# LANGUAGE Safe #-}

module Parun.Codec.SetClassLevelSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SetClassLevel as SetClassLevel
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.SetClassLevel as SetClassLevel
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SetClassLevel" $ do
  -- CR 717.2a: "[Cost]: This Class's level becomes N."
  Spec.it s "MkSetClassLevel, both keys" $
    CommonSpec.assertCodec
      s
      SetClassLevel.codec
      ( SetClassLevel.MkSetClassLevel
          { SetClassLevel.level = ClassLevel.MkClassLevel 3,
            SetClassLevel.slot = SlotName.MkSlotName (Text.pack "self")
          }
      )
      " {\"level\":3,\"slot\":\"self\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SetClassLevel.codec
