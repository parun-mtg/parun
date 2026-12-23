{-# LANGUAGE Safe #-}

module Parun.Codec.TurnedUpOffDeckSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TurnedUpOffDeck as TurnedUpOffDeck
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.TurnedUpOffDeck as TurnedUpOffDeck

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TurnedUpOffDeck" $ do
  Spec.it s "keys the deck, the player and the card" $
    CommonSpec.assertCodec
      s
      TurnedUpOffDeck.codec
      (TurnedUpOffDeck.MkTurnedUpOffDeck SideDeck.Scheme (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) Set.empty)
      " {\"card\":7,\"deck\":\"Scheme\",\"player\":1} "
  Spec.it s "keys the cards planeswalked away from" $
    CommonSpec.assertCodec
      s
      TurnedUpOffDeck.codec
      (TurnedUpOffDeck.MkTurnedUpOffDeck SideDeck.Planar (PlayerId.MkPlayerId 1) (ObjectId.MkObjectId 7) (Set.fromList [ObjectId.MkObjectId 3, ObjectId.MkObjectId 5]))
      " {\"awayFrom\":[3,5],\"card\":7,\"deck\":\"Planar\",\"player\":1} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TurnedUpOffDeck.codec
