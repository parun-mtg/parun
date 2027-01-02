{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerEffectSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Filter as Filter.Codec
import qualified Parun.Codec.PlayerEffect as PlayerEffect
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.ActivationCriteria as ActivationCriteria
import qualified Parun.Types.Affected as Affected
import qualified Parun.Types.AttackCost as AttackCost
import qualified Parun.Types.AttackCostScope as AttackCostScope
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Audience as Audience
import qualified Parun.Types.BearersTrigger as BearersTrigger
import qualified Parun.Types.BlockCost as BlockCost
import qualified Parun.Types.CantSearchLibraries as CantSearchLibraries
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CastsCounted as CastsCounted
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopiedFrom as CopiedFrom
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostChange as CostChange
import qualified Parun.Types.CostModifier as CostModifier
import qualified Parun.Types.CostSubject as CostSubject
import qualified Parun.Types.CountedAgainst as CountedAgainst
import qualified Parun.Types.CounterProhibition as CounterProhibition
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DrawPlace as DrawPlace
import qualified Parun.Types.DrawReveal as DrawReveal
import qualified Parun.Types.EntriesTrigger as EntriesTrigger
import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.ExtraVotes as ExtraVotes
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ForbiddenAct as ForbiddenAct
import qualified Parun.Types.FreeCast as FreeCast
import qualified Parun.Types.GameOutcome as GameOutcome
import qualified Parun.Types.HandedChoice as HandedChoice
import qualified Parun.Types.HexproofExemption as HexproofExemption
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.KeywordRiderGrant as KeywordRiderGrant
import qualified Parun.Types.LandAllowance as LandAllowance
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.LoyaltyClause as LoyaltyClause
import qualified Parun.Types.LoyaltyGrant as LoyaltyGrant
import qualified Parun.Types.LoyaltyKind as LoyaltyKind
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ModifiedRoll as ModifiedRoll
import qualified Parun.Types.Neighbor as Neighbor
import qualified Parun.Types.PairwiseFrame as PairwiseFrame
import qualified Parun.Types.PerCreature as PerCreature
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.PlayAsCopy as PlayAsCopy
import qualified Parun.Types.PlayedAs as PlayedAs
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerRole as PlayerRole
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlotFromZone as PlotFromZone
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RerollReach as RerollReach
import qualified Parun.Types.RevealObligation as RevealObligation
import qualified Parun.Types.RiderClause as RiderClause
import qualified Parun.Types.RollModifier as RollModifier
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.ShownCards as ShownCards
import qualified Parun.Types.Shows as Shows
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpendManaAsThough as SpendManaAsThough
import qualified Parun.Types.SpendScope as SpendScope
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.StateBasedAction as StateBasedAction
import qualified Parun.Types.StatedFlip as StatedFlip
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapForMana as TapForMana
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TargetRestriction as TargetRestriction
import qualified Parun.Types.TargetStance as TargetStance
import qualified Parun.Types.TriggeringMove as TriggeringMove
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Untargetable as Untargetable
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerEffect" $ do
  -- CR 601.3 / Silence.
  Spec.it s "CantCastSpells" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.CantCastSpells
      " {\"type\":\"CantCastSpells\"} "
  -- CR 601.3 / Rule of Law.
  Spec.it s "CantCastMoreThan" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantCastMoreThan (Filter.And []) 1 CastsCounted.EachTurn)
      " {\"type\":\"CantCastMoreThan\",\"value\":{\"count\":1}} "
  -- CR 601.3 / Phyrexian Censor: the limit counts only matching spells.
  Spec.it s "CantCastMoreThan matching" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantCastMoreThan (Filter.Not (Filter.HasSubtype (Subtype.Listed ListedSubtype.Phyrexian))) 1 CastsCounted.EachTurn)
      " {\"type\":\"CantCastMoreThan\",\"value\":{\"matching\":{\"type\":\"Not\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Phyrexian\"}},\"count\":1}} "
  -- CR 601.3 / Irencrag Feat: the limit counts only the casts after it began.
  Spec.it s "CantCastMoreThan counted" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantCastMoreThan (Filter.And []) 1 CastsCounted.FromNow)
      " {\"type\":\"CantCastMoreThan\",\"value\":{\"count\":1,\"counted\":{\"type\":\"FromNow\"}}} "
  -- CR 613.11 / 601.2f / Thalia: the tag Parun.Codec.CostModifier's payload rides.
  Spec.it s "ModifyCost" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.ModifyCost (CostModifier.MkCostModifier CostSubject.Spells (Filter.Not (Filter.HasCardType CardType.Creature)) Nothing 1 Nothing Nothing CountedAgainst.ChangeSource Nothing (CostChange.Increase (ManaCost.MkManaCost [ManaSymbol.Generic 1]))))
      " {\"type\":\"ModifyCost\",\"value\":{\"subject\":{\"type\":\"Spells\"},\"matching\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"change\":{\"type\":\"Increase\",\"value\":[{\"type\":\"Generic\",\"value\":1}]}}} "
  -- CR 305.2 / Exploration.
  Spec.it s "PlayAdditionalLands, Exploration's one" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PlayAdditionalLands (LandAllowance.Additional (Quantity.Literal 1)))
      " {\"type\":\"PlayAdditionalLands\",\"value\":{\"type\":\"Additional\",\"value\":{\"type\":\"Literal\",\"value\":1}}} "
  -- CR 305.2 / Azusa, Lost but Seeking: the OTHER amount, so a codec that
  -- dropped the payload would round-trip one of these and not both.
  Spec.it s "PlayAdditionalLands, Azusa's two" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PlayAdditionalLands (LandAllowance.Additional (Quantity.Literal 2)))
      " {\"type\":\"PlayAdditionalLands\",\"value\":{\"type\":\"Additional\",\"value\":{\"type\":\"Literal\",\"value\":2}}} "
  -- CR 305.2 / Naya.
  Spec.it s "PlayAdditionalLands, Naya's any number" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PlayAdditionalLands LandAllowance.AnyNumber)
      " {\"type\":\"PlayAdditionalLands\",\"value\":{\"type\":\"AnyNumber\"}} "
  -- CR 402.2 / Reliquary Tower.
  Spec.it s "NoMaximumHandSize" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.NoMaximumHandSize
      " {\"type\":\"NoMaximumHandSize\"} "
  -- CR 402.2 / The Ten Rings. This is the shape data/cards/the-ten-rings.json
  -- carries.
  Spec.it s "SetMaximumHandSize, The Ten Rings' ten" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.SetMaximumHandSize (Quantity.Literal 10))
      " {\"type\":\"SetMaximumHandSize\",\"value\":{\"type\":\"Literal\",\"value\":10}} "
  -- CR 402.2 / Cursed Rack: the OTHER number, so a codec that dropped the payload
  -- would round-trip one of these and not both.
  Spec.it s "SetMaximumHandSize, Cursed Rack's four" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.SetMaximumHandSize (Quantity.Literal 4))
      " {\"type\":\"SetMaximumHandSize\",\"value\":{\"type\":\"Literal\",\"value\":4}} "
  -- CR 402.2 / 613.11 / Minamo Scrollkeeper. This is the shape
  -- data/cards/minamo-scrollkeeper.json carries.
  Spec.it s "IncreaseMaximumHandSize, Minamo Scrollkeeper's one" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.IncreaseMaximumHandSize 1)
      " {\"type\":\"IncreaseMaximumHandSize\",\"value\":1} "
  -- CR 402.2 / 613.11 / Gnat Miser. This is the shape
  -- data/cards/gnat-miser.json carries -- a DIFFERENT tag from the increase
  -- above, not the same tag with a sign, and the two cases together are what a
  -- codec collapsing the pair would fail.
  Spec.it s "ReduceMaximumHandSize, Gnat Miser's one" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.ReduceMaximumHandSize 1)
      " {\"type\":\"ReduceMaximumHandSize\",\"value\":1} "
  -- CR 402.2: the OTHER number on the reducing arm, so a codec that dropped the
  -- payload would round-trip one of these and not both. Thought Nibbler prints
  -- this two; no file in data/cards/ carries it.
  Spec.it s "ReduceMaximumHandSize, a second number" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.ReduceMaximumHandSize 2)
      " {\"type\":\"ReduceMaximumHandSize\",\"value\":2} "
  -- CR 700.5a / Altar of the Pantheon. This is the shape
  -- data/cards/altar-of-the-pantheon.json carries.
  Spec.it s "IncreaseDevotion, Altar of the Pantheon's one" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.IncreaseDevotion 1)
      " {\"type\":\"IncreaseDevotion\",\"value\":1} "
  Spec.it s "MaximumLifeTotal" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.MaximumLifeTotal 1)
      " {\"type\":\"MaximumLifeTotal\",\"value\":1} "
  -- CR 500.5 / 703.4q / Upwelling: no mana type named.
  Spec.it s "DontLoseUnspentMana, Upwelling's whole pool" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DontLoseUnspentMana ManaFilter.Any Nothing)
      " {\"type\":\"DontLoseUnspentMana\",\"value\":{\"mana\":{\"type\":\"Any\"}}} "
  -- CR 106.1a: the OTHER filter, so a codec that dropped the payload would
  -- round-trip one of these and not both.
  Spec.it s "DontLoseUnspentMana, Omnath's green only" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DontLoseUnspentMana (ManaFilter.OfType (ManaType.Colored Color.Green)) Nothing)
      " {\"type\":\"DontLoseUnspentMana\",\"value\":{\"mana\":{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"Green\"}}}} "
  -- CR 614.1a / Ozai, the Phoenix King: the type the lost mana becomes.
  Spec.it s "DontLoseUnspentMana, Ozai's lost mana becoming red" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DontLoseUnspentMana ManaFilter.Any (Just (ManaType.Colored Color.Red)))
      " {\"type\":\"DontLoseUnspentMana\",\"value\":{\"mana\":{\"type\":\"Any\"},\"becomes\":{\"type\":\"Colored\",\"value\":\"Red\"}}} "
  Spec.it s "MayPayLifeForMana, Channel's life for mana" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.MayPayLifeForMana 1 ManaType.Colorless)
      " {\"type\":\"MayPayLifeForMana\",\"value\":{\"life\":1,\"mana\":{\"type\":\"Colorless\"}}} "
  Spec.it s "MayPayLifeForSymbol, K'rrik's 2 life for each {B}" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.MayPayLifeForSymbol Color.Black)
      " {\"type\":\"MayPayLifeForSymbol\",\"value\":\"Black\"} "
  -- CR 500.5 / 119.3 / Yurlok of Scorch Thrash: nullary, the sentence naming no
  -- mana to narrow by.
  Spec.it s "LoseLifeForUnspentMana, Yurlok's mana burn" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.LoseLifeForUnspentMana
      " {\"type\":\"LoseLifeForUnspentMana\"} "
  -- CR 609.4b / Celestial Dawn's mana sentence, whose two clauses are one
  -- PlayerEffect entry each -- a codec that dropped the payload's `only` would
  -- round-trip one of them and not both.
  Spec.it s "SpendManaAsThough, Celestial Dawn's permission" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      ( PlayerEffect.SpendManaAsThough
          SpendManaAsThough.MkSpendManaAsThough
            { SpendManaAsThough.which = ManaFilter.OfType (ManaType.Colored Color.White),
              SpendManaAsThough.asThough = Set.singleton (ManaType.Colored Color.Blue),
              SpendManaAsThough.only = False,
              SpendManaAsThough.scope = SpendScope.EveryPayment,
              SpendManaAsThough.manaCost = False
            }
      )
      " {\"type\":\"SpendManaAsThough\",\"value\":{\"which\":{\"type\":\"OfType\",\"value\":{\"type\":\"Colored\",\"value\":\"White\"}},\"asThough\":[{\"type\":\"Colored\",\"value\":\"Blue\"}],\"only\":false}} "
  Spec.it s "SpendManaAsThough, Celestial Dawn's restriction" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      ( PlayerEffect.SpendManaAsThough
          SpendManaAsThough.MkSpendManaAsThough
            { SpendManaAsThough.which = ManaFilter.NotOfType (ManaType.Colored Color.White),
              SpendManaAsThough.asThough = Set.singleton ManaType.Colorless,
              SpendManaAsThough.only = True,
              SpendManaAsThough.scope = SpendScope.EveryPayment,
              SpendManaAsThough.manaCost = False
            }
      )
      " {\"type\":\"SpendManaAsThough\",\"value\":{\"which\":{\"type\":\"NotOfType\",\"value\":{\"type\":\"Colored\",\"value\":\"White\"}},\"asThough\":[{\"type\":\"Colorless\"}],\"only\":true}} "
  -- CR 702.18a / Ivory Mask: shroud names no player, so the scope is everybody.
  Spec.it s "CantBeTargetedBy, shroud's EachPlayer" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.AnyPlayer) Nothing Nothing)
      " {\"type\":\"CantBeTargetedBy\",\"value\":{\"scope\":{\"type\":\"AnyPlayer\"}}} "
  -- CR 702.11c: the OTHER scope, so a codec that dropped the payload would
  -- round-trip one of these and not both.
  Spec.it s "CantBeTargetedBy, hexproof's Opponents" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.Opponent) Nothing Nothing)
      " {\"type\":\"CantBeTargetedBy\",\"value\":{\"scope\":{\"type\":\"Opponent\"}}} "
  -- CR 702.11d: the optional quality, so a codec that dropped it would round-trip
  -- the two above and not this.
  Spec.it s "CantBeTargetedBy, hexproof from a quality" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.Opponent) (Just (Filter.And [])) Nothing)
      " {\"type\":\"CantBeTargetedBy\",\"value\":{\"quality\":{\"type\":\"And\",\"value\":[]},\"scope\":{\"type\":\"Opponent\"}}} "
  -- CR 115.1 / Peace Talks: the optional kind, so a codec that dropped it would
  -- round-trip the three above and not this.
  Spec.it s "CantBeTargetedBy, one kind of spell or ability" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantBeTargetedBy (PlayerScope.Related PlayerRelation.AnyPlayer) Nothing (Just StackObjectKind.ActivatedAbility))
      " {\"type\":\"CantBeTargetedBy\",\"value\":{\"kind\":\"ActivatedAbility\",\"scope\":{\"type\":\"AnyPlayer\"}}} "
  -- CR 601.3b / Vedalken Orrery: "spells" names no quality, so the filter is the
  -- trivial predicate. This is the shape data/cards/vedalken-orrery.json carries.
  Spec.it s "CastAsThoughItHadFlash, Vedalken Orrery's unqualified spells" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CastAsThoughItHadFlash (Filter.And []) Nothing)
      " {\"type\":\"CastAsThoughItHadFlash\",\"value\":{\"matching\":{\"type\":\"And\",\"value\":[]}}} "
  -- Radagast of Rhosgobel's "the first creature spell you cast each turn".
  Spec.it s "CastAsThoughItHadFlash, only the first each turn" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CastAsThoughItHadFlash (Filter.HasCardType CardType.Creature) (Just (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer))))
      " {\"type\":\"CastAsThoughItHadFlash\",\"value\":{\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"onlyFirst\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}}}} "
  -- CR 601.1a / Scout's Warning: the PLAY-scoped sibling, carrying its Filter.
  Spec.it s "MayPlayAsThoughItHadFlash, Scout's Warning's creature card" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.MayPlayAsThoughItHadFlash (Filter.HasCardType CardType.Creature))
      " {\"type\":\"MayPlayAsThoughItHadFlash\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- CR 602.5d / Leonin Shikari: "equip abilities", the family with its cost dropped,
  -- of any permanent.
  Spec.it s "KeywordRiderGrant, Leonin Shikari's equip abilities" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      ( PlayerEffect.KeywordRiderGrant
          KeywordRiderGrant.MkKeywordRiderGrant
            { KeywordRiderGrant.abilities = Just (KeywordDesignator.OfFamily KeywordFamily.Equip),
              KeywordRiderGrant.relaxes = RiderClause.InstantSpeed,
              KeywordRiderGrant.permanents = Filter.And []
            }
      )
      " {\"type\":\"KeywordRiderGrant\",\"value\":{\"abilities\":{\"type\":\"OfFamily\",\"value\":\"Equip\"},\"relaxes\":{\"type\":\"InstantSpeed\"},\"permanents\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 606.3 / The Wandering Emperor: "her loyalty abilities", the source itself.
  Spec.it s "LoyaltyGrant, The Wandering Emperor's own" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.LoyaltyGrant (LoyaltyGrant.MkLoyaltyGrant LoyaltyClause.Window Filter.IsSource Nothing))
      " {\"type\":\"LoyaltyGrant\",\"value\":{\"relaxes\":{\"type\":\"Window\"},\"permanents\":{\"type\":\"IsSource\"}}} "
  -- CR 602.2 / Piracy: "you may tap lands you don't control for mana".
  Spec.it s "MayActivateAsController" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.MayActivateAsController (Filter.HasCardType CardType.Artifact))
      " {\"type\":\"MayActivateAsController\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}} "
  Spec.it s "MayTapForMana, Piracy's" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.MayTapForMana (TapForMana.MkTapForMana (Filter.HasCardType CardType.Land) Nothing))
      " {\"type\":\"MayTapForMana\",\"value\":{\"permanents\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  -- CR 601.3b's "certain qualities" (Yeva, Nature's Herald), so a codec that
  -- dropped the payload would round-trip one of these and not both.
  Spec.it s "CastAsThoughItHadFlash, a filter that names qualities" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CastAsThoughItHadFlash (Filter.And [Filter.HasColor Color.Green, Filter.HasCardType CardType.Creature]) Nothing)
      " {\"type\":\"CastAsThoughItHadFlash\",\"value\":{\"matching\":{\"type\":\"And\",\"value\":[{\"type\":\"HasColor\",\"value\":\"Green\"},{\"type\":\"HasCardType\",\"value\":\"Creature\"}]}}} "
  -- CR 701.6a, twice for CastAsThoughItHadFlash's reason: Spider-Punk narrows by
  -- nothing and Prowling Serpopard narrows by a card type, so a codec that
  -- dropped the payload would round-trip one of these and not both. WHOSE spells
  -- is the CARRIER's scope (Parun.Codec.PlayerStaticAbility) and never rides here.
  Spec.it s "CantBeCountered, an empty filter" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantBeCountered (CounterProhibition.MkCounterProhibition (Filter.And []) (Filter.And [])))
      " {\"type\":\"CantBeCountered\",\"value\":{\"countered\":{\"type\":\"And\",\"value\":[]}}} "
  Spec.it s "CantBeCountered, a filter that names qualities" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantBeCountered (CounterProhibition.MkCounterProhibition (Filter.HasCardType CardType.Creature) (Filter.And [])))
      " {\"type\":\"CantBeCountered\",\"value\":{\"countered\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Autumn's Veil's "by blue or black spells": the counterers' key.
  Spec.it s "CantBeCountered, counterers that name qualities" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantBeCountered (CounterProhibition.MkCounterProhibition (Filter.Not Filter.IsAbility) (Filter.HasColor Color.Blue)))
      " {\"type\":\"CantBeCountered\",\"value\":{\"countered\":{\"type\":\"Not\",\"value\":{\"type\":\"IsAbility\"}},\"counterers\":{\"type\":\"HasColor\",\"value\":\"Blue\"}}} "
  -- CR 611.2a / Theorist's Proxy: the marker the next spell's cast uses up.
  Spec.it s "SpellsYouCast" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.SpellsYouCast (Filter.And []) [])
      " {\"type\":\"SpellsYouCast\",\"value\":{\"matching\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 611.2f / Wand of the Worldsoul: the keywords the next spell has.
  Spec.it s "SpellsYouCast, giving a keyword" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.SpellsYouCast (Filter.And []) [Keyword.Convoke TapState.Tapped])
      " {\"type\":\"SpellsYouCast\",\"value\":{\"keywords\":[{\"type\":\"Convoke\"}],\"matching\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 701.46a / 609.4 / Biomancer's Familiar: the bound target, as a Filter.
  Spec.it s "AdaptIgnoringCounters" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.AdaptIgnoringCounters (Filter.IsBound (SlotName.MkSlotName (Text.pack "target"))))
      " {\"type\":\"AdaptIgnoringCounters\",\"value\":{\"type\":\"IsBound\",\"value\":\"target\"}} "
  -- CR 115 / 101.2 / Autumn's Veil: a targeting restriction whose affected set
  -- is a Filter.
  Spec.it s "RestrictTargeting" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.RestrictTargeting (TargetRestriction.MkTargetRestriction (Filter.HasCardType CardType.Creature) StackObjectKind.Spell (Filter.HasColor Color.Black) Nothing TargetStance.CantBeChosen))
      " {\"type\":\"RestrictTargeting\",\"value\":{\"affected\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"aimers\":{\"type\":\"HasColor\",\"value\":\"Black\"},\"kind\":\"Spell\"}} "
  -- CR 702.11e / Detection Tower: the tag around the payload
  -- Parun.Codec.HexproofExemptionSpec covers.
  Spec.it s "TargetPastHexproof" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.TargetPastHexproof (HexproofExemption.MkHexproofExemption (Filter.HasCardType CardType.Creature) True Untargetable.Hexproof))
      " {\"type\":\"TargetPastHexproof\",\"value\":{\"permanents\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"players\":true}} "
  -- CR 615.12 / Spider-Punk, whose sentence names no quality of the damage: the
  -- pattern that admits everything, whose every field is its default, so the
  -- payload is an empty object rather than absent. WHOSE damage is the carrier's
  -- scope (Parun.Codec.PlayerStaticAbility) rather than anything riding here.
  Spec.it s "DamageCantBePrevented, naming no quality of the damage" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DamageCantBePrevented (DamagePattern.MkDamagePattern Nothing (Filter.And []) Nothing Nothing Nothing Nothing Nothing Nothing))
      " {\"type\":\"DamageCantBePrevented\",\"value\":{}} "
  -- CR 615.12 narrowed / Excruciator, "damage that would be dealt by this
  -- creature": the same effect keyed to its own source (Filter.IsSource),
  -- which is what makes the payload worth carrying.
  Spec.it s "DamageCantBePrevented, naming its own source" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DamageCantBePrevented (DamagePattern.MkDamagePattern Nothing Filter.IsSource Nothing Nothing Nothing Nothing Nothing Nothing))
      " {\"type\":\"DamageCantBePrevented\",\"value\":{\"whatSource\":{\"type\":\"IsSource\"}}} "
  -- CR 614.17 / Lava Burst, "if Lava Burst would deal damage to a creature, that
  -- damage can't be ... dealt instead to another permanent or player": the
  -- redirection twin, narrowed on both of the pattern's printed halves at once.
  Spec.it s "DamageCantBeRedirected, naming its own source and a recipient" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DamageCantBeRedirected (DamagePattern.MkDamagePattern Nothing Filter.IsSource (Just (Filter.HasCardType CardType.Creature)) Nothing Nothing Nothing Nothing Nothing))
      " {\"type\":\"DamageCantBeRedirected\",\"value\":{\"whatRecipient\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"whatSource\":{\"type\":\"IsSource\"}}} "
  -- CR 120.3 / Phyrexian Unlife: damage dealt to you as though its source had
  -- infect.
  Spec.it s "DamageAsThoughSourceHad, dealt to you" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DamageAsThoughSourceHad (DamagePattern.MkDamagePattern Nothing (Filter.And []) Nothing (Just (ControllerRelation.Related PlayerRelation.You)) Nothing Nothing Nothing Nothing) Keyword.Infect)
      " {\"type\":\"DamageAsThoughSourceHad\",\"value\":{\"matching\":{\"whoRecipient\":{\"type\":\"You\"}},\"keyword\":{\"type\":\"Infect\"}}} "
  -- CR 701.23 / Leonin Arbiter.
  Spec.it s "CantSearchLibraries" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantSearchLibraries CantSearchLibraries.MkCantSearchLibraries {CantSearchLibraries.library = PlayerScope.Related PlayerRelation.AnyPlayer, CantSearchLibraries.cause = PlayerScope.Related PlayerRelation.AnyPlayer, CantSearchLibraries.price = Nothing})
      " {\"type\":\"CantSearchLibraries\",\"value\":{\"library\":{\"type\":\"AnyPlayer\"},\"cause\":{\"type\":\"AnyPlayer\"}}} "
  -- CR 701.23f as Aven Mindcensor prints it, and the wire form
  -- data/cards/aven-mindcensor.json writes.
  Spec.it s "SearchesTopOfLibraries, Aven Mindcensor's four" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.SearchesTopOfLibraries 4)
      " {\"type\":\"SearchesTopOfLibraries\",\"value\":4} "
  -- CR 702.16j / The Stasis Coffin: "protection from everything" as the empty
  -- conjunction.
  Spec.it s "HasProtectionFrom" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.HasProtectionFrom (Filter.And []))
      " {\"type\":\"HasProtectionFrom\",\"value\":{\"type\":\"And\",\"value\":[]}} "
  -- CR 704.5j / Hall of Echoes.
  Spec.it s "StateBasedActionDoesntApply" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.StateBasedActionDoesntApply StateBasedAction.LegendRule (Filter.And []))
      " {\"type\":\"StateBasedActionDoesntApply\",\"value\":{\"action\":\"LegendRule\"}} "
  -- CR 704.5j / Spider-Verse.
  Spec.it s "StateBasedActionDoesntApply with a filter" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.StateBasedActionDoesntApply StateBasedAction.LegendRule (Filter.Not (Filter.And [])))
      " {\"type\":\"StateBasedActionDoesntApply\",\"value\":{\"action\":\"LegendRule\",\"matching\":{\"type\":\"Not\",\"value\":{\"type\":\"And\",\"value\":[]}}}} "
  -- CR 701.32 / All in Good Time.
  Spec.it s "CantSetSchemesInMotion" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.CantSetSchemesInMotion
      " {\"type\":\"CantSetSchemesInMotion\"} "
  -- CR 901.9b / Chaotic Aether.
  Spec.it s "BlankPlanarDieRollsAreChaos" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.BlankPlanarDieRollsAreChaos
      " {\"type\":\"BlankPlanarDieRollsAreChaos\"} "
  -- CR 121.1 / River Song.
  Spec.it s "DrawsFrom" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DrawsFrom DrawPlace.Bottom)
      " {\"type\":\"DrawsFrom\",\"value\":\"Bottom\"} "
  -- CR 500.1 / Topsy Turvy.
  Spec.it s "PhasesReversed" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.PhasesReversed
      " {\"type\":\"PhasesReversed\"} "
  -- CR 514.2: Staying Power.
  Spec.it s "TurnEffectsDontEnd" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.TurnEffectsDontEnd
      " {\"type\":\"TurnEffectsDontEnd\"} "
  -- CR 405.5 / Queue of Beetles.
  Spec.it s "PoisonTolerance, Burn the Phyresis's two" $
    CommonSpec.assertCodec s PlayerEffect.codec (PlayerEffect.PoisonTolerance 2) " {\"type\":\"PoisonTolerance\",\"value\":2} "
  Spec.it s "MultiplyCommanderDamage, Triple Threat's three" $
    CommonSpec.assertCodec s PlayerEffect.codec (PlayerEffect.MultiplyCommanderDamage 3) " {\"type\":\"MultiplyCommanderDamage\",\"value\":3} "
  Spec.it s "OneCommanderInCommandZone" $
    CommonSpec.assertCodec s PlayerEffect.codec PlayerEffect.OneCommanderInCommandZone " {\"type\":\"OneCommanderInCommandZone\"} "
  Spec.it s "KeepsJumpStartSpells" $
    CommonSpec.assertCodec s PlayerEffect.codec PlayerEffect.KeepsJumpStartSpells " {\"type\":\"KeepsJumpStartSpells\"} "
  Spec.it s "BargainsAnyPermanent" $
    CommonSpec.assertCodec s PlayerEffect.codec PlayerEffect.BargainsAnyPermanent " {\"type\":\"BargainsAnyPermanent\"} "
  -- Far Out.
  Spec.it s "MayChooseOneOrMoreModes" $
    CommonSpec.assertCodec s PlayerEffect.codec PlayerEffect.MayChooseOneOrMoreModes " {\"type\":\"MayChooseOneOrMoreModes\"} "
  Spec.it s "SacrificesInterchangeably, Slobad's two types" $
    CommonSpec.assertCodec s PlayerEffect.codec (PlayerEffect.SacrificesInterchangeably (Set.fromList [CardType.Artifact, CardType.Creature])) " {\"type\":\"SacrificesInterchangeably\",\"value\":[\"Artifact\",\"Creature\"]} "
  Spec.it s "StackReversed" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.StackReversed
      " {\"type\":\"StackReversed\"} "
  -- CR 101.4 / Topsy Turvy.
  Spec.it s "TurnOrderReversed" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.TurnOrderReversed
      " {\"type\":\"TurnOrderReversed\"} "
  -- CR 401.2 / Welcome to Australia.
  Spec.it s "LibraryTurnedOver" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.LibraryTurnedOver
      " {\"type\":\"LibraryTurnedOver\"} "
  -- CR 504.1 / Teferi, Who Slows the Sunset's emblem.
  Spec.it s "DrawsDuringDrawSteps" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.DrawsDuringDrawSteps PlayerRelation.Opponent)
      " {\"type\":\"DrawsDuringDrawSteps\",\"value\":\"Opponent\"} "
  -- CR 603.2d / Sanctum of All.
  Spec.it s "BearersTrigger" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.BearersTrigger (BearersTrigger.MkBearersTrigger (Filter.And []) Nothing EntryTriggering.AnAdditionalTime))
      " {\"type\":\"BearersTrigger\",\"value\":{\"bearers\":{\"type\":\"And\",\"value\":[]},\"triggering\":\"AnAdditionalTime\"}} "
  -- CR 603.2d / Yarok, the Desecrated.
  Spec.it s "EntriesTrigger" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.EntriesTrigger EntriesTrigger.MkEntriesTrigger {EntriesTrigger.entrants = Filter.And [], EntriesTrigger.bearers = Filter.And [], EntriesTrigger.move = TriggeringMove.Entering, EntriesTrigger.triggering = EntryTriggering.AnAdditionalTime, EntriesTrigger.tapping = Nothing})
      " {\"type\":\"EntriesTrigger\",\"value\":{\"triggering\":\"AnAdditionalTime\"}} "
  -- CR 724.2 / Opposition Agent.
  Spec.it s "ControlledWhileSearching" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.ControlledWhileSearching
      " {\"type\":\"ControlledWhileSearching\"} "
  -- CR 509.1a / Odric, Master Tactician.
  Spec.it s "YouChoose" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.YouChoose Nothing (HandedChoice.Declaration CombatDeclaration.Blockers))
      " {\"type\":\"YouChoose\",\"value\":{\"choice\":{\"type\":\"Declaration\",\"value\":\"Blockers\"}}} "
  -- CR 506.2 / 509.1a / Invasion Plans.
  Spec.it s "YouChoose with a chooser" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.YouChoose (Just PlayerRole.Active) (HandedChoice.Declaration CombatDeclaration.Blockers))
      " {\"type\":\"YouChoose\",\"value\":{\"chooser\":\"Active\",\"choice\":{\"type\":\"Declaration\",\"value\":\"Blockers\"}}} "
  -- CR 509.1 / 700.3 / Camouflage.
  Spec.it s "BlocksFromPiles" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.BlocksFromPiles
      " {\"type\":\"BlocksFromPiles\"} "
  -- CR 601.2c / High Troller.
  Spec.it s "TargetsAtRandom" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.TargetsAtRandom
      " {\"type\":\"TargetsAtRandom\"} "
  -- CR 205.3 / Enroll in the Coalition.
  Spec.it s "HasSubtype" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.HasSubtype (Subtype.Listed ListedSubtype.Flagbearer))
      " {\"type\":\"HasSubtype\",\"value\":\"Flagbearer\"} "
  -- Stet, Draconic Proofreader.
  Spec.it s "DeletesNameInitial" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.DeletesNameInitial
      " {\"type\":\"DeletesNameInitial\"} "
  -- CR 701.23 / Opposition Agent.
  Spec.it s "ExilesFoundWhileSearching" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.ExilesFoundWhileSearching
      " {\"type\":\"ExilesFoundWhileSearching\"} "
  -- CR 508.1c / Angelic Arbiter.
  Spec.it s "CantAttackWithCreatures" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantAttackWithCreatures Nothing)
      " {\"type\":\"CantAttackWithCreatures\",\"value\":{}} "
  -- CR 508.1c / Teyo, Geometric Tactician.
  Spec.it s "CantAttackWithCreatures except a neighbor" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantAttackWithCreatures (Just (Neighbor.MkNeighbor {Neighbor.side = Just SeatSide.Leftward, Neighbor.relation = PlayerRelation.Opponent})))
      " {\"type\":\"CantAttackWithCreatures\",\"value\":{\"except\":{\"side\":\"Leftward\",\"relation\":\"Opponent\"}}} "
  -- CR 508.1h / Forbidding Spirit.
  Spec.it s "CostToAttack" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CostToAttack (AttackCost.MkAttackCost (Affected.Matching (Filter.HasCardType CardType.Creature)) (PerCreature.Fixed (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])) (AttackCostScope.Protecting (Set.fromList [AttackTargetKind.OfPlayer, AttackTargetKind.OfPlaneswalker])) Nothing))
      " {\"type\":\"CostToAttack\",\"value\":{\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"perAttacker\":{\"type\":\"Fixed\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}},\"scope\":{\"type\":\"Protecting\",\"value\":[\"OfPlayer\",\"OfPlaneswalker\"]}}} "
  -- CR 509.1d / War Cadence.
  Spec.it s "CostToBlock" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CostToBlock (BlockCost.MkBlockCost (Affected.Matching (Filter.HasCardType CardType.Creature)) (PerCreature.Fixed (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) [])) Nothing PairwiseFrame.Counterpart Nothing))
      " {\"type\":\"CostToBlock\",\"value\":{\"subject\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"perBlocker\":{\"type\":\"Fixed\",\"value\":{\"mana\":[{\"type\":\"Generic\",\"value\":2}]}}}} "
  -- CR 601.3a / Damping Engine's cast half.
  Spec.it s "CantCastMatching" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantCastMatching (Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasCardType CardType.Creature]) Nothing)
      " {\"type\":\"CantCastMatching\",\"value\":{\"matching\":{\"type\":\"Or\",\"value\":[{\"type\":\"HasCardType\",\"value\":\"Artifact\"},{\"type\":\"HasCardType\",\"value\":\"Creature\"}]}}} "
  -- CR 109.5 / Lavinia, Azorius Renegade: the amount its EnclosingAmount reads.
  Spec.it s "CantCastMatching with an amount" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantCastMatching (Filter.HasCardType CardType.Artifact) (Just (Quantity.Literal 3)))
      " {\"type\":\"CantCastMatching\",\"value\":{\"amount\":{\"type\":\"Literal\",\"value\":3},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}}} "
  -- CR 307.5 / Teferi, Mage of Zhalfir's third clause, nullary.
  Spec.it s "CastOnlyAtSorcerySpeed" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.CastOnlyAtSorcerySpeed
      " {\"type\":\"CastOnlyAtSorcerySpeed\"} "
  Spec.it s "MayForetellDuringAnyTurn" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      PlayerEffect.MayForetellDuringAnyTurn
      " {\"type\":\"MayForetellDuringAnyTurn\"} "
  -- CR 602.5 / Sen Triplets' second clause, which names every ability.
  Spec.it s "CantActivateAbilities" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantActivateAbilities (Filter.And []) Filter.Codec.everyActivation)
      " {\"type\":\"CantActivateAbilities\",\"value\":{}} "
  -- CR 702.193a / Kang the Conqueror's "power-up abilities can't be activated".
  Spec.it s "CantActivateAbilities naming a keyword" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantActivateAbilities (Filter.And []) Filter.Codec.everyActivation {ActivationCriteria.grantedBy = Just (KeywordDesignator.OfKeyword Keyword.PowerUp)})
      " {\"type\":\"CantActivateAbilities\",\"value\":{\"criteria\":{\"grantedBy\":{\"type\":\"OfKeyword\",\"value\":{\"type\":\"PowerUp\"}}}}} "
  -- CR 602.5 / Grand Abolisher's "abilities of artifacts, creatures, or
  -- enchantments", which names the sources.
  Spec.it s "CantActivateAbilities naming the sources" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantActivateAbilities (Filter.HasCardType CardType.Artifact) Filter.Codec.everyActivation)
      " {\"type\":\"CantActivateAbilities\",\"value\":{\"sources\":{\"type\":\"HasCardType\",\"value\":\"Artifact\"}}} "
  -- CR 605.1a / Yuriko, Blade of the Mighty's "abilities that aren't mana
  -- abilities", which names the kind.
  Spec.it s "CantActivateAbilities naming the kind" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantActivateAbilities (Filter.And []) Filter.Codec.everyActivation {ActivationCriteria.whichKind = Just AbilityKind.NonManaAbility})
      " {\"type\":\"CantActivateAbilities\",\"value\":{\"criteria\":{\"whichKind\":\"NonManaAbility\"}}} "
  -- CR 606.2 / The Immortal Sun's "planeswalkers' loyalty abilities".
  Spec.it s "CantActivateAbilities naming loyalty abilities" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantActivateAbilities (Filter.HasCardType CardType.Planeswalker) Filter.Codec.everyActivation {ActivationCriteria.whichLoyalty = Just LoyaltyKind.LoyaltyAbility})
      " {\"type\":\"CantActivateAbilities\",\"value\":{\"sources\":{\"type\":\"HasCardType\",\"value\":\"Planeswalker\"},\"criteria\":{\"whichLoyalty\":\"LoyaltyAbility\"}}} "
  -- CR 305.1 / City in a Bottle's land half, whose Filter names the land
  -- (Damping Engine's writes the empty And instead).
  Spec.it s "CantPlayLands" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantPlayLands (Filter.HasName (CardName.MkCardName (Text.pack "Bazaar of Baghdad"))))
      " {\"type\":\"CantPlayLands\",\"value\":{\"type\":\"HasName\",\"value\":\"Bazaar of Baghdad\"}} "
  -- CR 305.1 / 707.2 / Dakkon Blackblade Avatar.
  Spec.it s "PlayAsCopy" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PlayAsCopy (PlayAsCopy.MkPlayAsCopy (Filter.And []) (Filter.HasSupertype (Supertype.Listed ListedSupertype.Basic)) CopiedFrom.OracleReference PlayedAs.SpellOfChoice PermissionLimit.Unlimited))
      " {\"type\":\"PlayAsCopy\",\"value\":{\"cards\":{\"type\":\"And\",\"value\":[]},\"original\":{\"type\":\"HasSupertype\",\"value\":\"Basic\"},\"playedAs\":\"SpellOfChoice\"}} "
  -- CR 601.3 / Yawgmoth's Will, whose sentence names no quality of the spell and
  -- whose zone is the caster's own.
  Spec.it s "CastFrom, an empty filter" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CastFrom (CastFromZone.MkCastFromZone (Just (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))) (Filter.And []) PermissionLimit.Unlimited PermissionVerb.Cast PermissionPool.EveryCard [] 0 ManaSpending.AsProduced Nothing Nothing TapState.Untapped Nothing Nothing Set.empty False False Nothing False))
      " {\"type\":\"CastFrom\",\"value\":{\"from\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 601.3: Garruk's Horde's "creature spells".
  Spec.it s "CastFrom, a filter that names qualities" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CastFrom (CastFromZone.MkCastFromZone (Just (InZone.MkInZone Zone.Library (PlayerRef.Relative PlayerRelation.You))) (Filter.HasCardType CardType.Creature) PermissionLimit.Unlimited PermissionVerb.Cast PermissionPool.EveryCard [] 0 ManaSpending.AsProduced Nothing Nothing TapState.Untapped Nothing Nothing Set.empty False False Nothing False))
      " {\"type\":\"CastFrom\",\"value\":{\"from\":{\"zone\":\"Library\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- CR 601.3 / Sen Triplets: the zone belongs to the player a slot names, which
  -- is the whole of what the reference buys.
  Spec.it s "CastFrom, a slot naming whose zone" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CastFrom (CastFromZone.MkCastFromZone (Just (InZone.MkInZone Zone.Hand (PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "opponent"))))) (Filter.And []) PermissionLimit.Unlimited PermissionVerb.Cast PermissionPool.EveryCard [] 0 ManaSpending.AsProduced Nothing Nothing TapState.Untapped Nothing Nothing Set.empty False False Nothing False))
      " {\"type\":\"CastFrom\",\"value\":{\"from\":{\"zone\":\"Hand\",\"player\":{\"type\":\"InSlot\",\"value\":\"opponent\"}},\"matching\":{\"type\":\"And\",\"value\":[]}}} "
  -- CR 305.1 / Crucible of Worlds, whose sentence narrows no land.
  Spec.it s "PlayLandsFrom" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PlayLandsFrom (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"PlayLandsFrom\",\"value\":{\"zone\":\"Graveyard\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
  -- CR 702.170f / Fblthp, Lost on the Range.
  Spec.it s "PlotFrom" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PlotFrom (PlotFromZone.MkPlotFromZone (InZone.MkInZone Zone.Library (PlayerRef.Relative PlayerRelation.You)) (Filter.Not (Filter.HasCardType CardType.Land))))
      " {\"type\":\"PlotFrom\",\"value\":{\"from\":{\"zone\":\"Library\",\"player\":{\"type\":\"Relative\",\"value\":\"You\"}},\"matching\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}}} "
  -- CR 118.9 / Omniscience, whose sentence names no quality of the spell.
  Spec.it s "PayRatherThanManaCost, an empty filter" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PayRatherThanManaCost (FreeCast.MkFreeCast (Filter.And []) (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])) [] Nothing Nothing Nothing PermissionLimit.Unlimited False))
      " {\"type\":\"PayRatherThanManaCost\",\"value\":{\"spells\":{\"type\":\"And\",\"value\":[]}}} "
  -- The same grant narrowed, which is the axis a second printing would use.
  Spec.it s "PayRatherThanManaCost, a filter that names qualities" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PayRatherThanManaCost (FreeCast.MkFreeCast (Filter.HasCardType CardType.Creature) (PermissionCost.InsteadOfManaCost (ManaCost.MkManaCost [])) [] Nothing Nothing Nothing PermissionLimit.Unlimited False))
      " {\"type\":\"PayRatherThanManaCost\",\"value\":{\"spells\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}}} "
  -- Solemnity's first sentence, which names no kind, so the key is null -- the
  -- wire form data/cards/solemnity.json writes.
  Spec.it s "CantGetCounters, no kind named" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantGetCounters Nothing)
      " {\"type\":\"CantGetCounters\",\"value\":null} "
  -- Melira, Sylvok Outcast's first sentence, which names one.
  Spec.it s "CantGetCounters, a named kind" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.CantGetCounters (Just PlayerCounterKind.Poison))
      " {\"type\":\"CantGetCounters\",\"value\":\"Poison\"} "
  -- CR 705.3 as Edgar, King of Figaro prints it, and the wire form
  -- data/cards/edgar-king-of-figaro.json writes.
  Spec.it s "StateCoinFlip, both halves of CR 705.3" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      ( PlayerEffect.StateCoinFlip
          StatedFlip.MkStatedFlip
            { StatedFlip.face = Just CoinFace.Heads,
              StatedFlip.wins = True,
              StatedFlip.firstEachTurn = True
            }
      )
      " {\"type\":\"StateCoinFlip\",\"value\":{\"face\":\"Heads\",\"wins\":true,\"firstEachTurn\":true}} "
  -- CR 706.2 as Clam-I-Am prints it, and the wire form
  -- data/cards/clam-i-am.json writes.
  Spec.it s "ModifyDieRoll, Clam-I-Am's reroll" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      ( PlayerEffect.ModifyDieRoll
          ModifiedRoll.MkModifiedRoll
            { ModifiedRoll.sides = Just 6,
              ModifiedRoll.natural = Just 3,
              ModifiedRoll.modifier = RollModifier.Reroll RerollReach.ThatDie,
              ModifiedRoll.cost = Nothing,
              ModifiedRoll.limit = PermissionLimit.Unlimited
            }
      )
      " {\"type\":\"ModifyDieRoll\",\"value\":{\"sides\":6,\"natural\":3,\"modifier\":{\"type\":\"Reroll\",\"value\":\"ThatDie\"}}} "
  -- CR 701.38d as Brago's Representative prints it, and the wire form
  -- data/cards/bragos-representative.json writes.
  Spec.it s "AdditionalVotes, Brago's Representative's one" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.AdditionalVotes (ExtraVotes.Mandatory 1))
      " {\"type\":\"AdditionalVotes\",\"value\":{\"type\":\"Mandatory\",\"value\":1}} "
  -- CR 701.38d as Ballot Broker prints it, and the wire form
  -- data/cards/ballot-broker.json writes.
  Spec.it s "AdditionalVotes, Ballot Broker's optional one" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.AdditionalVotes (ExtraVotes.Optional 1))
      " {\"type\":\"AdditionalVotes\",\"value\":{\"type\":\"Optional\",\"value\":1}} "
  -- CR 701.25b as Enhanced Surveillance prints it, and the wire form
  -- data/cards/enhanced-surveillance.json writes.
  Spec.it s "AdditionalSurveilCards, Enhanced Surveillance's two" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.AdditionalSurveilCards 2)
      " {\"type\":\"AdditionalSurveilCards\",\"value\":2} "
  -- CR 702.85b as Averna, the Chaos Bloom prints it, and the wire form
  -- data/cards/averna-the-chaos-bloom.json writes.
  Spec.it s "PutTappedAsYouCascade, Averna's land card" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.PutTappedAsYouCascade (Filter.HasCardType CardType.Land))
      " {\"type\":\"PutTappedAsYouCascade\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}} "
  -- CR 119.7 as Giant Cindermaw prints it, and the wire form
  -- data/cards/giant-cindermaw.json writes.
  Spec.it s "Cant, Giant Cindermaw's restriction" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.Cant ForbiddenAct.GainLife)
      " {\"type\":\"Cant\",\"value\":{\"type\":\"GainLife\"}} "
  -- CR 101.2 over CR 104.2b, Abyssal Persecutor's "you can't win the game"
  -- (data/cards/abyssal-persecutor.json).
  Spec.it s "Precluded, Abyssal Persecutor's restriction" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.Precluded GameOutcome.Win)
      " {\"type\":\"Precluded\",\"value\":\"Win\"} "
  -- CR 104.2b, Team-Up!'s win (data/cards/team-up.json), as card data and as
  -- stored.
  Spec.it s "WinsOnceGone, a neighbor and a player" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.WinsOnceGone (PlayerRef.Neighbor (Neighbor.MkNeighbor {Neighbor.side = Just SeatSide.Leftward, Neighbor.relation = PlayerRelation.AnyPlayer}) Nothing :| [PlayerRef.Specific (PlayerId.MkPlayerId 1)]))
      " {\"type\":\"WinsOnceGone\",\"value\":[{\"type\":\"Neighbor\",\"value\":{\"side\":\"Leftward\"}},{\"type\":\"Specific\",\"value\":1}]} "
  -- CR 400.2, a revealed hand.
  Spec.it s "Shows, a hand to every player" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.Shows (Shows.MkShows ShownCards.Hand Audience.Everyone Nothing))
      " {\"type\":\"Shows\",\"value\":{\"cards\":\"Hand\",\"to\":\"Everyone\"}} "
  Spec.it s "RevealsDraw, Rowen's reveal" $
    CommonSpec.assertCodec
      s
      PlayerEffect.codec
      (PlayerEffect.RevealsDraw (DrawReveal.MkDrawReveal RevealObligation.Mandatory (Just 1)))
      " {\"type\":\"RevealsDraw\",\"value\":{\"obligation\":\"Mandatory\",\"nth\":1}} "
