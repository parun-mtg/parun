{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- What data/scenarios/conspiracy/ cannot reach of Parun.Engine.Conspiracy and
-- CR 702.106's hidden agenda: a restart's reveal as the player view and the web
-- log show it (no check kind reads either; `Witnessed` is this turn's only).
-- Everything else is a scenario there.
--
-- Immediate Action (Conspiracy, no mana cost; "Hidden agenda (Start the game
-- with this conspiracy face down in the command zone and secretly choose a card
-- name. You may turn this conspiracy face up any time and reveal that name.)
-- Creatures you control with the chosen name have haste." -- checked against
-- api.scryfall.com 2026-10-11, paper printing `cns`) is CR 702.106's card.
module Parun.ConspiracySpec where

import qualified Control.Monad.Trans.State.Strict as State
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Conspiracy as Conspiracy
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.MulliganDecision as MulliganDecision
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerView as PlayerView.Type
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.Log as Log

-- Thirty Mountains, plus whichever conspiracies the leg brings.
deckOf :: Printing.Printing -> [Printing.Printing] -> Deck.Deck
deckOf mountain conspiracies =
  (Deck.fromCards (Map.singleton mountain 30))
    { Deck.conspiracies = Map.fromListWith (+) (fmap (\p -> (p, 1)) conspiracies)
    }

keepAnswer :: Prompt.Prompt r -> r
keepAnswer p = case p of
  Prompt.DeclareMulligan {} -> MulliganDecision.Keep
  _ -> S.identityAnswer p

-- What a whole-setup run asked: who declared a mulligan, in order, and the
-- candidates of each CR 103.1c random draw.
data Asked
  = DeclaredBy PlayerId.PlayerId
  | DrewFrom [PlayerId.PlayerId]
  | NamedBy PlayerId.PlayerId ObjectId.ObjectId
  | KeptAmong PlayerId.PlayerId [[ObjectId.ObjectId]]
  | Shuffled Int
  deriving (Eq, Show)

-- The name every CR 702.106a choice below is answered with.
bears :: CardName.CardName
bears = CardName.MkCardName (Text.pack "Grizzly Bears")

-- Keeps every hand and takes every offered CR 103.6 action, recording each ask.
-- A CR 103.1c draw is answered with the candidate at index `pick`, pinned by
-- position so the answer cannot go looking for the right player. A CR 702.106a
-- name is Grizzly Bears, which is not the answerer's default.
recording :: Int -> Prompt.Prompt r -> State.State [Asked] r
recording pick p = case p of
  Prompt.DeclareMulligan _ pid _ -> do
    State.modify' (DeclaredBy pid :)
    pure MulliganDecision.Keep
  Prompt.ChooseCardName _ pid oid _ _ -> do
    State.modify' (NamedBy pid oid :)
    pure bears
  Prompt.OpeningHandAction _ _ candidates -> pure (Maybe.listToMaybe candidates)
  Prompt.RandomFirstPlayer candidates -> do
    State.modify' (DrewFrom (NonEmpty.toList candidates) :)
    pure (Maybe.fromMaybe (NonEmpty.head candidates) (Maybe.listToMaybe (drop pick (NonEmpty.toList candidates))))
  _ -> pure (S.identityAnswer p)

-- The whole of Setup.newGame over this matchup, seated in its order -- so its
-- head is CR 103.1's determination -- with what `recording pick` was asked.
started :: Int -> NonEmpty.NonEmpty (PlayerId.PlayerId, Deck.Deck) -> (GameState.GameState, [Asked])
started pick matchup =
  let ((_, gs), asked) = State.runState (Engine.runGame (recording pick) (Setup.emptyGame (fmap fst matchup)) (Setup.newGame S.performer matchup)) []
   in (gs, reverse asked)

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Conspiracy" $ do
  Spec.describe s "Immediate Action" $ do
    -- CR 728.1 / 702.106e's last sentence: alice's restart ends the game with
    -- bob's hidden agenda face down, so it is revealed to her, and the new game
    -- (which turns it face down again) shows her that reveal as the turn before
    -- its first, which her web log tells. Had bob turned it face up, there is
    -- nothing to reveal.
    Spec.it s "CR 728.1 / 702.106e a restart shows every seat the face-down conspiracy it revealed" $ do
      mountain <- S.printingOf s registry "Mountain"
      action <- S.printingOf s registry "Immediate Action"
      let (gs, _) = started 0 ((S.alice, deckOf mountain []) :| [(S.bob, deckOf mountain [action])])
          restart board = S.runPure renaming board (Setup.restartGame S.performer Set.empty S.alice)
          shownTo pid board = do
            GameEvent.Revealed r <- fmap LoggedEvent.event (PlayerView.Type.witnessedLastTurn (PlayerView.viewFor pid board))
            pure (Revealed.player r, Revealed.card r, PC.names (Revealed.characteristics r))
          told board =
            let (marks, _) = Log.unseen Wording.unnamed Map.empty (PlayerView.viewFor S.alice board)
             in do
                  Log.MkEvent _ line <- snd (Log.unseen Wording.unnamed marks (PlayerView.viewFor S.alice (restart board)))
                  pure line
          named = Set.singleton (CardName.MkCardName (Text.pack "Immediate Action"))
      case commandCard S.bob gs of
        Nothing -> Spec.assertFailure s "setup: Immediate Action is not alone in bob's command zone"
        Just agenda -> do
          let up = S.runPure S.identityAnswer gs (Conspiracy.turnFaceUp S.bob agenda)
          Spec.assertEqWith s "CR 702.106e alice is shown bob's Immediate Action" (shownTo S.alice (restart gs)) [(S.bob, agenda, named)]
          Spec.assertBool s (any (Text.isInfixOf (Text.pack "Immediate Action")) (told gs)) "her web log tells the reveal"
          Spec.assertEqWith s "and had he turned it face up, nothing is revealed" (shownTo S.alice (restart up)) []
          Spec.assertEqWith s "setup: it is face down again in the new game" (isFaceDown agenda (restart gs)) True

runeclawName :: CardName.CardName
runeclawName = CardName.MkCardName (Text.pack "Runeclaw Bear")

-- keepAnswer, naming Runeclaw Bear for every CR 702.106a choice.
renaming :: Prompt.Prompt r -> r
renaming p = case p of
  Prompt.ChooseCardName {} -> runeclawName
  _ -> keepAnswer p

-- The one card in this player's command zone, Nothing unless there is exactly
-- one.
commandCard :: PlayerId.PlayerId -> GameState.GameState -> Maybe ObjectId.ObjectId
commandCard pid gs = case Game.zoneMembers Zone.Command pid gs of
  [oid] -> Just oid
  _ -> Nothing

isFaceDown :: ObjectId.ObjectId -> GameState.GameState -> Bool
isFaceDown oid gs = maybe False (Facing.isFaceDown . Object.facing) (Game.lookupObject oid gs)
