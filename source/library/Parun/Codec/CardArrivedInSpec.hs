{-# LANGUAGE Safe #-}

module Parun.Codec.CardArrivedInSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardArrivedIn as CardArrivedIn
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardArrivedIn as CardArrivedIn
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CardArrivedIn" $ do
  -- The default: "from anywhere", which is the only shape the pool wrote before
  -- Dimir Strandcatcher, so the key is absent from the wire form rather than
  -- present and empty.
  Spec.it s "MkCardArrivedIn, no exclusion" $
    CommonSpec.assertCodec
      s
      CardArrivedIn.codec
      (CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Graveyard, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.ThisTurn})
      " {\"to\":\"Graveyard\"} "
  -- Asymmetric on purpose, Parun.Codec.MovedBetweenSpec's reason: both keys carry
  -- a Zone, so only a case whose destination and exclusion differ catches a
  -- codec that read one out of the other.
  Spec.it s "MkCardArrivedIn, an excluded origin" $
    CommonSpec.assertCodec
      s
      CardArrivedIn.codec
      (CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Graveyard, CardArrivedIn.excluding = Set.singleton Zone.Battlefield, CardArrivedIn.turn = WhichTurn.ThisTurn})
      " {\"excluding\":[\"Battlefield\"],\"to\":\"Graveyard\"} "
  -- Ephara, God of the Polis's "last turn".
  Spec.it s "MkCardArrivedIn, last turn" $
    CommonSpec.assertCodec
      s
      CardArrivedIn.codec
      (CardArrivedIn.MkCardArrivedIn {CardArrivedIn.to = Zone.Battlefield, CardArrivedIn.excluding = Set.empty, CardArrivedIn.turn = WhichTurn.LastTurn})
      " {\"to\":\"Battlefield\",\"turn\":\"LastTurn\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CardArrivedIn.codec
