{-# LANGUAGE Safe #-}

module Parun.Codec.AffectedSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Affected as Affected
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.TurnScope as TurnScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Affected" $ do
  Spec.it s "TheseObjects" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.TheseObjects (Set.fromList [ObjectId.MkObjectId 1, ObjectId.MkObjectId 2]))
      " {\"type\":\"TheseObjects\",\"value\":[1,2]} "
  Spec.it s "Matching" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.Matching (Filter.HasCardType CardType.Creature))
      " {\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "MatchingAnywhere" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.MatchingAnywhere (Filter.HasCardType CardType.Creature))
      " {\"type\":\"MatchingAnywhere\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  Spec.it s "MatchingOffBattlefield" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.MatchingOffBattlefield (Filter.HasCardType CardType.Creature) Nothing Nothing)
      " {\"type\":\"MatchingOffBattlefield\",\"value\":{\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  Spec.it s "MatchingOffBattlefield, TARDIS Bay's ordinal" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.MatchingOffBattlefield (Filter.HasCardType CardType.Creature) (Just (TurnOrdinal.MkTurnOrdinal (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) 1)) Nothing)
      " {\"type\":\"MatchingOffBattlefield\",\"value\":{\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"onlyNth\":{\"ordinal\":1,\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}}}} "
  Spec.it s "MatchingOffBattlefield, Abaddon the Despoiler's amount" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.MatchingOffBattlefield (Filter.HasCardType CardType.Creature) Nothing (Just (Quantity.Literal 3)))
      " {\"type\":\"MatchingOffBattlefield\",\"value\":{\"amount\":{\"type\":\"Literal\",\"value\":3},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- An "each other" card text as Not IsSource nested inside Matching -- the
  -- composed form the bare atom cases above do not exercise.
  Spec.it s "Matching, Opalescence's \"each other\" shape" $
    CommonSpec.assertCodec
      s
      Affected.codec
      ( Affected.Matching
          ( Filter.And
              [ Filter.HasCardType CardType.Enchantment,
                Filter.Not (Filter.HasSubtype (Subtype.Listed ListedSubtype.Mountain)),
                Filter.Not Filter.IsSource
              ]
          )
      )
      " {\"type\":\"Matching\",\"value\":{\"type\":\"And\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Enchantment\"},{\"type\":\"Not\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Mountain\"}},{\"type\":\"Not\",\"value\":{\"type\":\"IsSource\"}}]}} "
  Spec.it s "Attached" $
    CommonSpec.assertCodec
      s
      Affected.codec
      Affected.Attached
      " {\"type\":\"Attached\"} "
  -- CR 303.4m through a player.
  Spec.it s "AttachedPlayerControls" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.AttachedPlayerControls (Filter.HasCardType CardType.Creature))
      " {\"type\":\"AttachedPlayerControls\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 611.3d: Serra Paragon's rider, which states no duration.
  Spec.it s "PlayedThisWay" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.PlayedThisWay Duration.Indefinite)
      " {\"type\":\"PlayedThisWay\",\"value\":{\"type\":\"Indefinite\"}} "
  -- Written by the gather alone.
  Spec.it s "SharedByHost" $
    CommonSpec.assertCodec
      s
      Affected.codec
      (Affected.SharedByHost (Filter.And []) (Filter.HasCardType CardType.Creature) Filter.IsSource)
      " {\"type\":\"SharedByHost\",\"value\":{\"attachment\":{\"type\":\"And\",\"value\":[]},\"host\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"others\":{\"type\":\"IsSource\"}}} "
