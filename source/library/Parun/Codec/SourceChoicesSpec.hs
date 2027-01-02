{-# LANGUAGE Safe #-}

module Parun.Codec.SourceChoicesSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SourceChoices as SourceChoices
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChosenSubtype as ChosenSubtype
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintedQuality as PrintedQuality
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Timestamp as Timestamp

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SourceChoices" $ do
  Spec.it s "nothing chosen" $
    CommonSpec.assertCodec
      s
      SourceChoices.codec
      SourceChoices.MkSourceChoices
        { SourceChoices.names = Map.empty,
          SourceChoices.colors = Set.empty,
          SourceChoices.subtype = Nothing,
          SourceChoices.cardType = Nothing,
          SourceChoices.number = Nothing,
          SourceChoices.printed = Map.empty,
          SourceChoices.acquisition = Acquisition.Own,
          SourceChoices.resolution = Nothing
        }
      " {} "
  Spec.it s "a name, a colour, a subtype, a card type, a number, a watermark and a resolution" $
    CommonSpec.assertCodec
      s
      SourceChoices.codec
      SourceChoices.MkSourceChoices
        { SourceChoices.names = Map.singleton (PlayerId.MkPlayerId 4) (Set.fromList [CardName.MkCardName (Text.pack "Shock"), CardName.MkCardName (Text.pack "Lightning Bolt")]),
          SourceChoices.colors = Set.singleton Color.Red,
          SourceChoices.subtype = Just (ChosenSubtype.MkChosenSubtype (PlayerId.MkPlayerId 3) (Subtype.Listed ListedSubtype.Goblin) :| [ChosenSubtype.MkChosenSubtype (PlayerId.MkPlayerId 4) (Subtype.Listed ListedSubtype.Elf)]),
          SourceChoices.cardType = Just (CardType.Creature :| [CardType.Land]),
          SourceChoices.number = Just (pure 5),
          SourceChoices.printed = Map.singleton PrintedQuality.Watermark (Text.pack "boros"),
          SourceChoices.acquisition = Acquisition.Copied (Timestamp.MkTimestamp 3),
          SourceChoices.resolution = Just (ObjectId.MkObjectId 6)
        }
      " {\"names\":{\"4\":[\"Lightning Bolt\",\"Shock\"]},\"colors\":[\"Red\"],\"subtype\":[{\"chooser\":3,\"subtype\":\"Goblin\"},{\"chooser\":4,\"subtype\":\"Elf\"}],\"cardType\":[\"Creature\",\"Land\"],\"number\":[5],\"printed\":[{\"key\":\"Watermark\",\"value\":\"boros\"}],\"acquisition\":{\"type\":\"Copied\",\"value\":3},\"resolution\":6} "
