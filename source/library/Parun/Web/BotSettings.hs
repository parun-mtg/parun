{-# LANGUAGE Safe #-}

-- | How a bot plays, as the page chooses it: its difficulty and its
-- persona (Parun.Play.Opponent), shared by the lobby (Parun.Web.Lobby) and
-- a replay played on (Parun.Web.Replay).
module Parun.Web.BotSettings where

import qualified Control.Monad as Monad
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Play.Opponent as Opponent
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayOptions as PlayOptions
import qualified Parun.Types.SearchBudget as SearchBudget
import qualified Parun.Types.Weights as Weights
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html

-- | How a bot plays unless told otherwise: as `parun play`'s does.
defaultBot :: (Difficulty.Difficulty, Persona.Persona)
defaultBot = (Difficulty.MkHard, Persona.MkBalanced)

-- | How the search bot plays at this difficulty and persona: its budget and
-- weights (Parun.Play.Opponent).
botPlay :: (Difficulty.Difficulty, Persona.Persona) -> (SearchBudget.SearchBudget, Weights.Weights)
botPlay (level, style) = (Opponent.budgetAt level PlayOptions.budget, Opponent.weightsOf style)

-- | How a bot plays: its difficulty and its persona, each a choice of those
-- named (Parun.Play.Opponent) sending `pickLevel` or `pickStyle`, the
-- menus' ids ending in `suffix`.
botView :: String -> e -> e -> (Difficulty.Difficulty, Persona.Persona) -> Html.Html e
botView suffix pickLevel pickStyle (level, style) =
  let levelId = "bot-difficulty-" <> suffix
      styleId = "bot-persona-" <> suffix
      choice :: (Bounded a, Enum a, Eq a) => String -> String -> e -> (a -> (String, String)) -> a -> Html.Html e
      choice field kind event nameOf current =
        Element.el
          "select"
          [kind, "deck-menu"]
          [Element.attr "id" (Text.pack field), Element.on "change" event]
          ( do
              option <- [minBound .. maxBound]
              let (value, label) = nameOf option
              pure
                ( Element.el
                    "option"
                    []
                    ([Element.attr "value" (Text.pack value)] <> (Monad.guard (option == current) *> [Element.attr "selected" Text.empty]))
                    [Element.string label]
                )
          )
   in Element.el
        "div"
        ["bot-settings"]
        []
        [ Element.el "label" [] [Element.attr "for" (Text.pack levelId)] [Element.string "Level"],
          choice levelId "bot-difficulty" pickLevel Opponent.difficultyName level,
          Element.el "label" [] [Element.attr "for" (Text.pack styleId)] [Element.string "Style"],
          choice styleId "bot-persona" pickStyle Opponent.personaName style
        ]

-- | How a bot plays, in a line: its difficulty then its persona.
summary :: (Difficulty.Difficulty, Persona.Persona) -> String
summary (level, style) = snd (Opponent.difficultyName level) <> " \x00b7 " <> snd (Opponent.personaName style)

-- | A bot playing at the difficulty of this name, as it was where none has it.
levelled :: Text.Text -> (Difficulty.Difficulty, Persona.Persona) -> (Difficulty.Difficulty, Persona.Persona)
levelled typed (level, style) = (Maybe.fromMaybe level (Opponent.named Opponent.difficultyName (Text.unpack typed)), style)

-- | A bot playing as the persona of this name, as it was where none has it.
styled :: Text.Text -> (Difficulty.Difficulty, Persona.Persona) -> (Difficulty.Difficulty, Persona.Persona)
styled typed (level, style) = (level, Maybe.fromMaybe style (Opponent.named Opponent.personaName (Text.unpack typed)))
