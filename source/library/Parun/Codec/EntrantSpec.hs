{-# LANGUAGE Safe #-}

module Parun.Codec.EntrantSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Entrant as Entrant
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Entrant as Entrant.Type
import qualified Parun.Types.GraveyardOrder as GraveyardOrder
import qualified Parun.Types.Label as Label

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Entrant" $ do
  Spec.it s "works" $
    CommonSpec.assertCodec s Entrant.codec (Entrant.Type.MkEntrant (Label.MkLabel (Text.pack "alice")) [Text.pack "12 Grizzly Bears", Text.pack "8 Forest"] GraveyardOrder.Indifferent) "{\"name\":\"alice\",\"deck\":[\"12 Grizzly Bears\",\"8 Forest\"]}"
  Spec.it s "a graveyard order that matters" $
    CommonSpec.assertCodec s Entrant.codec (Entrant.Type.MkEntrant (Label.MkLabel (Text.pack "alice")) [Text.pack "20 Forest"] GraveyardOrder.Matters) "{\"name\":\"alice\",\"deck\":[\"20 Forest\"],\"graveyardOrder\":\"Matters\"}"
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Entrant.codec
