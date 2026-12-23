{-# LANGUAGE Safe #-}

module Parun.Codec.AttachAllSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachAll as AttachAll
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttachAll as AttachAll
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectRef as ObjectRef

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachAll" $ do
  -- CR 701.3a: the movers are an ObjectRef and the one destination a Filter, so
  -- the two keys carry different kinds and both are required.
  Spec.it s "MkAttachAll, both keys" $
    CommonSpec.assertCodec
      s
      AttachAll.codec
      ( AttachAll.MkAttachAll
          { AttachAll.subjects = ObjectRef.EachMatching (Filter.HasCardType CardType.Artifact),
            AttachAll.destination = Filter.IsSource
          }
      )
      " {\"subjects\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}},\"destination\":{\"type\":\"IsSource\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttachAll.codec
