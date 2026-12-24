{-# LANGUAGE Safe #-}

module Parun.Codec.TappedToPaySpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.TappedToPay as TappedToPay
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TappedToPay as TappedToPay
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TappedToPay" $ do
  Spec.it s "MkTappedToPay, every key" $
    CommonSpec.assertCodec
      s
      TappedToPay.codec
      ( TappedToPay.MkTappedToPay
          { TappedToPay.permanent = ObjectId.MkObjectId 7,
            TappedToPay.source = ObjectId.MkObjectId 9,
            TappedToPay.keyword = Just KeywordFamily.Teamwork,
            TappedToPay.snapshot =
              Just
                ObjectSnapshot.MkObjectSnapshot
                  { ObjectSnapshot.object = ObjectId.MkObjectId 7,
                    ObjectSnapshot.characteristics = ProjectedCharacteristicsSpec.testCharacteristics,
                    ObjectSnapshot.controller = Just (PlayerId.MkPlayerId 0),
                    ObjectSnapshot.owner = PlayerId.MkPlayerId 1,
                    ObjectSnapshot.zone = Zone.Battlefield,
                    ObjectSnapshot.home = Zone.Battlefield,
                    ObjectSnapshot.lapsedGrants = Set.empty
                  }
          }
      )
      ( " {\"keyword\":\"Teamwork\",\"permanent\":7,\"source\":9,\"snapshot\":{\"object\":7,\"characteristics\":"
          <> ProjectedCharacteristicsSpec.testCharacteristicsJson
          <> ",\"controller\":0,\"owner\":1,\"zone\":\"Battlefield\"}} "
      )
  Spec.it s "MkTappedToPay, no keyword or snapshot" $
    CommonSpec.assertCodec
      s
      TappedToPay.codec
      ( TappedToPay.MkTappedToPay
          { TappedToPay.permanent = ObjectId.MkObjectId 7,
            TappedToPay.source = ObjectId.MkObjectId 9,
            TappedToPay.keyword = Nothing,
            TappedToPay.snapshot = Nothing
          }
      )
      " {\"permanent\":7,\"source\":9} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TappedToPay.codec
