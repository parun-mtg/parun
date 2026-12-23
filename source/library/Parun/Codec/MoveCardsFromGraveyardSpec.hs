{-# LANGUAGE Safe #-}

module Parun.Codec.MoveCardsFromGraveyardSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.MoveCardsFromGraveyard as MoveCardsFromGraveyard
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Trait as Trait

-- | Instantiated at 'Keyword.Keyword', the only concrete instantiation anywhere
-- in the pool.
codec :: Codec.Codec (MoveCardsFromGraveyard.MoveCardsFromGraveyard Keyword.Keyword)
codec = MoveCardsFromGraveyard.codec Keyword.codec

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MoveCardsFromGraveyard" $ do
  -- CR 406.2 as a cost: Headless Skaab exiles one creature card from your graveyard.
  Spec.it s "MkMoveCardsFromGraveyard" $
    CommonSpec.assertCodec
      s
      codec
      ( MoveCardsFromGraveyard.MkMoveCardsFromGraveyard
          { MoveCardsFromGraveyard.count = ObjectCount.Exactly (CostAmount.Fixed 1),
            MoveCardsFromGraveyard.whichCards = Filter.HasCardType CardType.Creature,
            MoveCardsFromGraveyard.destination = CostDestination.Exile,
            MoveCardsFromGraveyard.players = PlayerScope.Related PlayerRelation.You,
            MoveCardsFromGraveyard.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"whichCards\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Gorex, the Tombshell's "any number", announced at CR 601.2b.
  Spec.it s "Announced" $
    CommonSpec.assertCodec
      s
      codec
      ( MoveCardsFromGraveyard.MkMoveCardsFromGraveyard
          { MoveCardsFromGraveyard.count = ObjectCount.Exactly (CostAmount.Announced (SlotName.MkSlotName (Text.pack "X"))),
            MoveCardsFromGraveyard.whichCards = Filter.HasCardType CardType.Creature,
            MoveCardsFromGraveyard.destination = CostDestination.Exile,
            MoveCardsFromGraveyard.players = PlayerScope.Related PlayerRelation.You,
            MoveCardsFromGraveyard.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Announced\",\"value\":\"X\"},\"whichCards\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Grip of Amnesia's "all cards from their graveyard".
  Spec.it s "Every" $
    CommonSpec.assertCodec
      s
      codec
      ( MoveCardsFromGraveyard.MkMoveCardsFromGraveyard
          { MoveCardsFromGraveyard.count = ObjectCount.Every,
            MoveCardsFromGraveyard.whichCards = Filter.And [],
            MoveCardsFromGraveyard.destination = CostDestination.Exile,
            MoveCardsFromGraveyard.players = PlayerScope.Related PlayerRelation.You,
            MoveCardsFromGraveyard.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Every\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- Gurzigost's "put two cards from your graveyard on the bottom of your library".
  Spec.it s "LibraryBottom" $
    CommonSpec.assertCodec
      s
      codec
      ( MoveCardsFromGraveyard.MkMoveCardsFromGraveyard
          { MoveCardsFromGraveyard.count = ObjectCount.Exactly (CostAmount.Fixed 2),
            MoveCardsFromGraveyard.whichCards = Filter.And [],
            MoveCardsFromGraveyard.destination = CostDestination.LibraryBottom,
            MoveCardsFromGraveyard.players = PlayerScope.Related PlayerRelation.You,
            MoveCardsFromGraveyard.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":2},\"destination\":\"LibraryBottom\",\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- Lamplight Phoenix's "exile it": the card its dies trigger found, in
  -- whichever graveyard holds it.
  Spec.it s "players" $
    CommonSpec.assertCodec
      s
      codec
      ( MoveCardsFromGraveyard.MkMoveCardsFromGraveyard
          { MoveCardsFromGraveyard.count = ObjectCount.Exactly (CostAmount.Fixed 1),
            MoveCardsFromGraveyard.whichCards = Filter.IsBound (SlotName.MkSlotName (Text.pack "became")),
            MoveCardsFromGraveyard.destination = CostDestination.Exile,
            MoveCardsFromGraveyard.players = PlayerScope.Related PlayerRelation.AnyPlayer,
            MoveCardsFromGraveyard.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"players\":{\"type\":\"AnyPlayer\"},\"whichCards\":{\"type\":\"IsBound\",\"value\":\"became\"}} "
  -- Jötun Grunt's "two cards from a single graveyard".
  Spec.it s "sharing" $
    CommonSpec.assertCodec
      s
      codec
      ( MoveCardsFromGraveyard.MkMoveCardsFromGraveyard
          { MoveCardsFromGraveyard.count = ObjectCount.Exactly (CostAmount.Fixed 2),
            MoveCardsFromGraveyard.whichCards = Filter.And [],
            MoveCardsFromGraveyard.destination = CostDestination.LibraryBottom,
            MoveCardsFromGraveyard.players = PlayerScope.Related PlayerRelation.AnyPlayer,
            MoveCardsFromGraveyard.sharing = Just Trait.Owner
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":2},\"destination\":\"LibraryBottom\",\"players\":{\"type\":\"AnyPlayer\"},\"sharing\":{\"type\":\"Owner\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}} "
  -- Harvest Wurm's "return a basic land card from your graveyard to your hand".
  Spec.it s "Hand" $
    CommonSpec.assertCodec
      s
      codec
      ( MoveCardsFromGraveyard.MkMoveCardsFromGraveyard
          { MoveCardsFromGraveyard.count = ObjectCount.Exactly (CostAmount.Fixed 1),
            MoveCardsFromGraveyard.whichCards = Filter.HasCardType CardType.Land,
            MoveCardsFromGraveyard.destination = CostDestination.Hand,
            MoveCardsFromGraveyard.players = PlayerScope.Related PlayerRelation.You,
            MoveCardsFromGraveyard.sharing = Nothing
          }
      )
      " {\"count\":{\"type\":\"Fixed\",\"value\":1},\"destination\":\"Hand\",\"whichCards\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- Unprinted: graveyard cards on top of a library, so refused.
  Spec.it s "rejects LibraryTop" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Fixed\",\"value\":1},\"destination\":\"LibraryTop\",\"whichCards\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure"
  -- Unprinted: every card of a graveyard sharing a trait, so refused.
  Spec.it s "rejects Every with sharing" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode codec =<< Common.parse (Text.pack "{\"count\":{\"type\":\"Every\"},\"sharing\":{\"type\":\"Owner\"},\"whichCards\":{\"type\":\"And\",\"value\":[]}}")))
      "expected a decode failure"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s codec
