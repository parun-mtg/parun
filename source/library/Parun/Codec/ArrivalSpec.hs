{-# LANGUAGE Safe #-}

module Parun.Codec.ArrivalSpec where

import qualified Data.Sequence as Seq
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Arrival as Arrival
import qualified Parun.Codec.ArrivalEnd as ArrivalEnd
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Arrival as Arrival
import qualified Parun.Types.ArrivalEnd as ArrivalEnd
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Arrival" $ do
  Spec.it s "a melded pair at the bottom of a library" $
    CommonSpec.assertCodec
      s
      Arrival.codec
      Arrival.MkArrival
        { Arrival.owner = PlayerId.MkPlayerId 1,
          Arrival.end = ArrivalEnd.IntoLibrary LibraryPosition.Bottom,
          Arrival.cards = Seq.fromList [ObjectId.MkObjectId 7, ObjectId.MkObjectId 4]
        }
      " {\"cards\":[7,4],\"end\":{\"type\":\"IntoLibrary\",\"value\":\"Bottom\"},\"owner\":1} "
  Spec.it s "one card onto a graveyard" $
    CommonSpec.assertCodec
      s
      Arrival.codec
      Arrival.MkArrival
        { Arrival.owner = PlayerId.MkPlayerId 2,
          Arrival.end = ArrivalEnd.OntoGraveyard,
          Arrival.cards = Seq.singleton (ObjectId.MkObjectId 9)
        }
      " {\"cards\":[9],\"end\":{\"type\":\"OntoGraveyard\"},\"owner\":2} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Arrival.codec
  Spec.it s "ArrivalEnd has a schema" $
    CommonSpec.assertHasSchema s ArrivalEnd.codec
