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
  Spec.it s "Evoke takes off a mana cost" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      (CostKeyword.Evoke (ManaCost.MkManaCost [ManaSymbol.Generic 3]))
      " {\"Evoke\":[{\"type\":\"Generic\",\"value\":3}]} "
  Spec.it s "Spectacle takes off a mana cost" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      (CostKeyword.Spectacle (ManaCost.MkManaCost [ManaSymbol.Generic 2]))
      " {\"Spectacle\":[{\"type\":\"Generic\",\"value\":2}]} "
  Spec.it s "Scavenge" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      CostKeyword.Scavenge
      " \"Scavenge\" "
  Spec.it s "Equip" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      CostKeyword.Equip
      " \"Equip\" "
  Spec.it s "Fossilize takes off a mana cost" $
    CommonSpec.assertCodec
      s
      CostKeyword.codec
      (CostKeyword.Fossilize (ManaCost.MkManaCost [ManaSymbol.Generic 2]))
      " {\"Fossilize\":[{\"type\":\"Generic\",\"value\":2}]} "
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
