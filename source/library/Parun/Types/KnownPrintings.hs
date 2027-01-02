{-# LANGUAGE Safe #-}

module Parun.Types.KnownPrintings where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Face as Face
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSpecification as ManaSpecification
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.PlayerEffect as PlayerEffect
import qualified Parun.Types.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingId as PrintingId
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.SourceQuality as SourceQuality
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone

-- | The printings a game knows, with what every gather of a board's effects
-- asks of all of them. Built by `fromMap` alone, which derives the lazy fields
-- from `byId`, so they never go stale; comparing or showing one reads `byId`.
data KnownPrintings = UnsafeKnownPrintings
  { -- | By the id the objects carry; two ids naming one card is benign (CR 109.3).
    byId :: !(Map.Map PrintingId.PrintingId Printing.Printing),
    -- | Those with a static ability on any face.
    withStatics :: Set.Set PrintingId.PrintingId,
    -- | CR 113.6b: those with a static ability stating each zone, on any face.
    staticsStating :: Map.Map Zone.Zone (Set.Set PrintingId.PrintingId),
    -- | `staticsStating` for replacement effects.
    replacementsStating :: Map.Map Zone.Zone (Set.Set PrintingId.PrintingId),
    -- | `staticsStating` for triggered abilities.
    triggersStating :: Map.Map Zone.Zone (Set.Set PrintingId.PrintingId),
    -- | `staticsStating` for abilities that affect players.
    playersStating :: Map.Map Zone.Zone (Set.Set PrintingId.PrintingId),
    -- | What the mana symbols on any of them ask of a mana's source.
    qualitiesAsked :: Set.Set SourceQuality.SourceQuality,
    -- | Whether any of them asks for mana whose production cost life (ProductionTag.CostLife).
    asksLifeCost :: Bool
  }

instance Eq KnownPrintings where
  x == y = byId x == byId y

instance Ord KnownPrintings where
  compare x y = compare (byId x) (byId y)

instance Show KnownPrintings where
  showsPrec n = showsPrec n . byId

empty :: KnownPrintings
empty = fromMap Map.empty

fromMap :: Map.Map PrintingId.PrintingId Printing.Printing -> KnownPrintings
fromMap printings =
  let facesOf = Card.faces . Printing.card
      stating zonesOf =
        Map.fromListWith Set.union $ do
          (pid, printing) <- Map.toList printings
          zone <- Set.toList (foldMap zonesOf (facesOf printing))
          pure (zone, Set.singleton pid)
   in UnsafeKnownPrintings
        { byId = printings,
          withStatics = Map.keysSet (Map.filter (not . Foldable.all (Foldable.null . Face.staticAbilities) . facesOf) printings),
          staticsStating = stating (foldMap StaticAbility.functionsFrom . Face.staticAbilities),
          replacementsStating = stating (foldMap PrintedReplacement.functionsFrom . Face.replacementEffects),
          triggersStating = stating (foldMap TriggeredAbility.functionsFrom . Face.triggeredAbilities),
          playersStating = stating (foldMap PlayerStaticAbility.functionsFrom . Face.playerAbilities),
          qualitiesAsked = foldMap (qualitiesIn . Printing.card) printings,
          asksLifeCost = Foldable.any (lifeCostIn . Printing.card) printings
        }

-- | The source qualities a card's mana costs and activation costs ask for.
--
-- Unprinted: {L} or {Z} in any other cost, or mana from such a source asked
-- about on a card with no such symbol. Parun.FilterPositionLintSpec's "no card
-- asks for a source quality only where KnownPrintings does not look" keeps one
-- out of card data.
qualitiesIn :: Card.Card -> Set.Set SourceQuality.SourceQuality
qualitiesIn card = Set.fromList $ do
  face <- Foldable.toList (Card.faces card)
  cost <- Foldable.toList (Face.manaCost face) <> Foldable.concatMap (Foldable.toList . Cost.mana . ActivatedAbility.cost) (Face.activatedAbilities face)
  ManaSymbol.FromSource quality <- ManaCost.unwrap cost
  pure quality

-- | Does a casting permission of the card's admit only mana whose production
-- cost life?
--
-- Unprinted: the same asked anywhere else on a card. Parun.FilterPositionLintSpec's
-- "no card asks for mana that cost life only where KnownPrintings does not look"
-- keeps one out of card data.
lifeCostIn :: Card.Card -> Bool
lifeCostIn card =
  let asks ability = case PlayerStaticAbility.effect ability of
        PlayerEffect.CastFrom grant -> case CastFromZone.spendOnly grant of
          Just (ManaSpecification.ProducedBy tags) -> Set.member ProductionTag.CostLife tags
          _ -> False
        _ -> False
   in Foldable.any (Foldable.any asks . Face.playerAbilities) (Card.faces card)
