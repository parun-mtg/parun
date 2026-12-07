{-# LANGUAGE Safe #-}

module Parun.Web.CardSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Card as Web.Card

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Card" $ do
  let cast = ObjectId.MkObjectId 3
      spell = ObjectId.MkObjectId 4
      permanent = ObjectId.MkObjectId 5
      move departed object from to = LoggedEvent.MkLoggedEvent EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed object from to) ProjectedCharacteristicsSpec.testCharacteristics))
      view = PlayerViewSpec.testView

  Spec.describe s "movedFrom" $ do
    Spec.it s "names the object a witnessed move left behind" $ do
      let seen = view {PlayerView.witnessed = [move cast spell Zone.Hand Zone.Stack, move spell permanent Zone.Stack Zone.Battlefield]}
      Spec.assertEqWith s "spell" (Web.Card.movedFrom seen spell) (Just cast)
      Spec.assertEqWith s "permanent" (Web.Card.movedFrom seen permanent) (Just spell)
      Spec.assertEqWith s "first" (Web.Card.movedFrom seen cast) Nothing

    Spec.it s "reads last turn's log too" $ do
      let seen = view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = [move cast spell Zone.Hand Zone.Stack]}
      Spec.assertEq s (Web.Card.movedFrom seen spell) (Just cast)

    Spec.it s "names nothing for a move the seat did not witness" $ do
      Spec.assertEq s (Web.Card.movedFrom view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = []} spell) Nothing
