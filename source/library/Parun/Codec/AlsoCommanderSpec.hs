{-# LANGUAGE Safe #-}

module Parun.Codec.AlsoCommanderSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.AlsoCommander as AlsoCommander
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AlsoCommander as AlsoCommander
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AlsoCommander" $ do
  Spec.it s "a filter alone" $
    CommonSpec.assertCodec s AlsoCommander.codec (AlsoCommander.MkAlsoCommander (Filter.HasSubtype (Subtype.Listed ListedSubtype.Ral)) Nothing False) " {\"matching\":{\"type\":\"HasSubtype\",\"value\":\"Ral\"}} "
  Spec.it s "a colour identity's size (Barce, Friend Finder)" $
    CommonSpec.assertCodec s AlsoCommander.codec (AlsoCommander.MkAlsoCommander (Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary)) (Just 1) False) " {\"matching\":{\"type\":\"HasSupertype\",\"value\":\"Legendary\"},\"maximumIdentity\":1} "
  Spec.it s "one that becomes legendary (Wizard from Beyond)" $
    CommonSpec.assertCodec s AlsoCommander.codec (AlsoCommander.MkAlsoCommander (Filter.HasCardType CardType.Creature) Nothing True) " {\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"becomesLegendary\":true} "
