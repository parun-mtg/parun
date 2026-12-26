{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardCardsSpec where

import qualified Data.Either as Either
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DiscardCards as DiscardCards
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DiscardCards as DiscardCards
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.Trait as Trait

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (DiscardCards.DiscardCards Keyword.Keyword)
codec = DiscardCards.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DiscardCards" $ do
  -- CR 601.2f as a cost that names a quality: Magmatic Insight discards one
  -- land card.
  Spec.it s "MkDiscardCards, a filter that names a quality" $
    CommonSpec.assertCodec
      s
      codec
      ( DiscardCards.MkDiscardCards
          { DiscardCards.count = ObjectCount.Exactly (CostAmount.Fixed 1),
            DiscardCards.whichCards = Filter.HasCardType CardType.Land,
            DiscardCards.selection = CardSelection.ByChoice,
            DiscardCards.sharing = Nothing,
            DiscardCards.differentIn = Set.empty
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichCards\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- Cathartic Reunion's "discard two cards", which names none.
  Spec.it s "MkDiscardCards, a filter that admits everything" $
    CommonSpec.assertCodec
      s
      codec
      ( DiscardCards.MkDiscardCards
          { DiscardCards.count = ObjectCount.Exactly (CostAmount.Fixed 2),
            DiscardCards.whichCards = Filter.And [],
            DiscardCards.selection = CardSelection.ByChoice,
            DiscardCards.sharing = Nothing,
            DiscardCards.differentIn = Set.empty
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":2},\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- Slate of Ancestry's "Discard your hand".
  Spec.it s "MkDiscardCards, every card in hand" $
    CommonSpec.assertCodec
      s
      codec
      ( DiscardCards.MkDiscardCards
          { DiscardCards.count = ObjectCount.Every,
            DiscardCards.whichCards = Filter.And [],
            DiscardCards.selection = CardSelection.ByChoice,
            DiscardCards.sharing = Nothing,
            DiscardCards.differentIn = Set.empty
          }
      )
      " {\"count\":{\"type\":\"Every\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- Coral Helm's "discard a card at random".
  Spec.it s "MkDiscardCards, at random" $
    CommonSpec.assertCodec
      s
      codec
      ( DiscardCards.MkDiscardCards
          { DiscardCards.count = ObjectCount.Exactly (CostAmount.Fixed 1),
            DiscardCards.whichCards = Filter.And [],
            DiscardCards.selection = CardSelection.AtRandom,
            DiscardCards.sharing = Nothing,
            DiscardCards.differentIn = Set.empty
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"selection\":\"AtRandom\",\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- Sphinx of the Chimes's "two nonland cards with the same name".
  Spec.it s "MkDiscardCards, sharing a name" $
    CommonSpec.assertCodec
      s
      codec
      ( DiscardCards.MkDiscardCards
          { DiscardCards.count = ObjectCount.Exactly (CostAmount.Fixed 2),
            DiscardCards.whichCards = Filter.Not (Filter.HasCardType CardType.Land),
            DiscardCards.selection = CardSelection.ByChoice,
            DiscardCards.sharing = Just Trait.Name,
            DiscardCards.differentIn = Set.empty
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":2},\"sharing\":{\"type\":\"Name\"},\"whichCards\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  -- Unprinted: a shared name on a whole-hand or random discard, so refused.
  -- CR 201.2b: Ormos, Archive Keeper's "three cards with different names".
  Spec.it s "MkDiscardCards, with different names" $
    CommonSpec.assertCodec
      s
      codec
      ( DiscardCards.MkDiscardCards
          { DiscardCards.count = ObjectCount.Exactly (CostAmount.Fixed 3),
            DiscardCards.whichCards = Filter.And [],
            DiscardCards.selection = CardSelection.ByChoice,
            DiscardCards.sharing = Nothing,
            DiscardCards.differentIn = Set.singleton DifferentIn.Names
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":3},\"whichCards\":{\"type\":\"And\",\"value\":[]},\"differentIn\":[\"Names\"]} "
  Spec.it s "rejects sharing" $ do
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Every\"},\"sharing\":{\"type\":\"Name\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure for every card"
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":2},\"selection\":\"AtRandom\",\"sharing\":{\"type\":\"Name\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure at random"
  Spec.it s "rejects differentIn" $ do
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Every\"},\"differentIn\":[\"Names\"],\"whichCards\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure for every card"
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":3},\"differentIn\":[\"Names\"],\"selection\":\"AtRandom\",\"whichCards\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure at random"
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":3},\"differentIn\":[\"Names\"],\"sharing\":{\"type\":\"Name\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure beside sharing"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
