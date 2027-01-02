{-# LANGUAGE Safe #-}

module Parun.Types.Placement where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Label as Label
import qualified Parun.Types.PlacedSticker as PlacedSticker
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Readiness as Readiness
import qualified Parun.Types.TapState as TapState

-- | One card a scenario's board places, and what a client would display about
-- it. Its seat is its owner and supplies its zone.
data Placement = MkPlacement
  { card :: CardName.CardName,
    label :: Maybe Label.Label,
    tapped :: TapState.TapState,
    readiness :: Readiness.Readiness,
    damage :: Natural.Natural,
    counters :: Map.Map (CounterKind.CounterKind Keyword.Keyword) Natural.Natural,
    -- | CR 111.1: a token rather than a card, so on the battlefield only (CR 111.7).
    token :: Bool,
    -- | The seat controlling it, when not its owner.
    controller :: Maybe Label.Label,
    -- | CR 301.5 / 303.4: the labelled object or seat it is attached to.
    attached :: Maybe Label.Label,
    -- | CR 903.3: its owner's commander.
    commander :: Bool,
    -- | CR 712.6d / 712.6e: the face it shows, when not the one the layout decides.
    face :: Maybe CardName.CardName,
    -- | CR 708.2a: face down, by the rules that allowed it (CR 708.6).
    faceDown :: Maybe FaceDownReason.FaceDownReason,
    -- | CR 310.9: the seat protecting it, a battle.
    protector :: Maybe Label.Label,
    -- | CR 718.1: the numbers lit up on its printing, an Attraction's.
    --
    -- Where given beside `printing`, in place of that printing's own.
    lights :: Set.Set Natural.Natural,
    -- | Which printing of its card it is, one data/printings.json holds.
    printing :: Maybe PrintingIdentity.PrintingIdentity,
    -- | CR 207.5: the colours circled on its printing, a Cryptic Spires'.
    circled :: Set.Set Color.Color,
    -- | The options chosen for it as its deck was built, a Built Bear's (Parun.Types.DeckOption.name).
    options :: Set.Set Text.Text,
    -- | The name chosen for it as its deck was built, Your Favorite Missing Character's (Parun.Types.DeckOptions.newName).
    newName :: Maybe CardName.CardName,
    -- | CR 607.2n: the name of the cards its owner exiled it with before the game, in exile only.
    exiledWith :: Maybe CardName.CardName,
    -- | The marks it carries on entering the scenario: a Contraption's sprocket (the Unstable FAQ).
    designations :: Set.Set Designation.Designation,
    -- | CR 123.1: the stickers already on it, oldest first.
    stickers :: [PlacedSticker.PlacedSticker]
  }
  deriving (Eq, Ord, Show)
