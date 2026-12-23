{-# LANGUAGE Safe #-}

module Parun.Codec.CardsFromHandSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CardsFromHand as CardsFromHand
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardsFromHand as CardsFromHand
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Trait as Trait

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (CardsFromHand.CardsFromHand Keyword.Keyword)
codec = CardsFromHand.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CardsFromHand" $ do
  -- CR 406.2 as a cost: Cadaverous Bloom exiles one card from your hand.
  Spec.it s "Fixed" $
    CommonSpec.assertCodec
      s
      codec
      ( CardsFromHand.MkCardsFromHand
          { CardsFromHand.count = ObjectCount.Exactly (CostAmount.Fixed 1),
            CardsFromHand.whichCards = Filter.And [],
            CardsFromHand.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- CR 601.2b: March of Wretched Sorrow's "any number of black cards".
  Spec.it s "Announced" $
    CommonSpec.assertCodec
      s
      codec
      ( CardsFromHand.MkCardsFromHand
          { CardsFromHand.count = ObjectCount.Exactly (CostAmount.Announced (SlotName.MkSlotName (Text.pack "exiled"))),
            CardsFromHand.whichCards = Filter.HasColor Color.Black,
            CardsFromHand.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Announced\",\"value\":\"exiled\"},\"whichCards\":{\"type\":\"HasColor\",\"value\":\"Black\"}} "
  -- CR 701.20a: Sasaya, Orochi Ascendant's "Reveal your hand".
  Spec.it s "Every" $
    CommonSpec.assertCodec
      s
      codec
      ( CardsFromHand.MkCardsFromHand
          { CardsFromHand.count = ObjectCount.Every,
            CardsFromHand.whichCards = Filter.And [],
            CardsFromHand.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Every\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- CR 105.2: Illuminated Folio's "two cards from your hand that share a color".
  Spec.it s "Sharing" $
    CommonSpec.assertCodec
      s
      codec
      ( CardsFromHand.MkCardsFromHand
          { CardsFromHand.count = ObjectCount.Exactly (CostAmount.Fixed 2),
            CardsFromHand.whichCards = Filter.And [],
            CardsFromHand.sharing = Just Trait.Color
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":2},\"sharing\":{\"type\":\"Color\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
