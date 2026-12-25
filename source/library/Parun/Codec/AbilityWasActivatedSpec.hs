{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityWasActivatedSpec where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AbilityWasActivated as AbilityWasActivated
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityFacts as AbilityFacts
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProhibitedCost as ProhibitedCost

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AbilityWasActivated" $ do
  Spec.it s "MkAbilityWasActivated, every key" $
    CommonSpec.assertCodec
      s
      AbilityWasActivated.codec
      ( AbilityWasActivated.MkAbilityWasActivated
          { AbilityWasActivated.player = PlayerId.MkPlayerId 1,
            AbilityWasActivated.ability = Just (ObjectId.MkObjectId 2),
            AbilityWasActivated.source = ObjectId.MkObjectId 3,
            AbilityWasActivated.facts = AbilityFacts.MkAbilityFacts (Just Keyword.Boast) (Just (AbilityName.MkAbilityName (Text.pack "boast"))) AbilityKind.NonManaAbility LoyaltyKind.LoyaltyAbility (Set.fromList [ProhibitedCost.EveryCost, ProhibitedCost.WithTapSymbol]),
            AbilityWasActivated.activationCost = Just (ManaCost.MkManaCost [ManaSymbol.Variable]),
            AbilityWasActivated.lifePaid = 4,
            AbilityWasActivated.sacrificed = Set.fromList [ObjectId.MkObjectId 3, ObjectId.MkObjectId 5]
          }
      )
      " {\"player\":1,\"ability\":2,\"source\":3,\"keyword\":{\"type\":\"Boast\"},\"name\":\"boast\",\"kind\":\"NonManaAbility\",\"loyalty\":\"LoyaltyAbility\",\"costs\":[\"EveryCost\",\"WithTapSymbol\"],\"activationCost\":[{\"type\":\"Variable\"}],\"lifePaid\":4,\"sacrificed\":[3,5]} "
  -- CR 605.3b: a mana ability puts nothing on the stack, so no ability key; a
  -- cost with no mana, no activationCost key; an unstamped, unnamed ability, no
  -- keyword or name key; nothing paid, no lifePaid or sacrificed key.
  Spec.it s "MkAbilityWasActivated, no stack object" $
    CommonSpec.assertCodec
      s
      AbilityWasActivated.codec
      ( AbilityWasActivated.MkAbilityWasActivated
          { AbilityWasActivated.player = PlayerId.MkPlayerId 1,
            AbilityWasActivated.ability = Nothing,
            AbilityWasActivated.source = ObjectId.MkObjectId 3,
            AbilityWasActivated.facts = AbilityFacts.MkAbilityFacts Nothing Nothing AbilityKind.ManaAbility LoyaltyKind.NonLoyaltyAbility (Set.singleton ProhibitedCost.EveryCost),
            AbilityWasActivated.activationCost = Nothing,
            AbilityWasActivated.lifePaid = 0,
            AbilityWasActivated.sacrificed = Set.empty
          }
      )
      " {\"player\":1,\"source\":3,\"kind\":\"ManaAbility\",\"loyalty\":\"NonLoyaltyAbility\",\"costs\":[\"EveryCost\"]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AbilityWasActivated.codec
