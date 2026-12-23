{-# LANGUAGE Safe #-}

module Parun.Codec.PastRollSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PastRoll as PastRoll
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PastRoll as PastRoll
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.Source as Source

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PastRoll" $ do
  Spec.it s "MkPastRoll" $
    CommonSpec.assertCodec
      s
      PastRoll.codec
      ( PastRoll.MkPastRoll
          { PastRoll.ability = Source.OfCard (PrintingId.MkPrintingId 2),
            PastRoll.resolution = ObjectId.MkObjectId 5,
            PastRoll.roller = PlayerId.MkPlayerId 1,
            PastRoll.total = 7
          }
      )
      " {\"ability\":{\"type\":\"OfCard\",\"value\":2},\"resolution\":5,\"roller\":1,\"total\":7} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PastRoll.codec
