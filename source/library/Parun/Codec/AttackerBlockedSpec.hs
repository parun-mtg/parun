{-# LANGUAGE Safe #-}

module Parun.Codec.AttackerBlockedSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttackerBlocked as AttackerBlocked
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttackerBlocked as AttackerBlocked
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttackerBlocked" $ do
  -- CR 509.1h's escape clause, where an effect makes a creature blocked by
  -- nobody: the empty set is the field's default, so neither key is written.
  Spec.it s "MkAttackerBlocked, blocked by no creatures at all" $
    CommonSpec.assertCodec
      s
      AttackerBlocked.codec
      ( AttackerBlocked.MkAttackerBlocked
          { AttackerBlocked.attacker = ObjectId.MkObjectId 1,
            AttackerBlocked.defender = PlayerId.MkPlayerId 1,
            AttackerBlocked.blockers = Set.empty
          }
      )
      " {\"attacker\":1,\"defender\":1} "
  -- CR 509.1h's ordinary road, carrying CR 508.5's defending player and CR
  -- 509.3e's blockers. Every value differs from every other, which is what catches
  -- a codec that read one key into another field.
  Spec.it s "MkAttackerBlocked, all three keys" $
    CommonSpec.assertCodec
      s
      AttackerBlocked.codec
      ( AttackerBlocked.MkAttackerBlocked
          { AttackerBlocked.attacker = ObjectId.MkObjectId 1,
            AttackerBlocked.defender = PlayerId.MkPlayerId 2,
            AttackerBlocked.blockers = Set.fromList [ObjectId.MkObjectId 3, ObjectId.MkObjectId 4]
          }
      )
      " {\"attacker\":1,\"defender\":2,\"blockers\":[3,4]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttackerBlocked.codec
