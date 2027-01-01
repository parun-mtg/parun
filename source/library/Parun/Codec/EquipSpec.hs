{-# LANGUAGE Safe #-}

module Parun.Codec.EquipSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Equip as Equip
import qualified Parun.Codec.EquipTarget as EquipTarget
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.EquipTarget as EquipTarget
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Subtype as Subtype

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (Equip.Equip Keyword.Keyword)
codec = Equip.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Equip" $ do
  -- CR 702.6a: plain equip, so quality is Nothing and the target is elided.
  Spec.it s "MkEquip" $
    CommonSpec.assertCodec
      s
      codec
      ( Equip.MkEquip
          { Equip.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 3]), Cost.components = []},
            Equip.costChoices = [],
            Equip.definedX = Nothing,
            Equip.quality = Nothing,
            Equip.target = EquipTarget.Creature,
            Equip.timesEachTurn = Nothing
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":3}]},\"quality\":null} "
  -- CR 107.3c: Bludgeon Brawl's "equip {X} ... where X is that artifact's mana
  -- value".
  Spec.it s "MkEquip with a defined X" $
    CommonSpec.assertCodec
      s
      codec
      ( Equip.MkEquip
          { Equip.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Variable]), Cost.components = []},
            Equip.costChoices = [],
            Equip.definedX = Just Measure.ManaValue,
            Equip.quality = Nothing,
            Equip.target = EquipTarget.Creature,
            Equip.timesEachTurn = Nothing
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Variable\"}]},\"definedX\":\"ManaValue\",\"quality\":null} "
  -- CR 702.6c: Dúnedain Blade's "Equip Human {1}".
  Spec.it s "MkEquip with a quality" $
    CommonSpec.assertCodec
      s
      codec
      ( Equip.MkEquip
          { Equip.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.components = []},
            Equip.costChoices = [],
            Equip.definedX = Nothing,
            Equip.quality = Just (Filter.HasSubtype (Subtype.Listed ListedSubtype.Human)),
            Equip.target = EquipTarget.Creature,
            Equip.timesEachTurn = Nothing
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"quality\":{\"type\":\"HasSubtype\",\"value\":\"Human\"}} "
  -- CR 702.6e: Luxior, Giada's Gift's "Equip planeswalker {1}".
  Spec.it s "MkEquip onto a planeswalker" $
    CommonSpec.assertCodec
      s
      codec
      ( Equip.MkEquip
          { Equip.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]), Cost.components = []},
            Equip.costChoices = [],
            Equip.definedX = Nothing,
            Equip.quality = Nothing,
            Equip.target = EquipTarget.Planeswalker,
            Equip.timesEachTurn = Nothing
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":1}]},\"quality\":null,\"target\":\"Planeswalker\"} "
  -- CR 602.5b: Leather Armor's "Equip {0}. Activate only once each turn."
  Spec.it s "MkEquip limited each turn" $
    CommonSpec.assertCodec
      s
      codec
      ( Equip.MkEquip
          { Equip.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 0]), Cost.components = []},
            Equip.costChoices = [],
            Equip.definedX = Nothing,
            Equip.quality = Nothing,
            Equip.target = EquipTarget.Creature,
            Equip.timesEachTurn = Just 1
          }
      )
      " {\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":0}]},\"quality\":null,\"timesEachTurn\":1} "
  -- Arm.enum derives the target's arms from the type, so this is what would
  -- catch two constructors that encode alike.
  Spec.it s "round trips every target" $ CommonSpec.assertEnumCodec s EquipTarget.codec
  -- CR 602.2b: a choice inside the cost, Bloodthorn Flail's shape.
  Spec.it s "MkEquip with a cost choice" $
    CommonSpec.assertCodec
      s
      codec
      ( Equip.MkEquip
          { Equip.cost = Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = []},
            Equip.costChoices =
              [ Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 3]), Cost.components = []}
                  :| [Cost.MkCost {Cost.mana = Just (ManaCost.MkManaCost []), Cost.components = [CostComponent.TapThis]}]
              ],
            Equip.definedX = Nothing,
            Equip.quality = Nothing,
            Equip.target = EquipTarget.Creature,
            Equip.timesEachTurn = Nothing
          }
      )
      " {\"cost\":{\"mana\":[]},\"costChoices\":[[{\"mana\":[{\"type\":\"Generic\",\"value\":3}]},{\"mana\":[],\"components\":[{\"type\":\"TapThis\"}]}]],\"quality\":null} "
