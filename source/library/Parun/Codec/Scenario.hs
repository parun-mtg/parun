{-# LANGUAGE Safe #-}

module Parun.Codec.Scenario where

import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Codec.Board as Board
import qualified Parun.Codec.Check as Check
import qualified Parun.Codec.Entrant as Entrant
import qualified Parun.Codec.Format as Format
import qualified Parun.Codec.GameSettings as GameSettings
import qualified Parun.Codec.Label as Label
import qualified Parun.Codec.Misplay as Misplay
import qualified Parun.Codec.Timed as Timed
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Board as Board.Type
import qualified Parun.Types.Entrant as Entrant.Type
import qualified Parun.Types.Format as Format.Type
import qualified Parun.Types.GameSettings as GameSettings.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Scenario as Scenario
import qualified Parun.Types.Start as Start

codec :: Codec.Codec Scenario.Scenario
codec = Fields.object fields

-- | A scenario's keys, which a puzzle's file adds to (Parun.Codec.Puzzle).
fields :: Fields.Fields Scenario.Scenario Scenario.Scenario
fields =
  Scenario.MkScenario
    <$> Fields.required "description" Common.text Scenario.description
    <*> startFields
    <*> Fields.defaulted "timeline" Seq.empty (Common.seq Timed.codec) Scenario.timeline
    <*> Fields.defaulted "final" Seq.empty (Common.seq Check.codec) Scenario.final
    <*> Fields.defaulted "misplay" Nothing (Common.maybe Misplay.codec) Scenario.misplay

-- | A board under "board", or the decks of a new game under "game"; exactly
-- one. A game's format, if any, is under "format", the other options it was
-- played with (CR 800.2), where not none, under "settings", and its starting
-- player (CR 103.1), where not the first seat, under "first", and the player
-- picked at random to choose it, if one was, under "picked"; a board refuses
-- all four, and settings refuse a format of their own.
startFields :: Fields.Fields Scenario.Scenario Start.Start
startFields =
  let boardOf start = case start of
        Start.FromBoard b -> Just b
        Start.FromDecks {} -> Nothing
      gameOf start = case start of
        Start.FromBoard _ -> Nothing
        Start.FromDecks _ g _ _ -> Just g
      formatOf start = case start of
        Start.FromBoard _ -> Nothing
        Start.FromDecks o _ _ _ -> GameSettings.Type.format o
      -- A game's options but its format, which "format" holds; none where they
      -- are plain's.
      settingsOf start = case start of
        Start.FromBoard _ -> Nothing
        Start.FromDecks o _ _ _ ->
          let rest = o {GameSettings.Type.format = Nothing}
           in if rest == GameSettings.Type.plain then Nothing else Just rest
      firstOf start = case start of
        Start.FromBoard _ -> Nothing
        Start.FromDecks _ _ s _ -> s
      pickedOf start = case start of
        Start.FromBoard _ -> Nothing
        Start.FromDecks _ _ _ p -> p
      every =
        MkStartKeys
          <$> Fields.defaulted "board" Nothing (Common.maybe Board.codec) (boardOf . Scenario.start)
          <*> Fields.defaulted "game" Nothing (Common.maybe (Common.nonEmpty Entrant.codec)) (gameOf . Scenario.start)
          <*> Fields.defaulted "format" Nothing (Common.maybe Format.codec) (formatOf . Scenario.start)
          <*> Fields.defaulted "settings" Nothing (Common.maybe GameSettings.codec) (settingsOf . Scenario.start)
          <*> Fields.defaulted "first" Nothing (Common.maybe Label.codec) (firstOf . Scenario.start)
          <*> Fields.defaulted "picked" Nothing (Common.maybe Label.codec) (pickedOf . Scenario.start)
   in every
        { Fields.decode = \members -> do
            keys <- Fields.decode every members
            startOf keys
        }

-- | The keys a scenario's start is written under, as decoded and before
-- 'startOf' refuses the combinations no start has.
data StartKeys = MkStartKeys
  { board :: Maybe Board.Type.Board,
    game :: Maybe (NonEmpty.NonEmpty Entrant.Type.Entrant),
    format :: Maybe Format.Type.Format,
    settings :: Maybe GameSettings.Type.GameSettings,
    first :: Maybe Label.Type.Label,
    picked :: Maybe Label.Type.Label
  }
  deriving (Eq, Show)

startOf :: StartKeys -> Either Text.Text Start.Start
startOf keys = case (board keys, game keys) of
  (Just b, Nothing)
    | Maybe.isJust (format keys) -> Left (Text.pack "a format is a game's, not a board's")
    | Maybe.isJust (settings keys) -> Left (Text.pack "settings are a game's, not a board's")
    | Maybe.isJust (first keys) -> Left (Text.pack "a starting player is a game's, not a board's")
    | Maybe.isJust (picked keys) -> Left (Text.pack "a player picked to choose the starting player is a game's, not a board's")
    | otherwise -> Right (Start.FromBoard b)
  (Nothing, Just g)
    | Foldable.any (Maybe.isJust . GameSettings.Type.format) (settings keys) -> Left (Text.pack "a game's format is under \"format\", not its settings")
    | otherwise -> Right (Start.FromDecks (Maybe.fromMaybe GameSettings.Type.plain (settings keys)) {GameSettings.Type.format = format keys} g (first keys) (picked keys))
  _ -> Left (Text.pack "expected exactly one of board and game")
