{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerEffect where

import qualified Parun.Codec.ActivationCriteria as ActivationCriteria
import qualified Parun.Codec.AlternativeKeywordCost as AlternativeKeywordCost
import qualified Parun.Codec.AttackCost as AttackCost
import qualified Parun.Codec.BearersTrigger as BearersTrigger
import qualified Parun.Codec.BlockCost as BlockCost
import qualified Parun.Codec.CantSearchLibraries as CantSearchLibraries
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.CastFromZone as CastFromZone
import qualified Parun.Codec.CastsCounted as CastsCounted
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.CostModifier as CostModifier
import qualified Parun.Codec.CounterProhibition as CounterProhibition
import qualified Parun.Codec.DamagePattern as DamagePattern
import qualified Parun.Codec.DrawPlace as DrawPlace
import qualified Parun.Codec.DrawReveal as DrawReveal
import qualified Parun.Codec.EntriesTrigger as EntriesTrigger
import qualified Parun.Codec.ExtraVotes as ExtraVotes
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.ForbiddenAct as ForbiddenAct
import qualified Parun.Codec.FreeCast as FreeCast
import qualified Parun.Codec.GameOutcome as GameOutcome
import qualified Parun.Codec.HandedChoice as HandedChoice
import qualified Parun.Codec.HexproofExemption as HexproofExemption
import qualified Parun.Codec.InZone as InZone
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordRiderGrant as KeywordRiderGrant
import qualified Parun.Codec.LandAllowance as LandAllowance
import qualified Parun.Codec.LoyaltyGrant as LoyaltyGrant
import qualified Parun.Codec.ManaFilter as ManaFilter
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.Codec.ModifiedRoll as ModifiedRoll
import qualified Parun.Codec.Neighbor as Neighbor
import qualified Parun.Codec.PlayAsCopy as PlayAsCopy
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.PlayerRole as PlayerRole
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.Codec.PlotFromZone as PlotFromZone
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.Shows as Shows
import qualified Parun.Codec.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Codec.StackObjectKind as StackObjectKind
import qualified Parun.Codec.StateBasedAction as StateBasedAction
import qualified Parun.Codec.StatedFlip as StatedFlip
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.TapForMana as TapForMana
import qualified Parun.Codec.TargetRestriction as TargetRestriction
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CastsCounted as CastsCounted.Type
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.PlayerEffect as PlayerEffect

codec :: Codec.Codec PlayerEffect.PlayerEffect
codec =
  let filterCodec = Filter.codec Keyword.codec
      -- The source Filter absent, the empty And, is every source; the criteria
      -- absent, every ability of one.
      activationBan =
        Fields.object $
          (,)
            <$> Fields.defaulted "sources" (Filter.Type.And []) filterCodec fst
            <*> Fields.defaulted "criteria" Filter.everyActivation (ActivationCriteria.codec Keyword.codec) snd
      -- The type absent is mana kept as it is (Upwelling).
      unspentMana =
        Fields.object $
          (,)
            <$> Fields.required "mana" ManaFilter.codec fst
            <*> Fields.defaulted "becomes" Nothing (Common.maybe ManaType.codec) snd
      lifeForMana =
        Fields.object $
          (,)
            <$> Fields.required "life" Common.natural fst
            <*> Fields.required "mana" ManaType.codec snd
      -- The scope absent is every matching spell, not only a turn's first.
      flashGrant =
        Fields.object $
          (,)
            <$> Fields.required "matching" filterCodec fst
            <*> Fields.defaulted "onlyFirst" Nothing (Common.maybe TurnScope.codec) snd
      -- The chooser absent is CR 109.5's "you" of the row (Master Warcraft).
      handedChoice =
        Fields.object $
          (,)
            <$> Fields.defaulted "chooser" Nothing (Common.maybe PlayerRole.codec) fst
            <*> Fields.required "choice" HandedChoice.codec snd
      -- The filter absent is every spell, the counted absent every cast this
      -- turn (Rule of Law).
      castLimit =
        Fields.object $
          (,,)
            <$> Fields.defaulted "matching" (Filter.Type.And []) filterCodec (\(x, _, _) -> x)
            <*> Fields.required "count" Common.natural (\(_, x, _) -> x)
            <*> Fields.defaulted "counted" CastsCounted.Type.EachTurn CastsCounted.codec (\(_, _, x) -> x)
      -- The keywords absent are none: the next spell gains nothing (CR 611.2f).
      spellsYouCast =
        Fields.object $
          (,)
            <$> Fields.required "matching" filterCodec fst
            <*> Fields.defaulted "keywords" [] (Common.list Keyword.codec) snd
      -- The filter absent is every permanent the player controls.
      sbaExemption =
        Fields.object $
          (,)
            <$> Fields.required "action" StateBasedAction.codec fst
            <*> Fields.defaulted "matching" (Filter.Type.And []) filterCodec snd
      -- An empty pattern is all damage (Everlasting Torment).
      asThough =
        Fields.object $
          (,)
            <$> Fields.required "matching" DamagePattern.codec fst
            <*> Fields.required "keyword" Keyword.codec snd
      -- The exception absent is an attack on nobody (Angelic Arbiter).
      attackBan = Fields.object (Fields.defaulted "except" Nothing (Common.maybe Neighbor.codec) id)
      castBan =
        Fields.object $
          (,)
            <$> Fields.required "matching" filterCodec fst
            <*> Fields.defaulted "amount" Nothing (Common.maybe Quantity.codec) snd
      -- The quality absent is every spell and ability the scope's players control.
      targetingBan =
        Fields.object $
          (,,)
            <$> Fields.required "scope" PlayerScope.codec (\(y, _, _) -> y)
            <*> Fields.defaulted "quality" Nothing (Common.maybe filterCodec) (\(_, z, _) -> z)
            <*> Fields.defaulted "kind" Nothing (Common.maybe StackObjectKind.codec) (\(_, _, w) -> w)
   in Arm.tagged
        tagOf
        [ Arm.nullary "CantCastSpells" PlayerEffect.CantCastSpells,
          Arm.payload "CantActivateAbilities" activationBan (uncurry PlayerEffect.CantActivateAbilities) (\x -> case x of PlayerEffect.CantActivateAbilities y z -> Just (y, z); _ -> Nothing),
          Arm.payload "CantCastMoreThan" castLimit (\(y, z, w) -> PlayerEffect.CantCastMoreThan y z w) (\x -> case x of PlayerEffect.CantCastMoreThan y z w -> Just (y, z, w); _ -> Nothing),
          Arm.payload "ModifyCost" CostModifier.codec PlayerEffect.ModifyCost (\x -> case x of PlayerEffect.ModifyCost y -> Just y; _ -> Nothing),
          Arm.payload "AlternativeKeywordCost" AlternativeKeywordCost.codec PlayerEffect.AlternativeKeywordCost (\x -> case x of PlayerEffect.AlternativeKeywordCost y -> Just y; _ -> Nothing),
          Arm.payload "PlayAdditionalLands" LandAllowance.codec PlayerEffect.PlayAdditionalLands (\x -> case x of PlayerEffect.PlayAdditionalLands y -> Just y; _ -> Nothing),
          Arm.nullary "NoMaximumHandSize" PlayerEffect.NoMaximumHandSize,
          Arm.payload "SetMaximumHandSize" Quantity.codec PlayerEffect.SetMaximumHandSize (\x -> case x of PlayerEffect.SetMaximumHandSize y -> Just y; _ -> Nothing),
          Arm.payload "IncreaseMaximumHandSize" Common.natural PlayerEffect.IncreaseMaximumHandSize (\x -> case x of PlayerEffect.IncreaseMaximumHandSize y -> Just y; _ -> Nothing),
          Arm.payload "ReduceMaximumHandSize" Common.natural PlayerEffect.ReduceMaximumHandSize (\x -> case x of PlayerEffect.ReduceMaximumHandSize y -> Just y; _ -> Nothing),
          Arm.payload "IncreaseDevotion" Common.natural PlayerEffect.IncreaseDevotion (\x -> case x of PlayerEffect.IncreaseDevotion y -> Just y; _ -> Nothing),
          Arm.payload "PoisonTolerance" Common.natural PlayerEffect.PoisonTolerance (\x -> case x of PlayerEffect.PoisonTolerance y -> Just y; _ -> Nothing),
          Arm.payload "MultiplyCommanderDamage" Common.natural PlayerEffect.MultiplyCommanderDamage (\x -> case x of PlayerEffect.MultiplyCommanderDamage y -> Just y; _ -> Nothing),
          Arm.nullary "OneCommanderInCommandZone" PlayerEffect.OneCommanderInCommandZone,
          Arm.nullary "BargainsAnyPermanent" PlayerEffect.BargainsAnyPermanent,
          Arm.nullary "KeepsJumpStartSpells" PlayerEffect.KeepsJumpStartSpells,
          Arm.nullary "MayChooseOneOrMoreModes" PlayerEffect.MayChooseOneOrMoreModes,
          Arm.payload "SacrificesInterchangeably" (Common.set CardType.codec) PlayerEffect.SacrificesInterchangeably (\x -> case x of PlayerEffect.SacrificesInterchangeably y -> Just y; _ -> Nothing),
          Arm.payload "MaximumLifeTotal" Common.natural PlayerEffect.MaximumLifeTotal (\x -> case x of PlayerEffect.MaximumLifeTotal y -> Just y; _ -> Nothing),
          Arm.payload "DontLoseUnspentMana" unspentMana (uncurry PlayerEffect.DontLoseUnspentMana) (\x -> case x of PlayerEffect.DontLoseUnspentMana y z -> Just (y, z); _ -> Nothing),
          Arm.nullary "LoseLifeForUnspentMana" PlayerEffect.LoseLifeForUnspentMana,
          Arm.payload "MayPayLifeForMana" lifeForMana (uncurry PlayerEffect.MayPayLifeForMana) (\x -> case x of PlayerEffect.MayPayLifeForMana life mana -> Just (life, mana); _ -> Nothing),
          Arm.payload "MayPayLifeForSymbol" Color.codec PlayerEffect.MayPayLifeForSymbol (\x -> case x of PlayerEffect.MayPayLifeForSymbol y -> Just y; _ -> Nothing),
          Arm.payload "SpendManaAsThough" SpendManaAsThough.codec PlayerEffect.SpendManaAsThough (\x -> case x of PlayerEffect.SpendManaAsThough y -> Just y; _ -> Nothing),
          Arm.payload "CantBeTargetedBy" targetingBan (\(y, z, w) -> PlayerEffect.CantBeTargetedBy y z w) (\x -> case x of PlayerEffect.CantBeTargetedBy y z w -> Just (y, z, w); _ -> Nothing),
          Arm.payload "CastAsThoughItHadFlash" flashGrant (uncurry PlayerEffect.CastAsThoughItHadFlash) (\x -> case x of PlayerEffect.CastAsThoughItHadFlash y z -> Just (y, z); _ -> Nothing),
          Arm.payload "MayPlayAsThoughItHadFlash" filterCodec PlayerEffect.MayPlayAsThoughItHadFlash (\x -> case x of PlayerEffect.MayPlayAsThoughItHadFlash y -> Just y; _ -> Nothing),
          Arm.payload "KeywordRiderGrant" KeywordRiderGrant.codec PlayerEffect.KeywordRiderGrant (\x -> case x of PlayerEffect.KeywordRiderGrant y -> Just y; _ -> Nothing),
          Arm.payload "LoyaltyGrant" LoyaltyGrant.codec PlayerEffect.LoyaltyGrant (\x -> case x of PlayerEffect.LoyaltyGrant y -> Just y; _ -> Nothing),
          Arm.payload "MayTapForMana" TapForMana.codec PlayerEffect.MayTapForMana (\x -> case x of PlayerEffect.MayTapForMana y -> Just y; _ -> Nothing),
          Arm.payload "MayActivateAsController" filterCodec PlayerEffect.MayActivateAsController (\x -> case x of PlayerEffect.MayActivateAsController y -> Just y; _ -> Nothing),
          Arm.payload "CantBeCountered" CounterProhibition.codec PlayerEffect.CantBeCountered (\x -> case x of PlayerEffect.CantBeCountered y -> Just y; _ -> Nothing),
          Arm.payload "SpellsYouCast" spellsYouCast (uncurry PlayerEffect.SpellsYouCast) (\x -> case x of PlayerEffect.SpellsYouCast y z -> Just (y, z); _ -> Nothing),
          Arm.payload "AdaptIgnoringCounters" filterCodec PlayerEffect.AdaptIgnoringCounters (\x -> case x of PlayerEffect.AdaptIgnoringCounters y -> Just y; _ -> Nothing),
          Arm.payload "RestrictTargeting" (TargetRestriction.codec filterCodec) PlayerEffect.RestrictTargeting (\x -> case x of PlayerEffect.RestrictTargeting y -> Just y; _ -> Nothing),
          Arm.payload "TargetPastHexproof" HexproofExemption.codec PlayerEffect.TargetPastHexproof (\x -> case x of PlayerEffect.TargetPastHexproof y -> Just y; _ -> Nothing),
          Arm.payload "DamageCantBePrevented" DamagePattern.codec PlayerEffect.DamageCantBePrevented (\x -> case x of PlayerEffect.DamageCantBePrevented y -> Just y; _ -> Nothing),
          Arm.payload "DamageCantBeRedirected" DamagePattern.codec PlayerEffect.DamageCantBeRedirected (\x -> case x of PlayerEffect.DamageCantBeRedirected y -> Just y; _ -> Nothing),
          Arm.payload "DamageAsThoughSourceHad" asThough (uncurry PlayerEffect.DamageAsThoughSourceHad) (\x -> case x of PlayerEffect.DamageAsThoughSourceHad y z -> Just (y, z); _ -> Nothing),
          Arm.payload "CantSearchLibraries" CantSearchLibraries.codec PlayerEffect.CantSearchLibraries (\x -> case x of PlayerEffect.CantSearchLibraries y -> Just y; _ -> Nothing),
          Arm.payload "SearchesTopOfLibraries" Common.natural PlayerEffect.SearchesTopOfLibraries (\x -> case x of PlayerEffect.SearchesTopOfLibraries y -> Just y; _ -> Nothing),
          Arm.payload "HasProtectionFrom" filterCodec PlayerEffect.HasProtectionFrom (\x -> case x of PlayerEffect.HasProtectionFrom y -> Just y; _ -> Nothing),
          Arm.payload "StateBasedActionDoesntApply" sbaExemption (uncurry PlayerEffect.StateBasedActionDoesntApply) (\x -> case x of PlayerEffect.StateBasedActionDoesntApply y z -> Just (y, z); _ -> Nothing),
          Arm.nullary "CantSetSchemesInMotion" PlayerEffect.CantSetSchemesInMotion,
          Arm.nullary "BlankPlanarDieRollsAreChaos" PlayerEffect.BlankPlanarDieRollsAreChaos,
          Arm.payload "DrawsFrom" DrawPlace.codec PlayerEffect.DrawsFrom (\x -> case x of PlayerEffect.DrawsFrom y -> Just y; _ -> Nothing),
          Arm.nullary "PhasesReversed" PlayerEffect.PhasesReversed,
          Arm.nullary "TurnEffectsDontEnd" PlayerEffect.TurnEffectsDontEnd,
          Arm.nullary "StackReversed" PlayerEffect.StackReversed,
          Arm.nullary "TurnOrderReversed" PlayerEffect.TurnOrderReversed,
          Arm.nullary "LibraryTurnedOver" PlayerEffect.LibraryTurnedOver,
          Arm.payload "DrawsDuringDrawSteps" PlayerRelation.codec PlayerEffect.DrawsDuringDrawSteps (\x -> case x of PlayerEffect.DrawsDuringDrawSteps y -> Just y; _ -> Nothing),
          Arm.payload "EntriesTrigger" EntriesTrigger.codec PlayerEffect.EntriesTrigger (\x -> case x of PlayerEffect.EntriesTrigger y -> Just y; _ -> Nothing),
          Arm.payload "BearersTrigger" BearersTrigger.codec PlayerEffect.BearersTrigger (\x -> case x of PlayerEffect.BearersTrigger y -> Just y; _ -> Nothing),
          Arm.nullary "ControlledWhileSearching" PlayerEffect.ControlledWhileSearching,
          Arm.nullary "BlocksFromPiles" PlayerEffect.BlocksFromPiles,
          Arm.nullary "TargetsAtRandom" PlayerEffect.TargetsAtRandom,
          Arm.payload "HasSubtype" Subtype.codec PlayerEffect.HasSubtype (\x -> case x of PlayerEffect.HasSubtype y -> Just y; _ -> Nothing),
          Arm.nullary "DeletesNameInitial" PlayerEffect.DeletesNameInitial,
          Arm.payload "YouChoose" handedChoice (uncurry PlayerEffect.YouChoose) (\x -> case x of PlayerEffect.YouChoose y z -> Just (y, z); _ -> Nothing),
          Arm.nullary "ExilesFoundWhileSearching" PlayerEffect.ExilesFoundWhileSearching,
          Arm.payload "CantAttackWithCreatures" attackBan PlayerEffect.CantAttackWithCreatures (\x -> case x of PlayerEffect.CantAttackWithCreatures y -> Just y; _ -> Nothing),
          Arm.payload "CostToAttack" AttackCost.codec PlayerEffect.CostToAttack (\x -> case x of PlayerEffect.CostToAttack y -> Just y; _ -> Nothing),
          Arm.payload "CostToBlock" BlockCost.codec PlayerEffect.CostToBlock (\x -> case x of PlayerEffect.CostToBlock y -> Just y; _ -> Nothing),
          Arm.payload "CantCastMatching" castBan (uncurry PlayerEffect.CantCastMatching) (\x -> case x of PlayerEffect.CantCastMatching y z -> Just (y, z); _ -> Nothing),
          Arm.nullary "CastOnlyAtSorcerySpeed" PlayerEffect.CastOnlyAtSorcerySpeed,
          Arm.nullary "MayForetellDuringAnyTurn" PlayerEffect.MayForetellDuringAnyTurn,
          Arm.payload "CantPlayLands" filterCodec PlayerEffect.CantPlayLands (\x -> case x of PlayerEffect.CantPlayLands y -> Just y; _ -> Nothing),
          Arm.payload "CastFrom" CastFromZone.codec PlayerEffect.CastFrom (\x -> case x of PlayerEffect.CastFrom y -> Just y; _ -> Nothing),
          Arm.payload "PlayLandsFrom" InZone.codec PlayerEffect.PlayLandsFrom (\x -> case x of PlayerEffect.PlayLandsFrom y -> Just y; _ -> Nothing),
          Arm.payload "PlayAsCopy" PlayAsCopy.codec PlayerEffect.PlayAsCopy (\x -> case x of PlayerEffect.PlayAsCopy y -> Just y; _ -> Nothing),
          Arm.payload "PlotFrom" PlotFromZone.codec PlayerEffect.PlotFrom (\x -> case x of PlayerEffect.PlotFrom y -> Just y; _ -> Nothing),
          Arm.payload "PayRatherThanManaCost" FreeCast.codec PlayerEffect.PayRatherThanManaCost (\x -> case x of PlayerEffect.PayRatherThanManaCost y -> Just y; _ -> Nothing),
          Arm.payload "CantGetCounters" (Common.maybe PlayerCounterKind.codec) PlayerEffect.CantGetCounters (\x -> case x of PlayerEffect.CantGetCounters y -> Just y; _ -> Nothing),
          Arm.payload "StateCoinFlip" StatedFlip.codec PlayerEffect.StateCoinFlip (\x -> case x of PlayerEffect.StateCoinFlip y -> Just y; _ -> Nothing),
          Arm.payload "ModifyDieRoll" ModifiedRoll.codec PlayerEffect.ModifyDieRoll (\x -> case x of PlayerEffect.ModifyDieRoll y -> Just y; _ -> Nothing),
          Arm.payload "AdditionalVotes" ExtraVotes.codec PlayerEffect.AdditionalVotes (\x -> case x of PlayerEffect.AdditionalVotes y -> Just y; _ -> Nothing),
          Arm.payload "AdditionalSurveilCards" Common.natural PlayerEffect.AdditionalSurveilCards (\x -> case x of PlayerEffect.AdditionalSurveilCards y -> Just y; _ -> Nothing),
          Arm.payload "PutTappedAsYouCascade" filterCodec PlayerEffect.PutTappedAsYouCascade (\x -> case x of PlayerEffect.PutTappedAsYouCascade y -> Just y; _ -> Nothing),
          Arm.payload "Cant" ForbiddenAct.codec PlayerEffect.Cant (\x -> case x of PlayerEffect.Cant y -> Just y; _ -> Nothing),
          Arm.payload "Precluded" GameOutcome.codec PlayerEffect.Precluded (\x -> case x of PlayerEffect.Precluded y -> Just y; _ -> Nothing),
          Arm.payload "WinsOnceGone" (Common.nonEmpty PlayerRef.codec) PlayerEffect.WinsOnceGone (\x -> case x of PlayerEffect.WinsOnceGone y -> Just y; _ -> Nothing),
          Arm.payload "Shows" Shows.codec PlayerEffect.Shows (\x -> case x of PlayerEffect.Shows y -> Just y; _ -> Nothing),
          Arm.payload "RevealsDraw" DrawReveal.codec PlayerEffect.RevealsDraw (\x -> case x of PlayerEffect.RevealsDraw y -> Just y; _ -> Nothing)
        ]

tagOf :: PlayerEffect.PlayerEffect -> String
tagOf x = case x of
  PlayerEffect.CantCastSpells {} -> "CantCastSpells"
  PlayerEffect.CantActivateAbilities {} -> "CantActivateAbilities"
  PlayerEffect.CantCastMoreThan {} -> "CantCastMoreThan"
  PlayerEffect.ModifyCost {} -> "ModifyCost"
  PlayerEffect.AlternativeKeywordCost {} -> "AlternativeKeywordCost"
  PlayerEffect.PlayAdditionalLands {} -> "PlayAdditionalLands"
  PlayerEffect.NoMaximumHandSize {} -> "NoMaximumHandSize"
  PlayerEffect.SetMaximumHandSize {} -> "SetMaximumHandSize"
  PlayerEffect.IncreaseMaximumHandSize {} -> "IncreaseMaximumHandSize"
  PlayerEffect.ReduceMaximumHandSize {} -> "ReduceMaximumHandSize"
  PlayerEffect.IncreaseDevotion {} -> "IncreaseDevotion"
  PlayerEffect.PoisonTolerance {} -> "PoisonTolerance"
  PlayerEffect.MultiplyCommanderDamage {} -> "MultiplyCommanderDamage"
  PlayerEffect.OneCommanderInCommandZone -> "OneCommanderInCommandZone"
  PlayerEffect.BargainsAnyPermanent -> "BargainsAnyPermanent"
  PlayerEffect.KeepsJumpStartSpells -> "KeepsJumpStartSpells"
  PlayerEffect.MayChooseOneOrMoreModes -> "MayChooseOneOrMoreModes"
  PlayerEffect.SacrificesInterchangeably {} -> "SacrificesInterchangeably"
  PlayerEffect.MaximumLifeTotal {} -> "MaximumLifeTotal"
  PlayerEffect.DontLoseUnspentMana {} -> "DontLoseUnspentMana"
  PlayerEffect.LoseLifeForUnspentMana {} -> "LoseLifeForUnspentMana"
  PlayerEffect.MayPayLifeForMana {} -> "MayPayLifeForMana"
  PlayerEffect.MayPayLifeForSymbol _ -> "MayPayLifeForSymbol"
  PlayerEffect.SpendManaAsThough {} -> "SpendManaAsThough"
  PlayerEffect.CantBeTargetedBy {} -> "CantBeTargetedBy"
  PlayerEffect.CastAsThoughItHadFlash {} -> "CastAsThoughItHadFlash"
  PlayerEffect.MayPlayAsThoughItHadFlash {} -> "MayPlayAsThoughItHadFlash"
  PlayerEffect.KeywordRiderGrant {} -> "KeywordRiderGrant"
  PlayerEffect.LoyaltyGrant {} -> "LoyaltyGrant"
  PlayerEffect.MayTapForMana {} -> "MayTapForMana"
  PlayerEffect.MayActivateAsController {} -> "MayActivateAsController"
  PlayerEffect.CantBeCountered {} -> "CantBeCountered"
  PlayerEffect.SpellsYouCast {} -> "SpellsYouCast"
  PlayerEffect.AdaptIgnoringCounters {} -> "AdaptIgnoringCounters"
  PlayerEffect.RestrictTargeting {} -> "RestrictTargeting"
  PlayerEffect.TargetPastHexproof {} -> "TargetPastHexproof"
  PlayerEffect.DamageCantBePrevented {} -> "DamageCantBePrevented"
  PlayerEffect.DamageCantBeRedirected {} -> "DamageCantBeRedirected"
  PlayerEffect.DamageAsThoughSourceHad {} -> "DamageAsThoughSourceHad"
  PlayerEffect.CantSearchLibraries {} -> "CantSearchLibraries"
  PlayerEffect.SearchesTopOfLibraries {} -> "SearchesTopOfLibraries"
  PlayerEffect.HasProtectionFrom {} -> "HasProtectionFrom"
  PlayerEffect.StateBasedActionDoesntApply {} -> "StateBasedActionDoesntApply"
  PlayerEffect.CantSetSchemesInMotion {} -> "CantSetSchemesInMotion"
  PlayerEffect.BlankPlanarDieRollsAreChaos {} -> "BlankPlanarDieRollsAreChaos"
  PlayerEffect.DrawsFrom {} -> "DrawsFrom"
  PlayerEffect.PhasesReversed {} -> "PhasesReversed"
  PlayerEffect.TurnEffectsDontEnd {} -> "TurnEffectsDontEnd"
  PlayerEffect.StackReversed {} -> "StackReversed"
  PlayerEffect.TurnOrderReversed {} -> "TurnOrderReversed"
  PlayerEffect.LibraryTurnedOver {} -> "LibraryTurnedOver"
  PlayerEffect.DrawsDuringDrawSteps {} -> "DrawsDuringDrawSteps"
  PlayerEffect.EntriesTrigger {} -> "EntriesTrigger"
  PlayerEffect.BearersTrigger {} -> "BearersTrigger"
  PlayerEffect.ControlledWhileSearching {} -> "ControlledWhileSearching"
  PlayerEffect.BlocksFromPiles {} -> "BlocksFromPiles"
  PlayerEffect.TargetsAtRandom {} -> "TargetsAtRandom"
  PlayerEffect.HasSubtype {} -> "HasSubtype"
  PlayerEffect.DeletesNameInitial -> "DeletesNameInitial"
  PlayerEffect.YouChoose {} -> "YouChoose"
  PlayerEffect.ExilesFoundWhileSearching {} -> "ExilesFoundWhileSearching"
  PlayerEffect.CantAttackWithCreatures {} -> "CantAttackWithCreatures"
  PlayerEffect.CostToAttack {} -> "CostToAttack"
  PlayerEffect.CostToBlock {} -> "CostToBlock"
  PlayerEffect.CantCastMatching {} -> "CantCastMatching"
  PlayerEffect.PutTappedAsYouCascade {} -> "PutTappedAsYouCascade"
  PlayerEffect.CastOnlyAtSorcerySpeed {} -> "CastOnlyAtSorcerySpeed"
  PlayerEffect.MayForetellDuringAnyTurn {} -> "MayForetellDuringAnyTurn"
  PlayerEffect.CantPlayLands {} -> "CantPlayLands"
  PlayerEffect.PlayAsCopy {} -> "PlayAsCopy"
  PlayerEffect.CastFrom {} -> "CastFrom"
  PlayerEffect.PlayLandsFrom {} -> "PlayLandsFrom"
  PlayerEffect.PlotFrom {} -> "PlotFrom"
  PlayerEffect.PayRatherThanManaCost {} -> "PayRatherThanManaCost"
  PlayerEffect.CantGetCounters {} -> "CantGetCounters"
  PlayerEffect.StateCoinFlip {} -> "StateCoinFlip"
  PlayerEffect.ModifyDieRoll {} -> "ModifyDieRoll"
  PlayerEffect.AdditionalVotes {} -> "AdditionalVotes"
  PlayerEffect.AdditionalSurveilCards {} -> "AdditionalSurveilCards"
  PlayerEffect.Cant {} -> "Cant"
  PlayerEffect.Precluded {} -> "Precluded"
  PlayerEffect.WinsOnceGone {} -> "WinsOnceGone"
  PlayerEffect.Shows {} -> "Shows"
  PlayerEffect.RevealsDraw {} -> "RevealsDraw"
