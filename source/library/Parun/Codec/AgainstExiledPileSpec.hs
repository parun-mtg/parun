{-# LANGUAGE Safe #-}

module Parun.Codec.AgainstExiledPileSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AgainstExiledPile as AgainstExiledPile
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Quantity as Quantity

-- | Instantiated at 'Quantity.Quantity', the only concrete instantiation
-- anywhere: 'Parun.Codec.Quantity' passes its own recursive codec in.
codec :: Codec.Codec (AgainstExiledPile.AgainstExiledPile Quantity.Quantity)
codec = AgainstExiledPile.codec Quantity.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AgainstExiledPile" $ do
  Spec.it s "MkAgainstExiledPile" $
    CommonSpec.assertCodec
      s
      codec
      AgainstExiledPile.MkAgainstExiledPile {AgainstExiledPile.pile = ExiledPile.CraftMaterials, AgainstExiledPile.filter = Filter.And [], AgainstExiledPile.quantity = Quantity.Measure Measure.Power}
      " {\"pile\":{\"type\":\"CraftMaterials\"},\"quantity\":{\"type\":\"Measure\",\"value\":\"Power\"}} "
  Spec.it s "filter" $
    CommonSpec.assertCodec
      s
      codec
      AgainstExiledPile.MkAgainstExiledPile {AgainstExiledPile.pile = ExiledPile.OwnAbilities, AgainstExiledPile.filter = Filter.HasCardType CardType.Creature, AgainstExiledPile.quantity = Quantity.Measure Measure.Power}
      " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"pile\":{\"type\":\"OwnAbilities\"},\"quantity\":{\"type\":\"Measure\",\"value\":\"Power\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
