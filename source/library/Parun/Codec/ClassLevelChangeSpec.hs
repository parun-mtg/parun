{-# LANGUAGE Safe #-}

module Parun.Codec.ClassLevelChangeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ClassLevelChange as ClassLevelChange
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ClassLevelChange as ClassLevelChange
import qualified Parun.Types.ObjectId as ObjectId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ClassLevelChange" $ do
  -- CR 717.2a's crossing: a level set from 1 straight to 3 crosses "becomes level
  -- 2" and "becomes level 3" at once, which neither level alone can say. BEFORE
  -- and AFTER deliberately differ here -- a symmetric fixture would round-trip a
  -- codec that swapped them.
  Spec.it s "MkClassLevelChange, every key" $
    CommonSpec.assertCodec
      s
      ClassLevelChange.codec
      ( ClassLevelChange.MkClassLevelChange
          { ClassLevelChange.object = ObjectId.MkObjectId 1,
            ClassLevelChange.before = ClassLevel.MkClassLevel 1,
            ClassLevelChange.after = ClassLevel.MkClassLevel 3
          }
      )
      " {\"object\":1,\"before\":1,\"after\":3} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ClassLevelChange.codec
