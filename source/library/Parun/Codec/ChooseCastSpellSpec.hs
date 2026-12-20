{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseCastSpellSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChooseCastSpell as ChooseCastSpell
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChooseCastSpell as ChooseCastSpell
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChooseCastSpell" $ do
  Spec.it s "MkChooseCastSpell, a sorcery spell (Backdraft)" $
    Common.assertCodec
      s
      ChooseCastSpell.codec
      ( ChooseCastSpell.MkChooseCastSpell
          { ChooseCastSpell.filter = Filter.HasCardType CardType.Sorcery,
            ChooseCastSpell.player = SlotName.MkSlotName (Text.pack "caster"),
            ChooseCastSpell.spell = SlotName.MkSlotName (Text.pack "sorcery")
          }
      )
      " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Sorcery\"},\"player\":\"caster\",\"spell\":\"sorcery\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s ChooseCastSpell.codec
