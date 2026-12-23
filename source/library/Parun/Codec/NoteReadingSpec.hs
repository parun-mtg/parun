{-# LANGUAGE Safe #-}

module Parun.Codec.NoteReadingSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.NoteReading as NoteReading
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.NoteReading as NoteReading
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NoteReading" $ do
  Spec.it s "Latest" $ Common.assertCodec s NoteReading.codec NoteReading.Latest " {\"type\":\"Latest\"} "
  Spec.it s "TotalFor" $ Common.assertCodec s NoteReading.codec (NoteReading.TotalFor (PlayerRef.Relative PlayerRelation.You)) " {\"type\":\"TotalFor\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "GreatestThisTurn" $ Common.assertCodec s NoteReading.codec NoteReading.GreatestThisTurn " {\"type\":\"GreatestThisTurn\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s NoteReading.codec
