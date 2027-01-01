{-# LANGUAGE Safe #-}

module Parun.Codec.NewWordSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.NewWord as NewWord
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextWord as TextWord

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NewWord" $ do
  -- The set is ascending and deduplicated on the wire, which Common.set's
  -- decoder additionally rejects a repeat for.
  Spec.it s "Another, its forbidden subtypes written in order" $
    CommonSpec.assertCodec
      s
      NewWord.codec
      (NewWord.Another (Set.fromList [TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Island), TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Forest)]))
      " {\"type\":\"Another\",\"value\":[{\"type\":\"Forest\"},{\"type\":\"Island\"}]} "
  Spec.it s "Exactly" $
    CommonSpec.assertCodec
      s
      NewWord.codec
      (NewWord.Exactly (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Vampire)))
      " {\"type\":\"Exactly\",\"value\":{\"type\":\"Vampire\"}} "
