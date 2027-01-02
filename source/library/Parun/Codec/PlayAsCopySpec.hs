{-# LANGUAGE Safe #-}

module Parun.Codec.PlayAsCopySpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayAsCopy as PlayAsCopy
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CopiedFrom as CopiedFrom
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayedAs as PlayedAs
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayAsCopy" $ do
  Spec.it s "MkPlayAsCopy" $
    CommonSpec.assertCodec
      s
      PlayAsCopy.codec
      (PlayAsCopy.MkPlayAsCopy (Filter.HasCardType CardType.Instant) (Filter.ProducesColorOf (SlotName.MkSlotName (Text.pack "thatPlayedLand"))) CopiedFrom.OracleReference PlayedAs.LandAtRandom PermissionLimit.Unlimited)
      " {\"cards\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"original\":{\"type\":\"ProducesColorOf\",\"value\":\"thatPlayedLand\"},\"playedAs\":\"LandAtRandom\"} "
  Spec.it s "MkPlayAsCopy, limited" $
    CommonSpec.assertCodec
      s
      PlayAsCopy.codec
      (PlayAsCopy.MkPlayAsCopy (Filter.HasCardType CardType.Instant) (Filter.HasCardType CardType.Sorcery) CopiedFrom.OracleReference PlayedAs.SpellNamed PermissionLimit.OnceEachTurn)
      " {\"cards\":{\"type\":\"HasCardType\",\"value\":\"Instant\"},\"original\":{\"type\":\"HasCardType\",\"value\":\"Sorcery\"},\"playedAs\":\"SpellNamed\",\"limit\":\"OnceEachTurn\"} "
  Spec.it s "MkPlayAsCopy, of a card in the game" $
    CommonSpec.assertCodec
      s
      PlayAsCopy.codec
      (PlayAsCopy.MkPlayAsCopy Filter.IsSource Filter.IsCommander CopiedFrom.TheGame PlayedAs.SpellOfChoice PermissionLimit.Unlimited)
      " {\"cards\":{\"type\":\"IsSource\"},\"original\":{\"type\":\"IsCommander\"},\"copiedFrom\":\"TheGame\",\"playedAs\":\"SpellOfChoice\"} "
