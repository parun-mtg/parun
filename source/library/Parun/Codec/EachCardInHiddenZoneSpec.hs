{-# LANGUAGE Safe #-}

module Parun.Codec.EachCardInHiddenZoneSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EachCardInHiddenZone as EachCardInHiddenZone
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.ZoneScope as ZoneScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EachCardInHiddenZone" $ do
  -- Amnesia's discard: the hands a target slot names, narrowed by the card's own
  -- word (CR 109.2a).
  Spec.it s "a slot-named hand and a filter" $
    CommonSpec.assertCodec
      s
      EachCardInHiddenZone.codec
      ( EachCardInHiddenZone.MkEachCardInHiddenZone
          { EachCardInHiddenZone.zone = HiddenZone.Hand,
            EachCardInHiddenZone.scope = ZoneScope.InSlot (SlotName.MkSlotName (Text.pack "target")),
            EachCardInHiddenZone.filter = Just (Filter.Not (Filter.HasCardType CardType.Land))
          }
      )
      " {\"zone\":\"Hand\",\"scope\":{\"type\":\"InSlot\",\"value\":\"target\"},\"filter\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  -- Amnesia's reveal: the whole hand, so the key is omitted.
  Spec.it s "your hand, no filter, and the key is omitted" $
    CommonSpec.assertCodec
      s
      EachCardInHiddenZone.codec
      ( EachCardInHiddenZone.MkEachCardInHiddenZone
          { EachCardInHiddenZone.zone = HiddenZone.Hand,
            EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You),
            EachCardInHiddenZone.filter = Nothing
          }
      )
      " {\"zone\":\"Hand\",\"scope\":{\"type\":\"Scoped\",\"value\":{\"type\":\"You\"}}} "
  -- Caldera Breaker's "all Mountain cards from your library".
  Spec.it s "your library and a filter" $
    CommonSpec.assertCodec
      s
      EachCardInHiddenZone.codec
      ( EachCardInHiddenZone.MkEachCardInHiddenZone
          { EachCardInHiddenZone.zone = HiddenZone.Library,
            EachCardInHiddenZone.scope = ZoneScope.Scoped (PlayerScope.Related PlayerRelation.You),
            EachCardInHiddenZone.filter = Just (Filter.HasSubtype Subtype.Mountain)
          }
      )
      " {\"zone\":\"Library\",\"scope\":{\"type\":\"Scoped\",\"value\":{\"type\":\"You\"}},\"filter\":{\"type\":\"HasSubtype\",\"value\":\"Mountain\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EachCardInHiddenZone.codec
