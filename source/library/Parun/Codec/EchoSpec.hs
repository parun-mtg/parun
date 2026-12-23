{-# LANGUAGE Safe #-}

module Parun.Codec.EchoSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Echo as Echo
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Echo as Echo
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCount as KeywordCount
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (Echo.Echo Keyword.Keyword)
codec = Echo.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Echo" $ do
  -- CR 702.30a: a printed cost, so definedX is Nothing and left off the wire.
  Spec.it s "MkEcho" $
    CommonSpec.assertCodec
      s
      codec
      ( Echo.MkEcho
          { Echo.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1, ManaSymbol.Generic 1]), Cost.components = []},
            Echo.definedX = Nothing
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1},{\"type\":\"Generic\",\"value\":1}]}} "
  -- CR 107.3c: Volcano Hellion's "echo {X}, where X is your life total".
  Spec.it s "MkEcho, an X the text defines" $
    CommonSpec.assertCodec
      s
      codec
      ( Echo.MkEcho
          { Echo.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Variable]), Cost.components = []},
            Echo.definedX = Just (KeywordCount.LifeTotal (PlayerRef.Relative PlayerRelation.You))
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Variable\"}]},\"definedX\":{\"type\":\"LifeTotal\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
