{-# LANGUAGE Safe #-}

module Parun.Types.CounterName where

import qualified Data.Text as Text

-- | The NAME a card prints for a counter kind no rule in the CR reads. The name
-- IS the kind's identity (CR 122.1): exact equality, with no case folding or
-- slugging.
--
-- Build one with Parun.Codec.CounterName.make, which refuses every
-- Parun.Types.CounterKind constructor's spelling.
-- Parun.Engine.Keyword.chargeCounter is the one spelling the ENGINE mints
-- (CR 702.184a, 702.44a), and primevalCounter beside it the one it gives a
-- meaning.
--
-- Ord is load-bearing: this ends up inside a Map key.
newtype CounterName = UnsafeMkCounterName
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)

-- | CR 122.1: the names cards print for counters no rule reads. Parun.CardSpec's
-- "CR 122.1 every kind of counter a card names is among the printed kinds"
-- holds it to the pool.
printed :: [CounterName]
printed =
  fmap UnsafeMkCounterName $
    Text.pack "acquired taste"
      : Text.words
        ( Text.pack
            "acorn aegis aim arrow arrowhead art awakening bait bargle blaze blessing blight blood bloodline bloodstain \
            \book bore bounty brain brick bribery burden cage carrion cell charge chip chorus coin collection component \
            \conqueror contested contract corpse corruption credit croak crystal cube currency curse day death deceit delay \
            \depletion descent despair devotion discovery divinity don't doom dread dream duty echo egg elixir ember enlightened \
            \eon eruption everything exposure eyeball eyestalk fate feather feeding fellowship fetch filibuster film fire \
            \flame flood foreshadow fungus funk fury fuse gem ghostform glass globe glyph gold gravy growth hack harmony \
            \hatching hatchling healing hit hole hoofprint hope hour hourglass hunger husk ice impostor incarnation \
            \incubation infection influence ingenuity ingredient intel intervention invasion invitation isolation javelin \
            \judgment ki kick knickknack knowledge landmark loot luck magnet mana manabond manifestation mannequin matrix \
            \memory midway milk mine mining mire music muster necrodermis nest net night odor oil omen ore page pain \
            \palliation paralyzation pause peace petal petrification phylactery phyresis pin plague plan plot point polyp \
            \possession pressure prey primeval promotion pupa quest rally rebuilding recording refine rejection release \
            \reprieve resonance rev revival ribbon ritual rope rust saurian scream scroll shell shoe shred shy silver sin \
            \skewer sleep sleight slime slumber soot soul spite spooky spore stall stash storage story strife stroopwafel \
            \study style supply suspect takeover task theft third-degree-burn tide tower traffic training transformation \
            \trap treasure unity unlock valor velocity verse vitality void vortex vow voyage wage winch wind wish wreck"
        )
