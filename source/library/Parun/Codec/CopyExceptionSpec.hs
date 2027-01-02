{-# LANGUAGE Safe #-}

module Parun.Codec.CopyExceptionSpec where

import qualified Data.Either as Either
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopyException as CopyException
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CostKeyword as CostKeyword
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.RetainedCharacteristic as RetainedCharacteristic
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

-- CR 707.9: the "except ..." clause of a copy effect. Quicksilver Gargantuan,
-- the printed card CR 707.9b's power/toughness arm comes from, is square, so the
-- asymmetric case below is what actually pins the pair's order -- as Dack's
-- Duplicate's two unequal keywords pin the CR 707.9a arm's ascending array, and
-- two unequal card types the type arm's, where Phyrexian Metamorph names one.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopyException" $ do
  Spec.it s "SetPowerToughness round-trips" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness 7 7)))
      " {\"type\":\"SetPowerToughness\",\"value\":{\"type\":\"Numbers\",\"value\":{\"power\":7,\"toughness\":7}}} "

  Spec.it s "SetPowerToughness writes power before toughness" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness 4 5)))
      " {\"type\":\"SetPowerToughness\",\"value\":{\"type\":\"Numbers\",\"value\":{\"power\":4,\"toughness\":5}}} "

  Spec.it s "GainKeywords round-trips, ascending by keyword" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.GainKeywords (Set.fromList [Keyword.Dethrone, Keyword.Haste]))
      " {\"type\":\"GainKeywords\",\"value\":[{\"type\":\"Haste\"},{\"type\":\"Dethrone\"}]} "

  Spec.it s "LoseKeywords round-trips, ascending by keyword" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.LoseKeywords (Set.fromList [Keyword.Dethrone, Keyword.Haste]))
      " {\"type\":\"LoseKeywords\",\"value\":[{\"type\":\"Haste\"},{\"type\":\"Dethrone\"}]} "

  Spec.it s "GainKeywordAtManaCost round-trips" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.GainKeywordAtManaCost CostKeyword.Equip)
      " {\"type\":\"GainKeywordAtManaCost\",\"value\":\"Equip\"} "

  Spec.it s "SetInitial round-trips" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.SetInitial (Text.pack "Z"))
      " {\"type\":\"SetInitial\",\"value\":\"Z\"} "

  Spec.it s "ChooseColors round-trips" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.ChooseColors ChangeMode.InAddition)
      " {\"type\":\"ChooseColors\",\"value\":\"InAddition\"} "

  Spec.it s "CardTypes InAddition round-trips, ascending by card type" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.CardTypes ChangeMode.InAddition (Set.fromList [CardType.Enchantment, CardType.Artifact]))
      " {\"type\":\"CardTypes\",\"value\":{\"mode\":\"InAddition\",\"cardTypes\":[\"Artifact\",\"Enchantment\"]}} "

  Spec.it s "AddSubtypes round-trips, ascending by subtype" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.AddSubtypes (Set.fromList [Subtype.Listed ListedSubtype.Shapeshifter, Subtype.Listed ListedSubtype.Rogue]))
      " {\"type\":\"AddSubtypes\",\"value\":[\"Rogue\",\"Shapeshifter\"]} "

  Spec.it s "AddSupertypes round-trips, ascending by supertype" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.AddSupertypes (Set.fromList [Supertype.Listed ListedSupertype.Snow, Supertype.Listed ListedSupertype.Legendary]))
      " {\"type\":\"AddSupertypes\",\"value\":[\"Legendary\",\"Snow\"]} "

  Spec.it s "CardTypes Replace round-trips, ascending by card type" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.CardTypes ChangeMode.Replace (Set.fromList [CardType.Enchantment, CardType.Creature]))
      " {\"type\":\"CardTypes\",\"value\":{\"mode\":\"Replace\",\"cardTypes\":[\"Creature\",\"Enchantment\"]}} "

  Spec.it s "SetSubtypes round-trips, ascending by subtype" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.SetSubtypes (Set.fromList [Subtype.Listed ListedSubtype.Shapeshifter, Subtype.Listed ListedSubtype.Dinosaur]))
      " {\"type\":\"SetSubtypes\",\"value\":[\"Dinosaur\",\"Shapeshifter\"]} "

  Spec.it s "RemoveSupertypes round-trips, ascending by supertype" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.RemoveSupertypes (Set.fromList [Supertype.Listed ListedSupertype.Snow, Supertype.Listed ListedSupertype.Legendary]))
      " {\"type\":\"RemoveSupertypes\",\"value\":[\"Legendary\",\"Snow\"]} "

  Spec.it s "SetName round-trips as a bare string" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.SetName (CardName.MkCardName (Text.pack "Sakashima the Impostor")))
      " {\"type\":\"SetName\",\"value\":\"Sakashima the Impostor\"} "

  -- CR 707.9a's second arm is NULLARY, so the tag alone is the whole value.
  Spec.it s "GainThisAbility round-trips as a bare tag" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      CopyException.GainThisAbility
      " {\"type\":\"GainThisAbility\"} "

  Spec.it s "LoseThisAbility round-trips as a bare tag" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      CopyException.LoseThisAbility
      " {\"type\":\"LoseThisAbility\"} "

  Spec.it s "SetColors round-trips, ascending by colour" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.SetColors ChangeMode.Replace (Set.fromList [Color.Black, Color.White]))
      " {\"type\":\"SetColors\",\"value\":{\"mode\":\"Replace\",\"colors\":[\"White\",\"Black\"]}} "

  Spec.it s "SetColors InAddition round-trips" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.SetColors ChangeMode.InAddition (Set.singleton Color.Red))
      " {\"type\":\"SetColors\",\"value\":{\"mode\":\"InAddition\",\"colors\":[\"Red\"]}} "

  Spec.it s "NoManaCost round-trips as a bare tag" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      CopyException.NoManaCost
      " {\"type\":\"NoManaCost\"} "

  -- CR 707.9b over CR 306.5a's loyalty rides the Loyalty codec.
  Spec.it s "SetLoyalty carries its loyalty" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.SetLoyalty Loyalty.Variable)
      " {\"type\":\"SetLoyalty\",\"value\":{\"type\":\"Variable\"}} "

  -- CR 707.9c's decline-to-copy arm carries the characteristic it retains.
  Spec.it s "DontCopy carries its characteristic" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.DontCopy RetainedCharacteristic.Supertypes)
      " {\"type\":\"DontCopy\",\"value\":\"Supertypes\"} "

  -- CR 707.9a's quoted ability rides the ability codec it is handed; a string
  -- stands in for a Parun.Types.GrantedAbility here.
  Spec.it s "GainAbility round-trips through the ability codec" $
    CommonSpec.assertCodec
      s
      (CopyException.codec Common.integer Common.text)
      (CopyException.GainAbility (Text.pack "quoted"))
      " {\"type\":\"GainAbility\",\"value\":\"quoted\"} "

  Spec.it s "rejects a payload of the wrong length" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"type\":\"SetPowerToughness\",\"value\":[4]} ") >>= Codec.decode (CopyException.codec Common.integer Common.text)))
      "expected a decode failure"
