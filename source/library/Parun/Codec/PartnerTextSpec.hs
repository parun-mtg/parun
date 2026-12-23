{-# LANGUAGE Safe #-}

module Parun.Codec.PartnerTextSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PartnerText as PartnerText
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PartnerText as PartnerText

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PartnerText" $ do
  Spec.it s "FriendsForever" $
    CommonSpec.assertCodec
      s
      PartnerText.codec
      PartnerText.FriendsForever
      " \"FriendsForever\" "

  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PartnerText.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PartnerText.codec
