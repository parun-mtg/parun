{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Projection (an object's CR 613 layer-5 colour, CR 202.2
-- and CR 702.114a devoid). Cases here need a hand-built board, either
-- because no card in the pool produces the effect or because only projectUpTo
-- can see a layer BOUNDARY. The card cases are scenarios in
-- data/scenarios/color/.
module Parun.ColorSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ProjectedCharacteristics as PC

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Color" $ do
  Spec.it s "CR 202.2 a generic-plus-red cost is red, and generic contributes nothing" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let gs0 = Setup.emptyGame S.bothPlayers
        (pikerId, gs) = S.addPermanent piker S.alice gs0
    Spec.assertEq s (Projection.colorsOf pikerId gs) $ Set.singleton Color.Red

  Spec.it s "CR 202.2b an object with no coloured mana symbols is colourless" $ do
    darksteelMyr <- S.printingOf s registry "Darksteel Myr"
    let gs0 = Setup.emptyGame S.bothPlayers
        (myrId, gs) = S.addPermanent darksteelMyr S.alice gs0
    Spec.assertEq s (Projection.colorsOf myrId gs) Set.empty

  Spec.it s "CR 202.1b a land has no mana cost, so it is colourless" $ do
    mountain <- S.printingOf s registry "Mountain"
    let gs0 = Setup.emptyGame S.bothPlayers
        (mtnId, gs) = S.addPermanent mountain S.alice gs0
    Spec.assertEq s (Projection.colorsOf mtnId gs) Set.empty

  Spec.it s "CR 613.1c/613.1e 2008-05-01 changing a permanent's colour doesn't change its text" $ do
    -- Gatherer ruling on Crimson Wisps / Aphotic Wisps (WotC, 2008-05-01),
    -- transcribed with Bad Moon: turned red, it still reads "black creatures".
    -- Colour is layer 5 and text-changing layer 3, so a colour change must
    -- never rewrite the object's own text.
    badMoon <- S.printingOf s registry "Bad Moon"
    typhoidRats <- S.printingOf s registry "Typhoid Rats"
    let gs0 = Setup.emptyGame S.bothPlayers
        (moonId, withMoon) = S.addPermanent badMoon S.alice gs0
        (ratsId, board) = S.addPermanent typhoidRats S.alice withMoon
        gs = S.withEffect moonId (Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace (Set.singleton Color.Red)) board
    Spec.assertEqWith s "Bad Moon itself is now red" (Projection.colorsOf moonId gs) $ Set.singleton Color.Red
    Spec.assertEqWith s "the black Rats are still pumped to 2 power" (Projection.powerOf ratsId gs) $ Just 2
    Spec.assertEqWith s "the black Rats are still pumped to 2 toughness" (Projection.toughnessOf ratsId gs) $ Just 2

  Spec.it s "CR 613.3 devoid applies at the START of layer 5, so layers 2-4 read the mana cost" $ do
    -- CR 613.3 applies characteristic-defining abilities first WITHIN a layer,
    -- and devoid's layer is 5 (CR 613.1e). A layer-2, -3 or -4 effect whose
    -- affected set is colour-keyed therefore sees the mana cost's black, not
    -- the colourless devoid produces. Seeding devoid gets this wrong (#35).
    slaughterDrone <- S.printingOf s registry "Slaughter Drone"
    let gs0 = Setup.emptyGame S.bothPlayers
        (droneId, gs) = S.addPermanent slaughterDrone S.alice gs0
        cands = Projection.gather gs
        below = Projection.projectUpTo Layer.Color cands droneId gs
    Spec.assertEqWith s "black below layer 5" (PC.colors below) $ Set.singleton Color.Black
    Spec.assertEqWith s "colourless once layer 5 has applied" (Projection.colorsOf droneId gs) Set.empty

  Spec.it s "CR 604.3a a GRANTED devoid makes its own five-colour source colourless" $ do
    -- Slivdrazi Monstrosity ("Slivers you control have devoid and annihilator
    -- 1.") is itself a Sliver with a five-colour cost, so its own ability
    -- reaches it.
    --
    -- The granted instance is NOT a characteristic-defining ability (CR 604.3a
    -- clauses 2, 3 and 4), so it applies in timestamp order within layer 5 (CR
    -- 613.1e) rather than at the layer's start.
    --
    -- Not transcribed: the same ability's annihilator 1, CR 702.86a's attack
    -- trigger, which Parun.Types.Keyword cannot name (#794).
    slivdrazi <- S.printingOf s registry "Slivdrazi Monstrosity"
    let gs0 = Setup.emptyGame S.bothPlayers
        (slivId, gs) = S.addPermanent slivdrazi S.alice gs0
        cands = Projection.gather gs
        below = Projection.projectUpTo Layer.Color cands slivId gs
    Spec.assertEqWith s "all five colours below layer 5" (PC.colors below) $
      Set.fromList [Color.White, Color.Blue, Color.Black, Color.Red, Color.Green]
