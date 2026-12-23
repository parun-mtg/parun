{-# LANGUAGE Safe #-}

module Parun.Codec.CostKeywordSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostKeyword as CostKeyword
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.OwnPrice as OwnPrice

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostKeyword" $ do
  Spec.it s "Scavenge" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      CostKeyword.Scavenge
      " \"Scavenge\" "
  Spec.it s "Unearth" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      CostKeyword.Unearth
      " \"Unearth\" "
  Spec.it s "BeamMeUp restricting no creature" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      (CostKeyword.BeamMeUp Nothing)
      " \"BeamMeUp\" "
  -- Scotty, Miracle Worker's "Scotty can't be beamed up to cast a spell this way".
  Spec.it s "BeamMeUp restricting its granter" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      (CostKeyword.BeamMeUp (Just Filter.IsSource))
      " {\"BeamMeUp\":{\"type\":\"IsSource\"}} "
  -- Aminatou, Veil Piercer's "its mana cost reduced by {4}".
  Spec.it s "Miracle reduced by an amount" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      (CostKeyword.Miracle (ManaCost.MkManaCost [ManaSymbol.Generic 4]))
      " {\"Miracle\":[{\"type\":\"Generic\",\"value\":4}]} "
  -- Sliver Gravemother's "encore {X}, where X is its mana value".
  Spec.it s "Encore at the mana value" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      (CostKeyword.Encore OwnPrice.ManaValue)
      " {\"Encore\":\"ManaValue\"} "
  -- Confession Dial's "plus exile three other cards from your graveyard".
  Spec.it s "Escape plus exiled cards" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      (CostKeyword.Escape 3)
      " {\"Escape\":3} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CostKeyword.codec
