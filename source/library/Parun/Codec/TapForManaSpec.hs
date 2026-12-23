{-# LANGUAGE Safe #-}

module Parun.Codec.TapForManaSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TapForMana as TapForMana
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.TapForMana as TapForMana

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TapForMana" $ do
  -- Piracy's: lands, and "spend this mana only to cast spells".
  Spec.it s "a restricted permission" $
    CommonSpec.assertCodec
      s
      TapForMana.codec
      ( TapForMana.MkTapForMana
          { TapForMana.permanents = Filter.HasCardType CardType.Land,
            TapForMana.restriction = Just (ManaRestriction.onlyCasts (Filter.And []))
          }
      )
      " {\"permanents\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"restriction\":{\"casts\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "omits an absent restriction" $
    CommonSpec.assertCodec
      s
      TapForMana.codec
      (TapForMana.MkTapForMana {TapForMana.permanents = Filter.HasCardType CardType.Land, TapForMana.restriction = Nothing})
      " {\"permanents\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s TapForMana.codec
