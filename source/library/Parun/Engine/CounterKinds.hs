{-# LANGUAGE Safe #-}

-- | The kinds of counter (CR 122.1) there are to choose from, and those an
-- object's own text names.
module Parun.Engine.CounterKinds where

import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Map as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Engine.Interchangeable.Mentions as Mentions
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Engine.Saga as Saga
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterName as CounterName
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordExpansion as KeywordExpansion
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.ProjectedCharacteristics as PC

-- | CR 122.1: every kind a printed card refers to: an object's, a keyword's
-- variants among them (CR 122.1b;
-- docs/decisions/which-keyword-counters-mad-labs-offers.md), and a player's, which
-- an object can be given too (By Gnome Means's ruling, 2018-01-19).
printed :: [CounterKind.CounterKind Keyword.Type.Keyword]
printed =
  -- Some names are an object's counter and a player's.
  ListUtils.nubOrd (CounterKind.printed (Keyword.Type.counters <> variants) <> fmap ofPlayer [minBound .. maxBound])

-- CR 122.1b: trample over planeswalkers, and hexproof from each quality a
-- printed card gives.
variants :: [Keyword.Type.Keyword]
variants =
  let colors comparison n = Filter.Measures (Measures.MkMeasures Measure.ColorCount comparison (Operand.Literal n))
   in Keyword.Type.TrampleOverPlaneswalkers
        : fmap
          (Keyword.Type.Hexproof . Just)
          ( fmap Filter.HasColor Color.five
              <> [colors Comparison.Exactly 1, colors Comparison.AtLeast 2]
              <> fmap Filter.HasCardType [CardType.Artifact, CardType.Creature, CardType.Enchantment, CardType.Instant, CardType.Planeswalker]
              <> [Filter.IsAbility]
          )

-- A player's kind of counter as an object bears it, by the name cards print.
ofPlayer :: PlayerCounterKind.PlayerCounterKind -> CounterKind.CounterKind keyword
ofPlayer kind =
  CounterKind.Named . CounterName.UnsafeMkCounterName . Text.pack $ case kind of
    PlayerCounterKind.Energy -> "energy"
    PlayerCounterKind.Ticket -> "ticket"
    PlayerCounterKind.Poison -> "poison"
    PlayerCounterKind.Rad -> "rad"
    PlayerCounterKind.Experience -> "experience"
    PlayerCounterKind.Point -> "point"
    PlayerCounterKind.Contract -> "contract"
    PlayerCounterKind.Merch -> "merch"
    PlayerCounterKind.Spark -> "spark"
    PlayerCounterKind.Token -> "token"

-- | CR 122.1: the kinds of counter a permanent refers to: what its abilities
-- name, what the keyword abilities it has put or read by their rules, and what
-- the rules give its type
-- (docs/decisions/what-kinds-of-counter-a-permanent-refers-to.md).
referredTo :: PC.ProjectedCharacteristics -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword)
referredTo pc =
  let -- What it has as the permanent it is, not as another of its faces.
      shown = pc {PC.flipped = Nothing, PC.alternativeSpell = Nothing, PC.prepare = Nothing, PC.mergedDonors = []}
   in Mentions.projectedCharacteristicsParts Mentions.countersNamed (Mentions.cardNames Mentions.countersNamed) shown
        <> foldMap ofKeyword (Map.keys (PC.keywords pc))
        <> foldMap ofCardType (PC.cardTypes pc)
        -- CR 715.3a: the intrinsic ability.
        <> (if Saga.tracksLore pc then Set.singleton CounterKind.Lore else Set.empty)

-- | The kinds of counter a card's text names.
namedBy :: Card.Card -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword)
namedBy = Mentions.cardNames Mentions.countersNamed

-- The kinds a keyword ability puts or reads: in what rule 702 mints for it, or,
-- for the two keywords of damage, in the rule itself (CR 702.80a, 702.90c).
ofKeyword :: Keyword.Type.Keyword -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword)
ofKeyword keyword =
  let asking = Mentions.countersNamed
      onCard = Mentions.cardNames asking
      onAbility :: GrantedAbility.GrantedAbility Card.Card -> Set.Set (CounterKind.CounterKind Keyword.Type.Keyword)
      onAbility = Mentions.grantedAbilityNames asking onCard
      expansion = Keyword.expansionOf keyword
      byRule = case keyword of
        Keyword.Type.Infect -> Set.singleton CounterKind.MinusOneMinusOne
        Keyword.Type.Wither -> Set.singleton CounterKind.MinusOneMinusOne
        _ -> Set.empty
   in byRule
        <> foldMap (Mentions.triggeredAbilityNames asking onCard onAbility) (KeywordExpansion.triggered expansion 1)
        <> foldMap (Mentions.activatedAbilityNames asking onCard onAbility) (KeywordExpansion.fromHand expansion <> KeywordExpansion.fromGraveyard expansion <> KeywordExpansion.onBattlefield expansion 1)
        <> foldMap (Mentions.replacementEffectNames asking onCard onAbility (Mentions.effectNames asking onCard onAbility)) (KeywordExpansion.replacements expansion 1)
        <> foldMap (Mentions.combatRestrictionNames asking) (KeywordExpansion.combatRestrictions expansion)

-- CR 306.5c / 310.4c: the counters the rules give every permanent of a type.
ofCardType :: CardType.CardType -> Set.Set (CounterKind.CounterKind keyword)
ofCardType cardType = case cardType of
  CardType.Planeswalker -> Set.singleton CounterKind.Loyalty
  CardType.Battle -> Set.singleton CounterKind.Defense
  _ -> Set.empty
