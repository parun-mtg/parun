{-# LANGUAGE Safe #-}

module Parun.Codec.TurnUpRewriteSpec where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TurnUpRewrite as TurnUpRewrite
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.Becoming as Becoming
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TurnUpRewrite" $ do
  Spec.it s "WithCounters (megamorph, CR 702.37b)" $
    CommonSpec.assertCodec
      s
      (TurnUpRewrite.codec Common.text Common.text)
      (TurnUpRewrite.WithCounters (WithCounters.one CounterKind.PlusOnePlusOne (Quantity.Literal 1)))
      " {\"type\":\"WithCounters\",\"value\":[{\"kind\":{\"type\":\"PlusOnePlusOne\"},\"count\":{\"type\":\"Literal\",\"value\":1}}]} "
  Spec.it s "MayAttachTo (Gift of Doom, CR 303.4k)" $
    CommonSpec.assertCodec
      s
      (TurnUpRewrite.codec Common.text Common.text)
      (TurnUpRewrite.MayAttachTo (Filter.HasCardType CardType.Creature))
      " {\"type\":\"MayAttachTo\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- Vesuvan Shapeshifter's "as this is turned face up ... until this creature
  -- is turned face down, it becomes a copy", the AsCopy payload EntryRewrite's
  -- arm carries.
  Spec.it s "AsCopy (Vesuvan Shapeshifter, CR 707.4)" $
    CommonSpec.assertCodec
      s
      (TurnUpRewrite.codec Common.text Common.text)
      (TurnUpRewrite.AsCopy (AsCopy.MkAsCopy (Filter.HasCardType CardType.Creature) (Quantity.Literal 1) Nothing [] False Seq.empty (CopyDomain.InZone Zone.Battlefield) (Just (Duration.UntilEvent DurationEvent.SourceTurnedFaceDown WhileLimit.Unlimited)) CopyRecipient.ThisObject True))
      " {\"type\":\"AsCopy\",\"value\":{\"eligible\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"duration\":{\"type\":\"UntilEvent\",\"value\":{\"type\":\"SourceTurnedFaceDown\"}}}} "
  Spec.it s "ChoiceOf (Aquamorph Entity, CR 208.2b)" $
    CommonSpec.assertCodec
      s
      (TurnUpRewrite.codec Common.text Common.text)
      ( TurnUpRewrite.ChoiceOf
          [ EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 5 1), EntryOption.keywords = Set.empty, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty},
            EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 1 5), EntryOption.keywords = Set.empty, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty}
          ]
      )
      " {\"type\":\"ChoiceOf\",\"value\":[{\"size\":{\"power\":5,\"toughness\":1}},{\"size\":{\"power\":1,\"toughness\":5}}]} "
  Spec.it s "Becomes (The Good Time Sleuth, CR 611.2a)" $
    CommonSpec.assertCodec
      s
      (TurnUpRewrite.codec Common.text Common.text)
      (TurnUpRewrite.Becomes (Becoming.MkBecoming (SetPowerToughness.MkSetPowerToughness 5 4) (Set.singleton Color.Black) (Subtype.Listed ListedSubtype.Demon)))
      " {\"type\":\"Becomes\",\"value\":{\"colors\":[\"Black\"],\"creatureType\":\"Demon\",\"size\":{\"power\":5,\"toughness\":4}}} "
