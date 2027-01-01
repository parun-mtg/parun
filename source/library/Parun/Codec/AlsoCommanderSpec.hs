{-# LANGUAGE Safe #-}

module Parun.Codec.AlsoCommanderSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AlsoCommander as AlsoCommander
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AlsoCommander as AlsoCommander
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AlsoCommander" $ do
  Spec.it s "a subtype" $
    CommonSpec.assertCodec s AlsoCommander.codec (AlsoCommander.MkAlsoCommander (Set.singleton (Subtype.Listed ListedSubtype.Ral)) Set.empty Set.empty) " {\"subtypes\":[\"Ral\"]} "
  Spec.it s "a name" $
    CommonSpec.assertCodec s AlsoCommander.codec (AlsoCommander.MkAlsoCommander Set.empty (Set.singleton (CardName.MkCardName (Text.pack "King Tiro of Meletis"))) Set.empty) " {\"names\":[\"King Tiro of Meletis\"]} "
  Spec.it s "a subtype with a supertype (The Knight of Land Drops)" $
    CommonSpec.assertCodec s AlsoCommander.codec (AlsoCommander.MkAlsoCommander (Set.singleton (Subtype.Listed ListedSubtype.Knight)) Set.empty (Set.singleton (Supertype.Listed ListedSupertype.Legendary))) " {\"subtypes\":[\"Knight\"],\"supertypes\":[\"Legendary\"]} "
