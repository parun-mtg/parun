{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRewrite where

import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ActOnPermanents as ActOnPermanents
import qualified Parun.Codec.AsCopy as AsCopy
import qualified Parun.Codec.ChoiceOfCounters as ChoiceOfCounters
import qualified Parun.Codec.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Codec.ChosenQuality as ChosenQuality
import qualified Parun.Codec.EntersWith as EntersWith
import qualified Parun.Codec.EntryFlip as EntryFlip
import qualified Parun.Codec.EntryOption as EntryOption
import qualified Parun.Codec.ExileFromGraveyard as ExileFromGraveyard
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.OrTapped as OrTapped
import qualified Parun.Codec.PayToEnter as PayToEnter
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.RevealAnyNumber as RevealAnyNumber
import qualified Parun.Codec.WithCounters as WithCounters
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal.Type
import qualified Parun.Types.ChosenQuality as ChosenQuality.Type
import qualified Parun.Types.EntryRewrite as EntryRewrite
import qualified Parun.Types.EntryRun as EntryRun
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation.Type
import qualified Parun.Types.TapState as TapState

-- | @AsCopy@'s object payload is required, the eligible filter having no
-- default. CR 707.9's exceptions stay optional INSIDE it.
--
-- The effect codec is a PARAMETER, since @RunEffects@ carries a card's effects
-- and neither module may name the other.
codec ::
  (Typeable.Typeable ability, Eq ability, Typeable.Typeable effect, Eq effect) =>
  Codec.Codec ability ->
  Codec.Codec effect ->
  Codec.Codec (EntryRewrite.EntryRewrite ability effect)
codec abilityCodec effectCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "AsCopy" (AsCopy.codec abilityCodec effectCodec) EntryRewrite.AsCopy (\x -> case x of EntryRewrite.AsCopy y -> Just y; _ -> Nothing),
      Arm.payload "ChoiceOf" (Common.list (EntryOption.codec abilityCodec)) EntryRewrite.ChoiceOf (\x -> case x of EntryRewrite.ChoiceOf y -> Just y; _ -> Nothing),
      Arm.payload "ChoiceByCoinFlip" (EntryFlip.codec abilityCodec) EntryRewrite.ChoiceByCoinFlip (\x -> case x of EntryRewrite.ChoiceByCoinFlip y -> Just y; _ -> Nothing),
      Arm.payload "WithCounters" WithCounters.codec EntryRewrite.WithCounters (\x -> case x of EntryRewrite.WithCounters y -> Just y; _ -> Nothing),
      Arm.payload "ChoiceOfCounters" ChoiceOfCounters.codec EntryRewrite.ChoiceOfCounters (\x -> case x of EntryRewrite.ChoiceOfCounters y -> Just y; _ -> Nothing),
      Arm.payload "WithCounterOfEachKind" (Filter.codec Keyword.codec) EntryRewrite.WithCounterOfEachKind (\x -> case x of EntryRewrite.WithCounterOfEachKind y -> Just y; _ -> Nothing),
      Arm.payload "ChooseQuality" chooseQuality (uncurry EntryRewrite.ChooseQuality) (\x -> case x of EntryRewrite.ChooseQuality chooser quality -> Just (chooser, quality); _ -> Nothing),
      Arm.payload "ChoosePlayer" PlayerRelation.codec (\y -> EntryRewrite.ChoosePlayer ChoiceOrdinal.Type.First y False) (\x -> case x of EntryRewrite.ChoosePlayer ChoiceOrdinal.Type.First y False -> Just y; _ -> Nothing),
      Arm.payload "SecretlyChoosePlayer" PlayerRelation.codec (\y -> EntryRewrite.ChoosePlayer ChoiceOrdinal.Type.First y True) (\x -> case x of EntryRewrite.ChoosePlayer ChoiceOrdinal.Type.First y True -> Just y; _ -> Nothing),
      -- A later one of several choices, which the bare relation above has no room for.
      Arm.payload "ChooseAnotherPlayer" chooseAnotherPlayer (\(ordinal, y) -> EntryRewrite.ChoosePlayer ordinal y False) (\x -> case x of EntryRewrite.ChoosePlayer ordinal y False -> Just (ordinal, y); _ -> Nothing),
      Arm.payload "ChooseCardNames" (Filter.codec Keyword.codec) EntryRewrite.ChooseCardNames (\x -> case x of EntryRewrite.ChooseCardNames y -> Just y; _ -> Nothing),
      Arm.payload "EntersWith" (EntersWith.codec abilityCodec) EntryRewrite.EntersWith (\x -> case x of EntryRewrite.EntersWith y -> Just y; _ -> Nothing),
      Arm.payload "UnderControlOf" PlayerRelation.codec EntryRewrite.UnderControlOf (\x -> case x of EntryRewrite.UnderControlOf y -> Just y; _ -> Nothing),
      Arm.nullary "ReadAhead" EntryRewrite.ReadAhead,
      Arm.payload "NameIt" Common.natural EntryRewrite.NameIt (\x -> case x of EntryRewrite.NameIt y -> Just y; _ -> Nothing),
      Arm.nullary "Riot" EntryRewrite.Riot,
      Arm.nullary "Unleash" EntryRewrite.Unleash,
      Arm.nullary "ChooseSide" EntryRewrite.ChooseSide,
      Arm.nullary "Sunburst" EntryRewrite.Sunburst,
      Arm.nullary "ModularSunburst" EntryRewrite.ModularSunburst,
      -- Optional for Parun.Codec.Keyword's reason: rule 702.54b's X is the absent
      -- "value" key, and the payload is that keyword's carried through.
      Arm.optionalPayload "Bloodthirst" Common.natural EntryRewrite.Bloodthirst (\x -> case x of EntryRewrite.Bloodthirst y -> Just y; _ -> Nothing),
      Arm.payload "Tribute" Common.natural EntryRewrite.Tribute (\x -> case x of EntryRewrite.Tribute y -> Just y; _ -> Nothing),
      Arm.payload "RevealAnyNumber" RevealAnyNumber.codec EntryRewrite.RevealAnyNumber (\x -> case x of EntryRewrite.RevealAnyNumber y -> Just y; _ -> Nothing),
      Arm.payload "Compleated" Common.natural EntryRewrite.Compleated (\x -> case x of EntryRewrite.Compleated y -> Just y; _ -> Nothing),
      Arm.nullary "Tapped" (EntryRewrite.EntersTapState TapState.Tapped),
      Arm.nullary "Untapped" (EntryRewrite.EntersTapState TapState.Untapped),
      Arm.nullary "Prepared" EntryRewrite.Prepared,
      Arm.nullary "EntersAttacking" EntryRewrite.EntersAttacking,
      Arm.nullary "EntersTransformed" EntryRewrite.EntersTransformed,
      Arm.payload "OrTapped" OrTapped.codec EntryRewrite.OrTapped (\x -> case x of EntryRewrite.OrTapped y -> Just y; _ -> Nothing),
      -- Optional: the absent "value" key is the uncapped "any amount".
      Arm.optionalPayload "PayAnyLife" Quantity.codec EntryRewrite.PayAnyLife (\x -> case x of EntryRewrite.PayAnyLife y -> Just y; _ -> Nothing),
      Arm.payload "ActOnPermanents" ActOnPermanents.codec EntryRewrite.ActOnPermanents (\x -> case x of EntryRewrite.ActOnPermanents y -> Just y; _ -> Nothing),
      Arm.payload "PayToEnter" PayToEnter.codec EntryRewrite.PayToEnter (\x -> case x of EntryRewrite.PayToEnter y -> Just y; _ -> Nothing),
      Arm.payload "ExileFromGraveyard" ExileFromGraveyard.codec EntryRewrite.ExileFromGraveyard (\x -> case x of EntryRewrite.ExileFromGraveyard y -> Just y; _ -> Nothing),
      Arm.payload "MergeInto" (Filter.codec Keyword.codec) EntryRewrite.MergeInto (\x -> case x of EntryRewrite.MergeInto y -> Just y; _ -> Nothing),
      Arm.payload "EntersAttachedTo" (Filter.codec Keyword.codec) EntryRewrite.EntersAttachedTo (\x -> case x of EntryRewrite.EntersAttachedTo y -> Just y; _ -> Nothing),
      Arm.payload "RunEffects" (Common.seq effectCodec) (EntryRewrite.RunEffects EntryRun.AsEnters) (\x -> case x of EntryRewrite.RunEffects EntryRun.AsEnters y -> Just y; _ -> Nothing),
      Arm.payload "RunAlongside" (Common.seq effectCodec) (EntryRewrite.RunEffects EntryRun.Alongside) (\x -> case x of EntryRewrite.RunEffects EntryRun.Alongside y -> Just y; _ -> Nothing),
      Arm.payload "ThenPutterRuns" (Common.seq effectCodec) (EntryRewrite.RunEffects EntryRun.ThenByPutter) (\x -> case x of EntryRewrite.RunEffects EntryRun.ThenByPutter y -> Just y; _ -> Nothing),
      Arm.payload "InOrder" (Common.nonEmpty (codec abilityCodec effectCodec)) (EntryRewrite.InOrder False) (\x -> case x of EntryRewrite.InOrder False y -> Just y; _ -> Nothing),
      Arm.payload "MayInOrder" (Common.nonEmpty (codec abilityCodec effectCodec)) (EntryRewrite.InOrder True) (\x -> case x of EntryRewrite.InOrder True y -> Just y; _ -> Nothing)
    ]

-- | ChooseQuality's payload, @chooser@ defaulting to the controller.
chooseQuality :: Codec.Codec (PlayerRelation.Type.PlayerRelation, ChosenQuality.Type.ChosenQuality Keyword.Type.Keyword)
chooseQuality =
  Fields.object $
    (,)
      <$> Fields.defaulted "chooser" PlayerRelation.Type.You PlayerRelation.codec fst
      <*> Fields.required "quality" (ChosenQuality.codec Keyword.codec) snd

-- | The first choice is refused: ChoosePlayer spells it.
chooseAnotherPlayer :: Codec.Codec (ChoiceOrdinal.Type.ChoiceOrdinal, PlayerRelation.Type.PlayerRelation)
chooseAnotherPlayer =
  Fields.objectWith (\(ordinal, relation) -> if ordinal == ChoiceOrdinal.Type.First then Left (Text.pack "ChooseAnotherPlayer: the first choice is ChoosePlayer") else Right (ordinal, relation)) $
    (,)
      <$> Fields.required "ordinal" ChoiceOrdinal.codec fst
      <*> Fields.required "relation" PlayerRelation.codec snd

tagOf :: EntryRewrite.EntryRewrite ability effect -> String
tagOf x = case x of
  EntryRewrite.AsCopy {} -> "AsCopy"
  EntryRewrite.ChoiceOf {} -> "ChoiceOf"
  EntryRewrite.ChoiceByCoinFlip {} -> "ChoiceByCoinFlip"
  EntryRewrite.WithCounters {} -> "WithCounters"
  EntryRewrite.ChoiceOfCounters {} -> "ChoiceOfCounters"
  EntryRewrite.WithCounterOfEachKind {} -> "WithCounterOfEachKind"
  EntryRewrite.ChooseQuality {} -> "ChooseQuality"
  EntryRewrite.ChoosePlayer ChoiceOrdinal.Type.First _ False -> "ChoosePlayer"
  EntryRewrite.ChoosePlayer ChoiceOrdinal.Type.First _ True -> "SecretlyChoosePlayer"
  EntryRewrite.ChoosePlayer {} -> "ChooseAnotherPlayer"
  EntryRewrite.ChooseCardNames {} -> "ChooseCardNames"
  EntryRewrite.NameIt {} -> "NameIt"
  EntryRewrite.EntersWith {} -> "EntersWith"
  EntryRewrite.UnderControlOf {} -> "UnderControlOf"
  EntryRewrite.ReadAhead {} -> "ReadAhead"
  EntryRewrite.Riot {} -> "Riot"
  EntryRewrite.Unleash {} -> "Unleash"
  EntryRewrite.ChooseSide {} -> "ChooseSide"
  EntryRewrite.Sunburst {} -> "Sunburst"
  EntryRewrite.ModularSunburst {} -> "ModularSunburst"
  EntryRewrite.Bloodthirst {} -> "Bloodthirst"
  EntryRewrite.Tribute {} -> "Tribute"
  EntryRewrite.RevealAnyNumber {} -> "RevealAnyNumber"
  EntryRewrite.Compleated {} -> "Compleated"
  EntryRewrite.EntersTapState TapState.Tapped -> "Tapped"
  EntryRewrite.EntersTapState TapState.Untapped -> "Untapped"
  EntryRewrite.Prepared {} -> "Prepared"
  EntryRewrite.EntersAttacking {} -> "EntersAttacking"
  EntryRewrite.EntersTransformed {} -> "EntersTransformed"
  EntryRewrite.OrTapped {} -> "OrTapped"
  EntryRewrite.PayAnyLife {} -> "PayAnyLife"
  EntryRewrite.ActOnPermanents {} -> "ActOnPermanents"
  EntryRewrite.PayToEnter {} -> "PayToEnter"
  EntryRewrite.ExileFromGraveyard {} -> "ExileFromGraveyard"
  EntryRewrite.EntersAttachedTo {} -> "EntersAttachedTo"
  EntryRewrite.MergeInto {} -> "MergeInto"
  EntryRewrite.RunEffects EntryRun.AsEnters _ -> "RunEffects"
  EntryRewrite.RunEffects EntryRun.Alongside _ -> "RunAlongside"
  EntryRewrite.RunEffects EntryRun.ThenByPutter _ -> "ThenPutterRuns"
  EntryRewrite.InOrder False _ -> "InOrder"
  EntryRewrite.InOrder True _ -> "MayInOrder"
