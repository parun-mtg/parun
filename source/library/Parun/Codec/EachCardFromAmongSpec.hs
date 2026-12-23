{-# LANGUAGE Safe #-}

module Parun.Codec.EachCardFromAmongSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EachCardFromAmong as EachCardFromAmong
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EachCardFromAmong as EachCardFromAmong
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EachCardFromAmong" $ do
  -- Mulch's "all land cards revealed this way": the slot names the group an
  -- earlier clause bound, and the Filter says which of its members are taken --
  -- every one of them, where ChosenCardFromAmong's identical pair says which one
  -- may be picked.
  Spec.it s "MkEachCardFromAmong, both keys" $
    CommonSpec.assertCodec
      s
      EachCardFromAmong.codec
      ( EachCardFromAmong.MkEachCardFromAmong
          { EachCardFromAmong.slot = SlotName.MkSlotName (Text.pack "revealed"),
            EachCardFromAmong.filter = Filter.HasCardType CardType.Land
          }
      )
      " {\"slot\":\"revealed\",\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EachCardFromAmong.codec
