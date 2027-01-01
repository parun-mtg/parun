{-# LANGUAGE Safe #-}

module Parun.Codec.TextWordSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TextWord as TextWord
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextWord as TextWord

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TextWord" $ do
  Spec.it s "ColorWord" $
    CommonSpec.assertCodec
      s
      TextWord.codec
      (TextWord.ColorWord Color.Black)
      " {\"type\":\"Black\"} "
  Spec.it s "SubtypeWord" $
    CommonSpec.assertCodec
      s
      TextWord.codec
      (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Island))
      " {\"type\":\"Island\"} "
  Spec.it s "CardTypeWord" $
    CommonSpec.assertCodec
      s
      TextWord.codec
      (TextWord.CardTypeWord CardType.Sorcery)
      " {\"type\":\"Sorcery\"} "
  -- The untagged wire rests on no two families sharing a spelling, so every word
  -- of each must decode back to itself.
  Spec.it s "round trips every word" $ do
    let words_ = fmap TextWord.ColorWord [minBound ..] <> fmap TextWord.SubtypeWord Subtype.every <> fmap TextWord.CardTypeWord [minBound ..]
        tags = fmap TextWord.tagOf words_
    Spec.assertEqWith s "every tag is distinct" (Foldable.length tags) (Set.size (Set.fromList tags))
    Spec.assertEqWith s "every word decodes to itself" [] (List.filter (\w -> Codec.decode TextWord.codec (Codec.encode TextWord.codec w) /= Right w) words_)
