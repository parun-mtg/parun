{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers CR 710 flip cards end to end: the two Parun.Engine.Card functions that
-- read the layout (CR 710.2's normal view through `combined`, CR
-- 710.1b/710.1c's alternative view through `flippedFace`), the flipped status
-- (CR 110.5) as Parun.Engine.Game.resolveFaceFor and `namesFor` substitute it,
-- the writer Parun.Engine.Game.flipPermanent with its `flipsOver` gate, and CR
-- 710.4's clearing on departure through Parun.Types.Object.newIncarnation.
--
-- Akki Lavarunner // Tok-Tok, Volcano Born is CR 710.2's own Example: its halves
-- disagree about every characteristic CR 710.2 swaps and agree about the two CR
-- 710.1c withholds.
--
-- CR 710.5's alternative name needs nothing here: Prompt.ChooseCardName offers
-- no candidate list, so a player may already choose it.
--
-- Copies of a flip card, CR 603.2's recipient half and the unflipped and library
-- readings are data/scenarios/flip's; CR 731.2h's merged permanent is
-- Parun.MutateSpec's.
module Parun.FlipSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Event.Core as Event
import qualified Parun.Engine.Filter as Filter
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Board as Board
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Protection as Protection
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.Staged as Staged
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Timed as Timed
import qualified Parun.Types.Zone as Zone

akkiName, tokTokName :: CardName.CardName
akkiName = CardName.MkCardName (Text.pack "Akki Lavarunner")
tokTokName = CardName.MkCardName (Text.pack "Tok-Tok, Volcano Born")

-- Everything the two halves disagree about, read through the projection, as one
-- tuple: names, power and toughness, subtypes, the legendary supertype, and
-- protection from red. Asserted whole so a case names the half rather than five
-- independent facts, and so a change that moved only one of them cannot pass.
halfReadings ::
  ObjectId.ObjectId ->
  GameState.GameState ->
  (Set.Set CardName.CardName, Maybe (Integer, Integer), Set.Set Subtype.Subtype, Set.Set Supertype.Supertype, Bool)
halfReadings oid gs =
  ( Projection.namesOf oid gs,
    S.powerToughnessOf oid gs,
    Projection.subtypesOf oid gs,
    Projection.supertypesOf oid gs,
    Projection.hasKeyword (Keyword.Protection Protection.MkProtection {Protection.quality = Filter.Type.HasColor Color.Red, Protection.spares = Nothing}) oid gs
  )

normalHalf, alternativeHalf :: (Set.Set CardName.CardName, Maybe (Integer, Integer), Set.Set Subtype.Subtype, Set.Set Supertype.Supertype, Bool)
normalHalf = (Set.singleton akkiName, Just (1, 1), Set.fromList [Subtype.Goblin, Subtype.Warrior], Set.empty, False)
alternativeHalf = (Set.singleton tokTokName, Just (2, 2), Set.fromList [Subtype.Goblin, Subtype.Shaman], Set.singleton Supertype.Legendary, True)

-- CR 710.2's Example asks two effects about the card, and both go through one
-- predicate: "search your library for a legendary card" and "legendary creatures
-- get +2/+2" each evaluate the supertype the object HAS. Asked here as the
-- filter atom a card's own text compiles to, against the projection's view.
--
-- Read through the filter rather than through a card, because no printing in
-- data/cards/ says either of the Example's two sentences: grepping the corpus
-- for HasSupertype (2026-09-07) returns Kellan Joins Up's enters TRIGGER,
-- Cleopatra, Exiled Pharaoh's target pool, and Undercity's and Synthetic Tidal
-- Waste's nonbasic-land clauses -- a legendary-filtered library search and a
-- static pump over legendary creatures are both absent. A card printing either
-- would refute the claim, not the rule; Cleopatra's "up to two other target
-- legendary creatures" is the nearest the pool comes, and it reaches this same
-- predicate.
isLegendary :: ObjectId.ObjectId -> GameState.GameState -> Bool
isLegendary oid gs =
  Filter.matches
    (Filter.contextIn gs (Just S.alice) Nothing)
    (Projection.viewOfObject oid gs)
    (Filter.Type.HasSupertype Supertype.Legendary)

-- alice's Akki alone against bob, with combat about to start. Nothing else is on
-- the battlefield, so the only thing that can deal bob combat damage is the
-- creature this unit is about.
akkiDuel :: (Stack.HasCallStack) => Board.Board
akkiDuel = S.duel S.beginningOfCombat [S.settled "akki" "Akki Lavarunner"] []

-- Akki attacks bob, unblocked, and the whole combat phase runs -- so CR 510.2's
-- damage, CR 603.3's trigger placement and CR 608's resolution all happen inside
-- the engine rather than being poked in.
attackScript :: Seq.Seq Timed.Timed
attackScript = S.turn 1 [S.on S.declareAttackers S.alice (S.attack [S.aliasRef "akki"])]

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Flip" $ do
  -- CR 710.4: "if a flipped permanent leaves the battlefield, it retains no
  -- memory of its status." The flipped permanent is put into its owner's hand
  -- and then back onto the battlefield; CR 400.7's new object arrives unflipped,
  -- so every reader is Akki's again.
  Spec.it s "CR 710.4 a flipped permanent that leaves the battlefield comes back unflipped" $ do
    built <- S.buildBoardOrFail s registry akkiDuel
    case Map.lookup (Label.MkLabel (Text.pack "akki")) (Staged.objects built) of
      Nothing -> Spec.assertFailure s "the board omitted the Akki alias"
      Just oid -> do
        (_, flipped) <- S.runScriptOrFail s attackScript built S.combatGame
        Spec.assertEqWith s "flipped first" (halfReadings oid flipped) alternativeHalf
        let (inHand, bounced) = S.runPureWith S.identityAnswer flipped (Event.changeZoneReturning Settle.none oid Zone.Hand)
        case Foldable.toList inHand of
          [handId] -> do
            let (back, returned) = S.runPureWith S.identityAnswer bounced (Event.changeZoneReturning Settle.none handId Zone.Battlefield)
            case Foldable.toList back of
              [returnedId] -> do
                Spec.assertEqWith s "CR 710.4: the returning permanent is Akki Lavarunner again" (halfReadings returnedId returned) normalHalf
                Spec.assertEqWith s "and its status is unflipped" (fmap Object.flipped (Game.lookupObject returnedId returned)) (Just False)
                Spec.assertBool s (not (isLegendary returnedId returned)) "so a legendary pump no longer reaches it"
              other -> Spec.assertFailure s ("expected one permanent back, got " <> show (Foldable.length other))
          other -> Spec.assertFailure s ("expected one card in hand, got " <> show (Foldable.length other))
