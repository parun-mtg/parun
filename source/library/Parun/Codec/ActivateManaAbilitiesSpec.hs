{-# LANGUAGE Safe #-}

module Parun.Codec.ActivateManaAbilitiesSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActivateManaAbilities as ActivateManaAbilities
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ActivateManaAbilities" $ do
  -- CR 605.3: the player the reference names activates a mana ability of each
  -- permanent they control that the filter matches -- Drain Power's "each land".
  Spec.it s "MkActivateManaAbilities, both keys" $
    CommonSpec.assertCodec
      s
      ActivateManaAbilities.codec
      ( ActivateManaAbilities.MkActivateManaAbilities
          { ActivateManaAbilities.filter = Filter.HasCardType CardType.Land,
            ActivateManaAbilities.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            ActivateManaAbilities.tapping = Nothing
          }
      )
      " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"player\":{\"type\":\"InSlot\",\"value\":\"target\"}} "
  -- CR 106.12: Trampled Lotus's "tap up to three".
  Spec.it s "MkActivateManaAbilities, tapping" $
    CommonSpec.assertCodec
      s
      ActivateManaAbilities.codec
      ( ActivateManaAbilities.MkActivateManaAbilities
          { ActivateManaAbilities.filter = Filter.HasCardType CardType.Land,
            ActivateManaAbilities.player = PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target")),
            ActivateManaAbilities.tapping = Just 3
          }
      )
      " {\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"player\":{\"type\":\"InSlot\",\"value\":\"target\"},\"tapping\":3} "
