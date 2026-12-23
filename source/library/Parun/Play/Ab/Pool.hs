{-# LANGUAGE Safe #-}

-- | The decks `parun ab` plays and the pairings each batch plays of them.
module Parun.Play.Ab.Pool where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.List.NonEmpty as NonEmpty
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Generator as Generator
import qualified Parun.Types.AbPairing as AbPairing
import qualified Parun.Types.AbPool as AbPool
import qualified Parun.Types.Generator as Generator.Type
import qualified Parun.Types.Key as Key

-- | The `--decks` value naming a pool.
name :: AbPool.AbPool -> String
name pool = case pool of
  AbPool.Pauper -> "pauper"
  AbPool.Precon -> "precon"
  AbPool.Standard -> "standard"

named :: String -> Maybe AbPool.AbPool
named s = Foldable.find ((== s) . name) [minBound .. maxBound]

-- | The deals of each pairing in a batch, and the most batches, unless told
-- otherwise.
sizes :: AbPool.AbPool -> (Natural.Natural, Natural.Natural)
sizes pool = case pool of
  AbPool.Pauper -> (20, 15)
  AbPool.Precon -> (10, 30)
  AbPool.Standard -> (10, 30)

-- | The pairings every batch plays of the Pauper decks, relative to the data
-- directory.
pauper :: (AbPairing.AbPairing, AbPairing.AbPairing)
pauper =
  let red = "decks/pauper/mono-red-madness.txt"
   in (AbPairing.MkAbPairing {AbPairing.one = red, AbPairing.two = "decks/pauper/jeskai-ephemerate.txt"}, AbPairing.MkAbPairing {AbPairing.one = red, AbPairing.two = red})

-- | The core sets' directories under `decks/sets`. One with no deck a pairing
-- can use adds none.
coreSets :: [FilePath]
coreSets = ["2ed", "3ed", "4ed", "5ed", "6ed", "7ed", "8ed", "9ed", "10e", "m10", "m11", "m12", "m13", "m14", "m15", "ori", "m19", "m20", "m21", "fdn"]

-- | A deck a pairing may be drawn from.
data Candidate = MkCandidate
  { -- | The directory it came from: a pairing stays inside one.
    group :: FilePath,
    path :: FilePath,
    -- | Its main deck's cards.
    size :: Natural.Natural
  }
  deriving (Eq, Show)

-- | Whether a file of a deck directory is one deck, not the whole set.
isDeck :: FilePath -> Bool
isDeck file = file /= "all.txt" && drop (Foldable.length file - 4) file == ".txt"

-- | The decks another can be paired with: 40 to 60 cards, from the same
-- directory and of the same size as another.
pairable :: [Candidate] -> [(Candidate, NonEmpty.NonEmpty Candidate)]
pairable candidates = do
  let sized = filter (\c -> size c >= 40 && size c <= 60) candidates
  candidate <- sized
  Just others <- [NonEmpty.nonEmpty (filter (\c -> group c == group candidate && size c == size candidate && path c /= path candidate) sized)]
  pure (candidate, others)

-- | The two pairings a batch draws from its key: each a deck, every pairable
-- one equally likely, and one it can be paired with. Nothing when no two
-- decks can be.
draw :: Key.Key -> [Candidate] -> Maybe (AbPairing.AbPairing, AbPairing.AbPairing)
draw key candidates =
  let pairing :: NonEmpty.NonEmpty (Candidate, NonEmpty.NonEmpty Candidate) -> State.StateT Generator.Type.Generator Identity.Identity AbPairing.AbPairing
      pairing options = do
        (one, others) <- Generator.pick options
        two <- Generator.pick others
        pure AbPairing.MkAbPairing {AbPairing.one = path one, AbPairing.two = path two}
      both options = do
        first <- pairing options
        second <- pairing options
        pure (first, second)
   in fmap (\options -> Identity.runIdentity (State.evalStateT (both options) (Generator.fromKey key))) (NonEmpty.nonEmpty (pairable candidates))
