{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypesAreSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SubtypesAre as SubtypesAre
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Reference as Reference.Type
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.SubtypesAre as SubtypesAre.Type

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SubtypesAre" $ do
  Spec.it s "an object and its subtypes" $
    CommonSpec.assertCodec s SubtypesAre.codec (SubtypesAre.Type.MkSubtypesAre (Reference.Type.Labelled (Label.Type.MkLabel (Text.pack "piker"))) (Set.fromList [Subtype.Type.Listed ListedSubtype.Elf, Subtype.Type.Listed ListedSubtype.Warrior])) " {\"object\":\"$piker\",\"subtypes\":[\"Elf\",\"Warrior\"]} "
