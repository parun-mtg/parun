{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentWasSacrificedSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CastUnderWay as CastUnderWay
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PermanentWasSacrificed as PermanentWasSacrificed
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SacrificeCause as SacrificeCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermanentWasSacrificed" $ do
  -- CR 701.21a.
  Spec.it s "MkPermanentWasSacrificed, both keys" $
    CommonSpec.assertCodec
      s
      PermanentWasSacrificed.codec
      ( PermanentWasSacrificed.MkPermanentWasSacrificed
          { PermanentWasSacrificed.player = PlayerId.MkPlayerId 0,
            PermanentWasSacrificed.permanent = ObjectId.MkObjectId 1,
            PermanentWasSacrificed.cause = SacrificeCause.Ordinary,
            PermanentWasSacrificed.whileCasting = []
          }
      )
      " {\"player\":0,\"permanent\":1} "
  -- CR 702.82b.
  Spec.it s "MkPermanentWasSacrificed, devoured" $
    CommonSpec.assertCodec
      s
      PermanentWasSacrificed.codec
      ( PermanentWasSacrificed.MkPermanentWasSacrificed
          { PermanentWasSacrificed.player = PlayerId.MkPlayerId 0,
            PermanentWasSacrificed.permanent = ObjectId.MkObjectId 1,
            PermanentWasSacrificed.cause = SacrificeCause.Devour,
            PermanentWasSacrificed.whileCasting = []
          }
      )
      " {\"player\":0,\"permanent\":1,\"cause\":\"Devour\"} "
  -- CR 601.2.
  Spec.it s "MkPermanentWasSacrificed, while casting" $
    CommonSpec.assertCodec
      s
      PermanentWasSacrificed.codec
      ( PermanentWasSacrificed.MkPermanentWasSacrificed
          { PermanentWasSacrificed.player = PlayerId.MkPlayerId 0,
            PermanentWasSacrificed.permanent = ObjectId.MkObjectId 1,
            PermanentWasSacrificed.cause = SacrificeCause.Ordinary,
            PermanentWasSacrificed.whileCasting = [CastUnderWay.MkCastUnderWay {CastUnderWay.player = PlayerId.MkPlayerId 0, CastUnderWay.keywords = Set.empty}]
          }
      )
      " {\"player\":0,\"permanent\":1,\"whileCasting\":[{\"player\":0,\"keywords\":[]}]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PermanentWasSacrificed.codec
