{-# LANGUAGE Safe #-}

module Parun.Codec.SpellWasCopiedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SpellWasCopied as SpellWasCopied
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SpellWasCopied as SpellWasCopied

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SpellWasCopied" $ do
  Spec.it s "MkSpellWasCopied, both keys" $
    CommonSpec.assertCodec
      s
      SpellWasCopied.codec
      ( SpellWasCopied.MkSpellWasCopied
          { SpellWasCopied.player = PlayerId.MkPlayerId 1,
            SpellWasCopied.copy = ObjectId.MkObjectId 2
          }
      )
      " {\"player\":1,\"copy\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SpellWasCopied.codec
