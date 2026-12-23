{-# LANGUAGE Safe #-}

module Parun.Codec.SpellTallySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SpellTally as SpellTally
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SpellTally as SpellTally
import qualified Parun.Types.WhichTurn as WhichTurn

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SpellTally" $ do
  Spec.it s "this turn omits the turn" $
    CommonSpec.assertCodec
      s
      SpellTally.codec
      (SpellTally.MkSpellTally {SpellTally.player = PlayerRef.Candidate, SpellTally.turn = WhichTurn.ThisTurn})
      " {\"player\":{\"type\":\"Candidate\"}} "
  Spec.it s "last turn" $
    CommonSpec.assertCodec
      s
      SpellTally.codec
      (SpellTally.MkSpellTally {SpellTally.player = PlayerRef.Candidate, SpellTally.turn = WhichTurn.LastTurn})
      " {\"player\":{\"type\":\"Candidate\"},\"turn\":\"LastTurn\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SpellTally.codec
