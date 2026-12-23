{-# LANGUAGE Safe #-}

module Parun.Codec.TapPermanentsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.TapPermanents as TapPermanents
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TapPermanents as TapPermanents
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.Trait as Trait

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (TapPermanents.TapPermanents Keyword.Keyword)
codec = TapPermanents.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TapPermanents" $ do
  -- Springleaf Drum's one creature. The count is HOW MANY, matched exactly --
  -- the key name is where this differs from TapForTotalPower's threshold.
  Spec.it s "MkTapPermanents" $
    CommonSpec.assertCodec
      s
      codec
      ( TapPermanents.MkTapPermanents
          { TapPermanents.count = CostAmount.Fixed 1,
            TapPermanents.whichPermanents = Filter.HasCardType CardType.Creature,
            TapPermanents.sharing = Nothing,
            TapPermanents.becoming = TapState.Tapped
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Weight of Conscience's pair, which must share a creature type (CR 205.3m).
  Spec.it s "sharing" $
    CommonSpec.assertCodec
      s
      codec
      ( TapPermanents.MkTapPermanents
          { TapPermanents.count = CostAmount.Fixed 2,
            TapPermanents.whichPermanents = Filter.HasCardType CardType.Creature,
            TapPermanents.sharing = Just Trait.CreatureType,
            TapPermanents.becoming = TapState.Tapped
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":2},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"sharing\":{\"type\":\"CreatureType\"}} "
  -- Explosive Singularity's "tap any number", announced at CR 601.2b.
  Spec.it s "Announced" $
    CommonSpec.assertCodec
      s
      codec
      ( TapPermanents.MkTapPermanents
          { TapPermanents.count = CostAmount.Announced (SlotName.MkSlotName (Text.pack "X")),
            TapPermanents.whichPermanents = Filter.HasCardType CardType.Creature,
            TapPermanents.sharing = Nothing,
            TapPermanents.becoming = TapState.Tapped
          }
      )
      " {\"count\":{\"type\":\"Announced\",\"value\":\"X\"},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Benthic Explorers' "Untap a tapped land an opponent controls" (CR 701.26b).
  Spec.it s "becoming" $
    CommonSpec.assertCodec
      s
      codec
      ( TapPermanents.MkTapPermanents
          { TapPermanents.count = CostAmount.Fixed 1,
            TapPermanents.whichPermanents = Filter.HasCardType CardType.Land,
            TapPermanents.sharing = Nothing,
            TapPermanents.becoming = TapState.Untapped
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichPermanents\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"becoming\":\"Untapped\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
