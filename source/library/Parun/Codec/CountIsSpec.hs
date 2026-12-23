{-# LANGUAGE Safe #-}

module Parun.Codec.CountIsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CountIs as CountIs
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName.Type
import qualified Parun.Types.CountIs as CountIs.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Zone as Zone.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CountIs" $ do
  Spec.it s "the zone is a bare name" $
    CommonSpec.assertCodec
      s
      CountIs.codec
      (CountIs.Type.MkCountIs (Label.Type.MkLabel (Text.pack "bob")) Zone.Type.Graveyard (CardName.Type.MkCardName (Text.pack "Goblin Piker")) 2)
      " {\"player\":\"bob\",\"zone\":\"Graveyard\",\"card\":\"Goblin Piker\",\"count\":2} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s CountIs.codec
