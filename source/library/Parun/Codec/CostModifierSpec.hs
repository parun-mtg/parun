{-# LANGUAGE Safe #-}

module Parun.Codec.CostModifierSpec where

import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostModifier as CostModifier
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostModifier as CostModifier.Type
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PerTarget as PerTarget
import qualified Parun.Types.PlayerRecord as PlayerRecord
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.ProhibitedCost as ProhibitedCost
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.TurnScope as TurnScope

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostModifier" $ do
  -- Every Maybe criterion absent: Thalia's shape, and no key written for any.
  Spec.it s "a spell increase" $
    CommonSpec.assertCodec
      s
      CostModifier.codec
      (CostModifier.Type.MkCostModifier CostSubject.Spells (Filter.Not (Filter.HasCardType CardType.Creature)) Nothing 1 Nothing Nothing CountedAgainst.ChangeSource Nothing (CostChange.Increase (ManaCost.MkManaCost [ManaSymbol.Generic 1])))
      " {\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"change\":{\"type\":\"Increase\",\"value\":[{\"type\":\"Generic\",\"value\":1}]}} "
  -- Every criterion present on the activation subject: Professor Hojo's first,
  -- Zirda's kind, Dwarven Mauler's target, Henzie's count, Heartstone's floor.
  Spec.it s "an activation reduction with every criterion" $
    CommonSpec.assertCodec
      s
      CostModifier.codec
      ( CostModifier.Type.MkCostModifier
          (CostSubject.Activations (ActivationCriteria.MkActivationCriteria Nothing (Just AbilityKind.NonManaAbility) Nothing Nothing ProhibitedCost.EveryCost False))
          (Filter.HasCardType CardType.Creature)
          (Just Filter.IsSource)
          1
          (Just (PerTarget.MkPerTarget (Filter.HasCardType CardType.Creature) Nothing))
          (Just (Quantity.Recorded PlayerRecord.CommanderCasts (PlayerRef.Relative PlayerRelation.You)))
          CountedAgainst.PaidFor
          (Just (TurnOrdinal.MkTurnOrdinal (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)) 1))
          (CostChange.Reduce (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic 2]) 1 Nothing))
      )
      " {\"subject\":{\"type\":\"Activations\",\"value\":{\"whichKind\":\"NonManaAbility\"}},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"whichTargets\":{\"type\":\"IsSource\"},\"perTarget\":{\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"perEach\":{\"type\":\"CommanderCasts\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"countedAgainst\":\"PaidFor\",\"onlyNth\":{\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"ordinal\":1},\"change\":{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":2}],\"atLeast\":1}}} "
  -- Wayta, Trainer Prodigy's two targets.
  Spec.it s "an activation reduction for two targets" $
    CommonSpec.assertCodec
      s
      CostModifier.codec
      (CostModifier.Type.MkCostModifier (CostSubject.Activations (ActivationCriteria.MkActivationCriteria Nothing Nothing Nothing Nothing ProhibitedCost.EveryCost False)) Filter.IsSource (Just (Filter.HasCardType CardType.Creature)) 2 Nothing Nothing CountedAgainst.ChangeSource Nothing (CostChange.Reduce (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic 2]) 0 Nothing)))
      " {\"subject\":{\"type\":\"Activations\",\"value\":{}},\"matching\":{\"type\":\"IsSource\"},\"whichTargets\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"leastTargets\":2,\"change\":{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":2}]}}} "
  Spec.it s "refuses leastTargets of none, beside no whichTargets or beside an ordinal" $ do
    let decoded extra = Codec.decode CostModifier.codec =<< Common.parse (Text.pack ("{\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"And\",\"value\":[]}" <> extra <> ",\"change\":{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":1}]}}}"))
        aimed = ",\"whichTargets\":{\"type\":\"IsSource\"}"
        first = ",\"onlyNth\":{\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"ordinal\":1}"
    Spec.assertBool s (Either.isRight (decoded (aimed <> ",\"leastTargets\":2"))) "two targets"
    Spec.assertBool s (Either.isRight (decoded (aimed <> first))) "an ordinal beside one target"
    Spec.assertBool s (Either.isLeft (decoded (aimed <> ",\"leastTargets\":0"))) "none"
    Spec.assertBool s (Either.isLeft (decoded ",\"leastTargets\":2")) "no criterion to count"
    Spec.assertBool s (Either.isLeft (decoded (aimed <> first <> ",\"leastTargets\":2"))) "an ordinal beside two targets"
  -- Uthros Psionicist's second spell.
  Spec.it s "a spell reduction for the second each turn" $
    CommonSpec.assertCodec
      s
      CostModifier.codec
      (CostModifier.Type.MkCostModifier CostSubject.Spells (Filter.HasCardType CardType.Creature) Nothing 1 Nothing Nothing CountedAgainst.ChangeSource (Just (TurnOrdinal.MkTurnOrdinal (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) 2)) (CostChange.Reduce (AppliedReduction.MkAppliedReduction (ManaCost.MkManaCost [ManaSymbol.Generic 2]) 0 Nothing)))
      " {\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"onlyNth\":{\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"ordinal\":2},\"change\":{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":2}]}}} "
  -- Trinisphere's floor.
  Spec.it s "a spell floor" $
    CommonSpec.assertCodec
      s
      CostModifier.codec
      (CostModifier.Type.MkCostModifier CostSubject.Spells (Filter.And []) Nothing 1 Nothing Nothing CountedAgainst.ChangeSource Nothing (CostChange.AtLeast 3))
      " {\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"And\",\"value\":[]},\"change\":{\"type\":\"AtLeast\",\"value\":3}} "
  -- CR 602.1b: "this ability" is the source's own, and a keyword's.
  Spec.it s "refuses thisAbility of another object's ability, of no keyword's or of a family's" $ do
    let decoded criteria matching = Codec.decode CostModifier.codec =<< Common.parse (Text.pack ("{\"subject\":{\"type\":\"Activations\",\"value\":{" <> criteria <> "\"thisAbility\":true}},\"matching\":" <> matching <> ",\"change\":{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":1}]}}}"))
        equip = "\"grantedBy\":{\"type\":\"OfKeyword\",\"value\":{\"type\":\"Equip\",\"value\":{\"cost\":{\"mana\":[{\"type\":\"Generic\",\"value\":3}]},\"quality\":null}}},"
        family = "\"grantedBy\":{\"type\":\"OfFamily\",\"value\":\"Equip\"},"
        source = "{\"type\":\"IsSource\"}"
    Spec.assertBool s (Either.isRight (decoded equip source)) "the source's own equip ability"
    Spec.assertBool s (Either.isLeft (decoded equip "{\"type\":\"And\",\"value\":[]}")) "any object's"
    Spec.assertBool s (Either.isLeft (decoded "" source)) "no keyword's"
    Spec.assertBool s (Either.isLeft (decoded family source)) "any equip ability of the source's"
  Spec.it s "refuses a floor per each" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostModifier.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"IsSource\"},\"perEach\":{\"type\":\"CommanderCasts\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"change\":{\"type\":\"AtLeast\",\"value\":3}}")))
      "expected a decode failure"
  -- Unprinted: a floor on anything but every spell it matches, so refused.
  Spec.it s "refuses a floor on an activation" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostModifier.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Activations\",\"value\":{}},\"matching\":{\"type\":\"And\",\"value\":[]},\"change\":{\"type\":\"AtLeast\",\"value\":3}}")))
      "expected a decode failure"
  Spec.it s "refuses a floor on a special action" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostModifier.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"SpecialActions\",\"value\":{\"type\":\"Unlock\"}},\"matching\":{\"type\":\"And\",\"value\":[]},\"change\":{\"type\":\"AtLeast\",\"value\":3}}")))
      "expected a decode failure"
  Spec.it s "refuses a floor beside a target criterion" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostModifier.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"And\",\"value\":[]},\"whichTargets\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"change\":{\"type\":\"AtLeast\",\"value\":3}}")))
      "expected a decode failure"
  Spec.it s "refuses a floor beside an ordinal" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostModifier.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"And\",\"value\":[]},\"onlyNth\":{\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},\"ordinal\":2},\"change\":{\"type\":\"AtLeast\",\"value\":3}}")))
      "expected a decode failure"
  Spec.it s "refuses countedAgainst beside no perEach" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostModifier.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"IsSource\"},\"countedAgainst\":\"PaidFor\",\"change\":{\"type\":\"Increase\",\"value\":[{\"type\":\"Generic\",\"value\":1}]}}")))
      "expected a decode failure"
  -- Each refusal beside its accepted twin, so the refusal is the check's.
  Spec.it s "refuses onlyNth beside whichLoyalty" $
    Spec.assertBool
      s
      (Either.isLeft (decodeActivation "{\"whichLoyalty\":\"LoyaltyAbility\"}" 1) && Either.isRight (decodeActivation "{}" 1))
      "expected a decode failure only beside whichLoyalty"
  Spec.it s "refuses an activation past the first" $
    Spec.assertBool
      s
      (Either.isLeft (decodeActivation "{}" 2))
      "expected a decode failure"
  Spec.it s "refuses a target criterion on an addition to an activation" $
    Spec.assertBool
      s
      (Either.isLeft (Codec.decode CostModifier.codec =<< Common.parse (Text.pack "{\"subject\":{\"type\":\"Activations\",\"value\":{}},\"matching\":{\"type\":\"IsSource\"},\"whichTargets\":{\"type\":\"IsSource\"},\"change\":{\"type\":\"Add\",\"value\":{\"components\":[]}}}")))
      "expected a decode failure"
  Spec.it s "refuses a target criterion or an ordinal on an unlock" $
    let decodeUnlock extra = Codec.decode CostModifier.codec =<< Common.parse (Text.pack ("{\"subject\":{\"type\":\"SpecialActions\",\"value\":{\"type\":\"Unlock\"}},\"matching\":{\"type\":\"And\",\"value\":[]}" <> extra <> ",\"change\":{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":1}]}}}"))
     in Spec.assertBool
          s
          ( Either.isRight (decodeUnlock "")
              && Either.isLeft (decodeUnlock ",\"whichTargets\":{\"type\":\"IsSource\"}")
              && Either.isLeft (decodeUnlock ",\"onlyNth\":{\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"ordinal\":1}")
          )
          "expected a decode failure only beside a target criterion or an ordinal"
  Spec.it s "refuses an optional addition to an activation or counting anything" $
    let decodeOptional subject extra = Codec.decode CostModifier.codec =<< Common.parse (Text.pack ("{\"subject\":" <> subject <> ",\"matching\":{\"type\":\"IsSource\"}" <> extra <> ",\"change\":{\"type\":\"Add\",\"value\":{\"components\":[],\"optional\":{\"amount\":[]}}}}"))
        spells = "{\"type\":\"Spells\"}"
     in Spec.assertBool
          s
          ( Either.isRight (decodeOptional spells "")
              && Either.isLeft (decodeOptional "{\"type\":\"Activations\",\"value\":{}}" "")
              && Either.isLeft (decodeOptional spells ",\"whichTargets\":{\"type\":\"IsSource\"}")
              && Either.isLeft (decodeOptional spells ",\"perTarget\":{\"matching\":{\"type\":\"IsSource\"}}")
              && Either.isLeft (decodeOptional spells ",\"perEach\":{\"type\":\"Literal\",\"value\":1}")
          )
          "expected a decode failure only beside an activation, a target criterion or a count"
  -- Memory Crystal's, Catalyst Stone's and Henzie "Toolbox" Torre's shapes
  -- accepted, beside each refused variation.
  Spec.it s "refuses a keyword's cost changed other than by plain generic mana, for some objects or by target or ordinal" $
    let decodeWith matching family extra change = Codec.decode CostModifier.codec =<< Common.parse (Text.pack ("{\"subject\":{\"type\":\"KeywordCosts\",\"value\":\"" <> family <> "\"},\"matching\":" <> matching <> extra <> ",\"change\":" <> change <> "}"))
        decodeKeyword = decodeWith "{\"type\":\"And\",\"value\":[]}"
        reduce = "{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":2}]}}"
        blue = "[{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Blue\"}}]"
     in Spec.assertBool
          s
          ( Foldable.all (\family -> Either.isRight (decodeKeyword family "" reduce)) ["Blitz", "Buyback", "Dash", "Equip", "Flashback"]
              && Either.isRight (decodeKeyword "Flashback" "" "{\"type\":\"Increase\",\"value\":[{\"type\":\"Generic\",\"value\":2}]}")
              && Either.isRight (decodeKeyword "Blitz" ",\"perEach\":{\"type\":\"Literal\",\"value\":1}" reduce)
              && Either.isLeft (decodeKeyword "Kicker" "" reduce)
              && Either.isLeft (decodeWith "{\"type\":\"IsSource\"}" "Buyback" "" reduce)
              && Either.isLeft (decodeKeyword "Buyback" "" ("{\"type\":\"Increase\",\"value\":" <> blue <> "}"))
              && Either.isLeft (decodeKeyword "Buyback" "" ("{\"type\":\"Reduce\",\"value\":{\"amount\":" <> blue <> "}}"))
              && Either.isLeft (decodeKeyword "Buyback" "" "{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":2}],\"atLeast\":1}}")
              && Either.isLeft (decodeKeyword "Buyback" "" "{\"type\":\"Reduce\",\"value\":{\"amount\":[{\"type\":\"Generic\",\"value\":2}],\"reducesOnly\":{\"type\":\"Any\"}}}")
              && Either.isLeft (decodeKeyword "Buyback" ",\"whichTargets\":{\"type\":\"IsSource\"}" reduce)
              && Either.isLeft (decodeKeyword "Buyback" ",\"perTarget\":{\"matching\":{\"type\":\"IsSource\"}}" reduce)
          )
          "expected a decode failure only off generic mana, unfloored and unconfined, for every object, reading no target"
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CostModifier.codec

-- An activation reduction limited to the nth each turn, its criteria as given.
decodeActivation :: String -> Int -> Either Text.Text CostModifier.Type.CostModifier
decodeActivation criteria n =
  Codec.decode CostModifier.codec
    =<< Common.parse (Text.pack ("{\"subject\":{\"type\":\"Activations\",\"value\":" <> criteria <> "},\"matching\":{\"type\":\"IsSource\"},\"onlyNth\":{\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}},\"ordinal\":" <> show n <> "},\"change\":{\"type\":\"Increase\",\"value\":[{\"type\":\"Generic\",\"value\":1}]}}"))
