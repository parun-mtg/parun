{-# LANGUAGE Safe #-}

module Parun.Codec.RollTotalsThisTurnSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.RollTotalsThisTurn as RollTotalsThisTurn
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RollTotalsThisTurn as RollTotalsThisTurn

-- | Instantiated at 'Quantity.Quantity', as Parun.Codec.Quantity does.
codec :: Codec.Codec (RollTotalsThisTurn.RollTotalsThisTurn Quantity.Quantity)
codec = RollTotalsThisTurn.codec Quantity.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RollTotalsThisTurn" $ do
  Spec.it s "MkRollTotalsThisTurn" $
    CommonSpec.assertCodec
      s
      codec
      ( RollTotalsThisTurn.MkRollTotalsThisTurn
          { RollTotalsThisTurn.roller = PlayerRef.Relative PlayerRelation.You,
            RollTotalsThisTurn.total = Quantity.Literal 7
          }
      )
      " {\"roller\":{\"type\":\"Relative\",\"value\":\"You\"},\"total\":{\"type\":\"Literal\",\"value\":7}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
