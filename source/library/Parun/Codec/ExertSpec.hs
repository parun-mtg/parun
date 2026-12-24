{-# LANGUAGE Safe #-}

module Parun.Codec.ExertSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Exert as Exert
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Exert as Exert
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PermanentAction as PermanentAction

codec :: Codec.Codec (Exert.Exert Keyword.Keyword)
codec = Exert.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Exert" $ do
  Spec.it s "plain" $ CommonSpec.assertCodec s codec Exert.plain " {} "
  -- CR 701.43d: Combat Celebrant's.
  Spec.it s "MkExert, both keys" $
    CommonSpec.assertCodec
      s
      codec
      ( Exert.MkExert
          { Exert.gate = Just (Filter.Not (Filter.ActedThisTurn PermanentAction.Exert)),
            Exert.linked = Just (AbilityName.MkAbilityName (Text.pack "when you do"))
          }
      )
      " {\"gate\":{\"type\":\"Not\",\"value\":{\"type\":\"ActedThisTurn\",\"value\":\"Exert\"}},\"linked\":\"when you do\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
