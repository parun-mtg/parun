{-# LANGUAGE Safe #-}

-- | The functions the page calls; a reactor module has no main.
module Exports where

import qualified Parun.Browser.DeckFacts
import qualified Parun.Browser.Manabrew
import qualified Parun.Browser.Shell

foreign export javascript "start" start :: IO ()

foreign export javascript "manabrew" manabrew :: IO Parun.Browser.Manabrew.Caller

foreign export javascript "deckFacts" deckFacts :: IO Parun.Browser.DeckFacts.Packed

-- | The web client: its home screen, or the scenario the page names. The page
-- calls it with no stack to pass on, so the stack defaults.
start :: IO ()
start = Parun.Browser.Shell.start

-- | Parun as a Manabrew client's engine.
manabrew :: IO Parun.Browser.Manabrew.Caller
manabrew = Parun.Browser.Manabrew.load

-- | The shipped decks' facts, which the build asks for.
deckFacts :: IO Parun.Browser.DeckFacts.Packed
deckFacts = Parun.Browser.DeckFacts.packed
