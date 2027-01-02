{-# LANGUAGE Safe #-}

module Parun.Codec.CantSearchLibrariesSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CantSearchLibraries as CantSearchLibraries
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CantSearchLibraries as CantSearchLibraries
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CantSearchLibraries" $ do
  -- Leonin Arbiter's unqualified "players can't search libraries": no library
  -- narrowed and no cause narrowed.
  Spec.it s "MkCantSearchLibraries unqualified" $
    CommonSpec.assertCodec
      s
      CantSearchLibraries.codec
      CantSearchLibraries.MkCantSearchLibraries
        { CantSearchLibraries.library = PlayerScope.Related PlayerRelation.AnyPlayer,
          CantSearchLibraries.cause = PlayerScope.Related PlayerRelation.AnyPlayer,
          CantSearchLibraries.price = Nothing
        }
      " {\"library\":{\"type\":\"AnyPlayer\"},\"cause\":{\"type\":\"AnyPlayer\"}} "
  -- Ashiok, Dream Render: both axes narrowed to the prohibited player.
  Spec.it s "MkCantSearchLibraries narrowed on both axes" $
    CommonSpec.assertCodec
      s
      CantSearchLibraries.codec
      CantSearchLibraries.MkCantSearchLibraries
        { CantSearchLibraries.library = PlayerScope.Related PlayerRelation.You,
          CantSearchLibraries.cause = PlayerScope.Related PlayerRelation.You,
          CantSearchLibraries.price = Nothing
        }
      " {\"library\":{\"type\":\"You\"},\"cause\":{\"type\":\"You\"}} "
  -- The two fields hold the same type and the cases above give them the same
  -- value, so neither tells a swapped pair apart. This one does: no printing
  -- narrows the axes differently, and the case exists to pin which key is which.
  Spec.it s "MkCantSearchLibraries narrowed differently on each axis" $
    CommonSpec.assertCodec
      s
      CantSearchLibraries.codec
      CantSearchLibraries.MkCantSearchLibraries
        { CantSearchLibraries.library = PlayerScope.Related PlayerRelation.You,
          CantSearchLibraries.cause = PlayerScope.Related PlayerRelation.Opponent,
          CantSearchLibraries.price = Nothing
        }
      " {\"library\":{\"type\":\"You\"},\"cause\":{\"type\":\"Opponent\"}} "
  -- The Pleasant Taxer.
  Spec.it s "MkCantSearchLibraries with a price" $
    CommonSpec.assertCodec
      s
      CantSearchLibraries.codec
      CantSearchLibraries.MkCantSearchLibraries
        { CantSearchLibraries.library = PlayerScope.Related PlayerRelation.AnyPlayer,
          CantSearchLibraries.cause = PlayerScope.Related PlayerRelation.AnyPlayer,
          CantSearchLibraries.price = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])
        }
      " {\"library\":{\"type\":\"AnyPlayer\"},\"cause\":{\"type\":\"AnyPlayer\"},\"price\":[{\"type\":\"Generic\",\"value\":1}]} "
