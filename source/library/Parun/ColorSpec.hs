{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Projection (an object's CR 613 layer-5 colour, CR 202.2,
-- CR 105.3 and CR 702.114a devoid) and Parun.Engine.Target (the "target
-- nonblack creature" filter below). Cases here assert on a projection over a
-- hand-built board, either because no card in the pool produces the effect
-- (S.withEffect) or because the claim is about a layer BOUNDARY and only
-- projectUpTo can see one ("devoid applies at the START of layer 5"). The card
-- cases (Bad Moon, Transguild Courier, Slaughter Drone, Slivdrazi Monstrosity,
-- Indigo Faerie, Ersatz Gnomes) are scenarios in data/scenarios/color/.
module Parun.ColorSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Target as Target
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.Pool as Pool
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.StackObjectKind as StackObjectKind
import qualified Parun.Types.TargetSlot as TargetSlot

-- "target nonblack creature", the target slot Doom Blade and the CR 115.1a cases share.
nonblackCreature :: TargetSlot.TargetSlot
nonblackCreature = TargetSlot.required Pool.Creatures (Just (Filter.Type.Not (Filter.Type.HasColor Color.Black)))

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Color" $ do
  Spec.it s "CR 202.2 a mono-black card's colour is black" $ do
    typhoidRats <- S.printingOf s registry "Typhoid Rats"
    let gs0 = Setup.emptyGame S.bothPlayers
        (ratsId, gs) = S.addPermanent typhoidRats S.alice gs0
    Spec.assertEq s (Projection.colorsOf ratsId gs) $ Set.singleton Color.Black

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

  Spec.it s "CR 105.3 a new colour REPLACES all previous colours" $ do
    -- THE FALSIFIER for implementing "becomes red" as an ADD: the Rats are
    -- black, and after the effect they are red and NOT black.
    typhoidRats <- S.printingOf s registry "Typhoid Rats"
    let gs0 = Setup.emptyGame S.bothPlayers
        (ratsId, board) = S.addPermanent typhoidRats S.alice gs0
        gs = S.withEffect ratsId (Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace (Set.singleton Color.Red)) board
    Spec.assertEq s (Projection.colorsOf ratsId gs) $ Set.singleton Color.Red

  Spec.it s "CR 115.1a a black creature is not a legal 'target nonblack creature'" $ do
    typhoidRats <- S.printingOf s registry "Typhoid Rats"
    piker <- S.printingOf s registry "Goblin Piker"
    let gs0 = Setup.emptyGame S.bothPlayers
        (ratsId, withRats) = S.addPermanent typhoidRats S.alice gs0
        (pikerId, gs) = S.addPermanent piker S.alice withRats
        legal = Target.legalRecipients StackObjectKind.Spell Nothing S.noSource nonblackCreature gs
    Spec.assertBool s (Set.member (Recipient.ToCreature pikerId) legal) "the red Piker is legal"
    Spec.assertBool s (not (Set.member (Recipient.ToCreature ratsId) legal)) "the black Rats are not"

  Spec.it s "CR 105.3 2008-05-01 a colour change overwrites ALL previous colours, even a multicoloured one" $ do
    -- Gatherer ruling on Crimson Wisps / Aphotic Wisps (WotC, 2008-05-01):
    -- "An effect that changes a permanent's colors overwrites all its old
    -- colors unless it specifically says 'in addition to its other
    -- colors.' ... It doesn't matter what colors it used to be (even if,
    -- for example, it used to be blue and black)." Transcribed with two
    -- stacked Colors Replace effects rather than a card, since no card in the
    -- pool is printed multicoloured: the later effect leaves no residue
    -- of either colour the earlier one set, not just the printed colour.
    typhoidRats <- S.printingOf s registry "Typhoid Rats"
    let gs0 = Setup.emptyGame S.bothPlayers
        (ratsId, board) = S.addPermanent typhoidRats S.alice gs0
        multi = S.withEffect ratsId (Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace (Set.fromList [Color.Blue, Color.Black])) board
        gs = S.withEffect ratsId (Modification.Colors ColorScope.AsCharacteristic ChangeMode.Replace (Set.singleton Color.Red)) multi
    Spec.assertEqWith s "red only, no residue of blue or black" (Projection.colorsOf ratsId gs) $ Set.singleton Color.Red

  Spec.it s "CR 105.3 an 'in addition' colour effect ADDS rather than replaces" $ do
    -- The falsifier for implementing every colour change as a replacement: the
    -- Rats are black, and after a Colors InAddition they are black AND blue.
    typhoidRats <- S.printingOf s registry "Typhoid Rats"
    let gs0 = Setup.emptyGame S.bothPlayers
        (ratsId, board) = S.addPermanent typhoidRats S.alice gs0
        gs = S.withEffect ratsId (Modification.Colors ColorScope.AsCharacteristic ChangeMode.InAddition (Set.singleton Color.Blue)) board
    Spec.assertEq s (Projection.colorsOf ratsId gs) $ Set.fromList [Color.Black, Color.Blue]

  Spec.it s "CR 613.1c/613.1e 2008-05-01 changing a permanent's colour doesn't change its text" $ do
    -- Gatherer ruling on Crimson Wisps / Aphotic Wisps (WotC, 2008-05-01):
    -- "Changing a permanent's color won't change its text. If you turn
    -- Wilt-Leaf Liege blue, it will still affect green creatures and
    -- white creatures." Transcribed with Bad Moon, whose own text
    -- ("Black creatures get +1/+1") is keyed to its OWN printed colour:
    -- turn Bad Moon itself red with a stored Colors Replace effect (S.withEffect
    -- reaches non-creature permanents, which no card in the pool
    -- targets) and its ability still reads Typhoid Rats as black. This
    -- guards CR 613.1e/613.1c's layer separation -- colour is layer 5,
    -- text-changing is layer 3 -- and must never be implemented as a
    -- colour change rewriting the object's own text.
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
    -- Slivdrazi Monstrosity (Mystery Booster Playtest Cards 2021, cmb2 #102) is
    -- the pool's only card whose STATIC ability grants devoid: "Slivers you
    -- control have devoid and annihilator 1." (Synthetic Colorless Blessing below
    -- grants it by a resolution instead.) It is itself a Sliver Eldrazi, so its
    -- own ability reaches it, and its mana cost is {C}{W}{U}{B}{R}{G} -- five
    -- colours for the grant to clear.
    --
    -- The granted instance is NOT a characteristic-defining ability: CR 604.3a
    -- requires all five clauses, and this ability fails (2) -- it is not printed
    -- on the OTHER Slivers it affects -- as well as (3), since it directly
    -- affects other objects, and (4) for the source itself, an ability an object
    -- grants to itself. So it is an ordinary colour-changing effect in layer 5
    -- (CR 613.1e), applied in timestamp order rather than at the start of the
    -- layer.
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
