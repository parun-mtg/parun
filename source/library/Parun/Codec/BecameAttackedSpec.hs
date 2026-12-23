{-# LANGUAGE Safe #-}

module Parun.Codec.BecameAttackedSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.BecameAttacked as BecameAttacked
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BecameAttacked as BecameAttacked
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.BecameAttacked" $ do
  -- CR 508.3e's pair: who declared, and what they sent creatures at.
  Spec.it s "MkBecameAttacked, every key" $
    CommonSpec.assertCodec
      s
      BecameAttacked.codec
      ( BecameAttacked.MkBecameAttacked
          { BecameAttacked.attacker = PlayerId.MkPlayerId 1,
            BecameAttacked.target = AttackTarget.OfPlayer (PlayerId.MkPlayerId 2)
          }
      )
      " {\"attacker\":1,\"target\":{\"type\":\"OfPlayer\",\"value\":2}} "
  -- CR 508.1b's other targets ride the same field, which is why CR 508.3e's arm
  -- has to narrow to OfPlayer rather than take any BecameAttacked it sees.
  Spec.it s "a planeswalker target" $
    CommonSpec.assertCodec
      s
      BecameAttacked.codec
      ( BecameAttacked.MkBecameAttacked
          { BecameAttacked.attacker = PlayerId.MkPlayerId 3,
            BecameAttacked.target = AttackTarget.OfPlaneswalker (ObjectId.MkObjectId 6)
          }
      )
      " {\"attacker\":3,\"target\":{\"type\":\"OfPlaneswalker\",\"value\":6}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s BecameAttacked.codec
