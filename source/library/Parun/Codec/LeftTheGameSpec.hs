{-# LANGUAGE Safe #-}

module Parun.Codec.LeftTheGameSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LeftTheGame as LeftTheGame
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GameExit as GameExit
import qualified Parun.Types.LeftTheGame as LeftTheGame
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LeftTheGame" $ do
  -- CR 730.4a: a card a subgame took out of a main-game graveyard.
  Spec.it s "MkLeftTheGame, every key" $
    CommonSpec.assertCodec
      s
      LeftTheGame.codec
      ( LeftTheGame.MkLeftTheGame
          { LeftTheGame.object = ObjectId.MkObjectId 7,
            LeftTheGame.from = Zone.Graveyard,
            LeftTheGame.cause = GameExit.IntoSubgame,
            LeftTheGame.revealed = True
          }
      )
      " {\"object\":7,\"from\":\"Graveyard\",\"cause\":\"IntoSubgame\",\"revealed\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LeftTheGame.codec
