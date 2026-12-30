{-# LANGUAGE Safe #-}

module Parun.Types.Asked where

import qualified Parun.Types.Prompt as Prompt

-- A question, together with the game that raised it: what the engine suspends
-- on. Without the tag a subgame's question (CR 730.1a) is indistinguishable
-- from a main-game one (CR 724.4).
--
-- `g` is what the asked party holds of each game. The engine raises every
-- question with the whole state, filtered for nobody, which its own answerers
-- read; a seat is handed only its view, a Parun.Types.PlayerView in each game's
-- place (CR 400.2, 724.4).
data Asked g r = MkAsked
  { -- | The games this one is nested inside, outermost first; empty for the main game's question.
    enclosing :: [g],
    -- | The game that raised the question, as of the moment it was raised.
    game :: g,
    prompt :: Prompt.Prompt r
  }

-- Record that this question was raised inside a subgame of `parent` (CR 730.1a).
--
-- Applied to every instruction of the subgame's program at once, so a question
-- from N levels down is wrapped N times, innermost parent first, and pushing
-- onto the front builds an outermost-first list.
under :: g -> Asked g r -> Asked g r
under parent asked = asked {enclosing = parent : enclosing asked}

-- CR 730.1a: the main game, the one every other level is nested inside. The
-- asking game itself when nothing encloses it.
mainGame :: Asked g r -> g
mainGame asked = case enclosing asked of
  [] -> game asked
  outermost : _ -> outermost

-- | The same question, `f` applied to each game it is in.
mapGames :: (g -> h) -> Asked g r -> Asked h r
mapGames f asked = asked {enclosing = fmap f (enclosing asked), game = f (game asked)}
