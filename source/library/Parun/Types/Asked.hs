{-# LANGUAGE Safe #-}

module Parun.Types.Asked where

import qualified Parun.Types.Prompt as Prompt

-- A question, together with the game that raised it. This, not 'Prompt', is
-- what the engine suspends on (#153): without the tag a subgame's question (CR
-- 730.1a) is indistinguishable from a main-game one, and CR 724.4 makes that
-- distinction load-bearing for an interface.
--
-- The tag is the game state rather than a minted identifier, so an interface
-- can also display the game it names.
--
-- `g` is what the asked party holds of each game. The engine raises every
-- question with the whole state, filtered for nobody, which its own answerers
-- (the scenario driver, chance, Parun.Play.Protocol) read. A seat is handed
-- only its view, a Parun.Types.PlayerView in each game's place: in process
-- through Parun.Engine.Driver.seated, over the line through Parun.Play.Protocol
-- (CR 400.2, 724.4).
data Asked g r = MkAsked
  { -- | The games this one is nested inside, outermost first, so the game
    -- immediately containing `game` ends the list. Empty for a question
    -- raised by the main game itself.
    enclosing :: [g],
    -- | The game that raised the question, as of the moment it was raised.
    game :: g,
    prompt :: Prompt.Prompt r
  }

-- Record that this question was raised inside a subgame of `parent` (CR 730.1a).
--
-- Applied by Engine.playSubgame to every instruction of the subgame's program at
-- once, so a question from N levels down is wrapped N times, innermost parent
-- first -- which is why pushing onto the front builds an outermost-first list.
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
