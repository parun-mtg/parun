{-# LANGUAGE Safe #-}

module Parun.Codec.ManaRiderSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaRider as ManaRider
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaRider as ManaRider
import qualified Parun.Types.ManaRiderEffect as ManaRiderEffect

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaRider" $ do
  -- Boseiju, Who Shelters All: the condition written out, because the printing
  -- narrows which spells the rider is about.
  Spec.it s "a condition written on the wire" $
    CommonSpec.assertCodec
      s
      ManaRider.codec
      ManaRider.MkManaRider
        { ManaRider.condition = Filter.Or [Filter.HasCardType CardType.Instant, Filter.HasCardType CardType.Sorcery],
          ManaRider.effect = ManaRiderEffect.CantBeCountered
        }
      " {\"condition\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Instant\"},{\"type\":\"HasCardType\",\"value\":\"Sorcery\"}]},\"effect\":{\"type\":\"CantBeCountered\"}} "
  -- Delighted Halfling: no condition at all, which the codec reads as the
  -- trivial predicate and writes back as an absent key.
  Spec.it s "an absent condition is the trivial predicate" $
    CommonSpec.assertCodec
      s
      ManaRider.codec
      ManaRider.MkManaRider
        { ManaRider.condition = Filter.And [],
          ManaRider.effect = ManaRiderEffect.CantBeCountered
        }
      " {\"effect\":{\"type\":\"CantBeCountered\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ManaRider.codec
