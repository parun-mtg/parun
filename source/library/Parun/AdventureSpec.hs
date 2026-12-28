{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers CR 702.85a's per-half restriction on an offered cast of an adventurer
-- card, through Parun.Engine.Resolve.Effect.offerCast directly. The rest of CR 716
-- is data/scenarios/adventure/.
--
-- A unit call and not a scenario: the bound is a parameter of the call and one
-- board reads both sides of it, where a real cascade only reaches a bound its hit
-- card (mana value 2) is already under, so only one side shows.
module Parun.AdventureSpec where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.CastOffer as CastOffer
import qualified Parun.Types.CastRepetition as CastRepetition
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Subtype as Subtype

-- The creature half's name (CR 716.4), which the one case here pins its answerer on.
shieldbreakerName :: CardName.CardName
shieldbreakerName = CardName.MkCardName (Text.pack "Embereth Shieldbreaker")

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Adventure" $ do
  -- CR 702.85a's SECOND condition, which an adventurer card is the only thing in
  -- the pool that can tell from its first: "you may cast that card without paying
  -- its mana cost IF THE RESULTING SPELL's mana value is less than this spell's
  -- mana value". Rule 716.3's two halves have two mana values -- the creature's 2
  -- and the Adventure's 1 -- so a bound of 3 admits both and a bound of 2 admits
  -- only the Adventure, which is the offer's restriction being asked per half (CR
  -- 709.3a's posture).
  --
  -- ONE board and ONE answerer through both legs, differing in that number alone;
  -- the answerer always prefers the creature half, so what accounts for the two
  -- outcomes is which halves were offered. TWO artifacts, so the Adventure has a
  -- legal target either way and an absent offer is never about targeting.
  --
  -- Parun.Engine.Resolve.Effect.offerCast directly, so the bound is a parameter and
  -- one board reads both sides of it. data/scenarios/keyword-trigger's "CR 702.85a
  -- cascading into an adventurer card withholds the half the bound refuses" is the
  -- same rule through a real cascade, where the bound is the cascading spell's own
  -- mana value and only one side of it can be shown.
  Spec.it s "CR 702.85a an offer's restriction is asked of each castable half" $ do
    shieldbreaker <- S.printingOf s registry "Embereth Shieldbreaker"
    mountain <- S.printingOf s registry "Mountain"
    bonesplitter <- S.printingOf s registry "Bonesplitter"
    let (_, oneArtifact) = S.addPermanent bonesplitter S.alice (S.landsInPlay mountain 3)
        (_, board) = S.addPermanent bonesplitter S.alice oneArtifact
        (exiledId, gs) = S.addExiledCard shieldbreaker S.alice board
        offer =
          CastOffer.MkCastOffer
            { CastOffer.transformed = False,
              CastOffer.withoutPayingManaCost = True,
              CastOffer.payingManaValue = Nothing,
              CastOffer.payingInstead = Nothing,
              CastOffer.spending = ManaSpending.AsProduced,
              CastOffer.restriction = Just (Filter.Type.Measures (Measures.MkMeasures Measure.ManaValue Comparison.LessThan (Operand.OfSource Measure.ManaValue))),
              CastOffer.offeredBy = Nothing,
              CastOffer.faceDown = Nothing,
              CastOffer.payableFromSpent = False,
              CastOffer.reduction = 0,
              CastOffer.additionalMana = Nothing
            }
        context bound = (Filter.contextIn gs (Just S.alice) Nothing) {Filter.sourceMeasures = Map.singleton Measure.ManaValue bound}
        under bound = S.runPure preferringTheCreature gs (Resolve.offerCast Resolve.noSubgame (context bound) (\_ _ -> Nothing) (\_ _ _ -> True) [exiledId] S.alice CastObligation.Optional PermissionVerb.Cast Nothing CastRepetition.Once False offer)
        resolved bound = S.runPure preferringTheCreature (under bound) Stack.resolveTop
        knights g = filter (\o -> Set.member Subtype.Knight (Projection.subtypesOf o g)) (Set.toList (GameState.battlefield g))
        artifacts g = filter (\o -> Set.member CardType.Artifact (Projection.cardTypesOf o g)) (Set.toList (GameState.battlefield g))
    Spec.assertEqWith s "a bound of 3 reaches the creature half, which enters" (Foldable.length (knights (resolved 3))) 1
    Spec.assertEqWith s "and a bound of 2 reaches only the Adventure, which destroys an artifact" (Foldable.length (knights (resolved 2)), Foldable.length (artifacts (resolved 2))) (0, 1)
    -- The proxy, after both: the bound of 3 left both artifacts alone, so the
    -- difference above is which half was cast rather than which target was chosen.
    Spec.assertEqWith s "both artifacts survive the creature's cast" (Foldable.length (artifacts (resolved 3))) 2

-- Takes CR 608.2g's offer and, where both halves are offered, the creature's --
-- pinned by name rather than searched for, so a mutation cannot be repaired by an
-- answerer that finds the other half legal.
preferringTheCreature :: Prompt.Prompt r -> r
preferringTheCreature p = case p of
  Prompt.ChooseOfferedCastSpell _ _ options ->
    Maybe.fromMaybe (NonEmpty.head options) (Foldable.find (\(_, name, _) -> name == shieldbreakerName) (NonEmpty.toList options))
  Prompt.OfferedCast {} -> OptionalDecision.Exercises
  _ -> S.identityAnswer p
