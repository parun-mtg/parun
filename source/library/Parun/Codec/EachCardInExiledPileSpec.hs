{-# LANGUAGE Safe #-}

module Parun.Codec.EachCardInExiledPileSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EachCardInExiledPile" $ do
  Spec.it s "MkEachCardInExiledPile, a pile and a filter" $
    CommonSpec.assertCodec
      s
      EachCardInExiledPile.codec
      EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Just (Filter.HasCardType CardType.Creature), EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      " {\"pile\":{\"type\":\"OwnAbilities\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- The whole pile, which Parun.Types.Filter has no tautological arm to say.
  Spec.it s "MkEachCardInExiledPile, the whole of a named ability's pile" $
    CommonSpec.assertCodec
      s
      EachCardInExiledPile.codec
      EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OfAbility (AbilityName.MkAbilityName (Text.pack "warden")), EachCardInExiledPile.filter = Nothing, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      " {\"pile\":{\"type\":\"OfAbility\",\"value\":\"warden\"}} "
  -- Parallel Thoughts' "the top card of the pile you exiled".
  Spec.it s "MkEachCardInExiledPile, the top card of the pile" $
    CommonSpec.assertCodec
      s
      EachCardInExiledPile.codec
      EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Nothing, EachCardInExiledPile.top = True, EachCardInExiledPile.departed = False}
      " {\"pile\":{\"type\":\"OwnAbilities\"},\"top\":true} "
  -- The Book of Vile Darkness's "all triggered abilities of the exiled cards".
  Spec.it s "MkEachCardInExiledPile, the cards that have left exile too" $
    CommonSpec.assertCodec
      s
      EachCardInExiledPile.codec
      EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = Nothing, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = True}
      " {\"pile\":{\"type\":\"OwnAbilities\"},\"departed\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EachCardInExiledPile.codec
