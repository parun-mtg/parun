{-# LANGUAGE Safe #-}

module Parun.Codec.ChosenCardInHandSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChosenCardInHand as ChosenCardInHand
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenCardInHand as ChosenCardInHand
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.KeywordTally as KeywordTally
import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ChosenCardInHand" $ do
  -- Elvish Piper's "a creature card from your hand": CR 402.3 makes the one
  -- PlayerRef both the chooser and the hand, and the Filter is what narrows the
  -- offer.
  Spec.it s "MkChosenCardInHand, the singular count elided" $
    CommonSpec.assertCodec
      s
      ChosenCardInHand.codec
      ( ChosenCardInHand.MkChosenCardInHand
          { ChosenCardInHand.player = PlayerRef.Relative PlayerRelation.You,
            ChosenCardInHand.filter = Filter.HasCardType CardType.Creature,
            ChosenCardInHand.count = HowMany.one,
            ChosenCardInHand.onePer = Nothing
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Aquatic Subtlety's "two cards from your hand".
  Spec.it s "MkChosenCardInHand, a count of two" $
    CommonSpec.assertCodec
      s
      ChosenCardInHand.codec
      ( ChosenCardInHand.MkChosenCardInHand
          { ChosenCardInHand.player = PlayerRef.Relative PlayerRelation.You,
            ChosenCardInHand.filter = Filter.And [],
            ChosenCardInHand.count = HowMany.Exactly (Quantity.Literal 2),
            ChosenCardInHand.onePer = Nothing
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"filter\":{\"type\":\"And\",\"value\":[]},\"count\":{\"type\":\"Exactly\",\"value\":{\"type\":\"Literal\",\"value\":2}}} "
  -- The Great Aurora's "any number of land cards".
  Spec.it s "MkChosenCardInHand, any number" $
    CommonSpec.assertCodec
      s
      ChosenCardInHand.codec
      ( ChosenCardInHand.MkChosenCardInHand
          { ChosenCardInHand.player = PlayerRef.Relative PlayerRelation.You,
            ChosenCardInHand.filter = Filter.HasCardType CardType.Land,
            ChosenCardInHand.count = HowMany.UpTo Nothing,
            ChosenCardInHand.onePer = Nothing
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"filter\":{\"type\":\"HasCardType\",\"value\":\"Land\"},\"count\":{\"type\":\"UpTo\"}} "
  -- Only I Know What Awaits' "for each card type among permanents your
  -- opponents control".
  Spec.it s "MkChosenCardInHand, one per card type among a tally" $
    CommonSpec.assertCodec
      s
      ChosenCardInHand.codec
      ( ChosenCardInHand.MkChosenCardInHand
          { ChosenCardInHand.player = PlayerRef.Relative PlayerRelation.You,
            ChosenCardInHand.filter = Filter.And [],
            ChosenCardInHand.count = HowMany.UpTo Nothing,
            ChosenCardInHand.onePer = Just (OnePer.CardType (Just (KeywordTally.MkKeywordTally (Scope.InZone (InZone.MkInZone Zone.Battlefield (PlayerRef.Relative PlayerRelation.AnyPlayer))) (Filter.And []))))
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"filter\":{\"type\":\"And\",\"value\":[]},\"count\":{\"type\":\"UpTo\"},\"onePer\":{\"type\":\"CardType\",\"value\":{\"scope\":{\"type\":\"InZone\",\"value\":{\"player\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"},\"zone\":\"Battlefield\"}},\"filter\":{\"type\":\"And\",\"value\":[]}}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChosenCardInHand.codec
