{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.PlayerEffect and Parun.Engine.Cost, plus the types they case on
-- (Parun.Types.PlayerEffect, PlayerScope, AffectedPlayers, PlayerStaticAbility) and
-- the stored carrier Parun.Types.ActivePlayerEffect. The spell match runs through
-- the identity-blind Parun.Engine.Filter over a Parun.Types.Filter. CR 613.10/613.11: the
-- continuous effects that affect PLAYERS and the RULES OF THE GAME, which sit
-- outside the CR 613 layer system entirely.
--
-- The gate cards: Thalia Guardian of Thraben, Reliquary Tower, Silence and Null
-- Chamber; Rule of Law, Sapphire Medallion, Patrician Geist, Humility, Titania's
-- Song, Edgewalker and Angelic Arbiter are scenarios (data/scenarios/player-effect). Synthetic
-- Phyrexian Discount, Synthetic Snow Discount, Synthetic Monocolored Hybrid
-- Discount and Synthetic Hybrid Discount are SYNTHETIC, one per reduction CR
-- 118.7e-g describes and no card prints. Khabál
-- Ghoul, Withered Wretch and Sol Ring are the costs the last two are aimed at;
-- Synthetic Hybrid Discount's cases are all scenarios (data/scenarios/player-effect).
--
-- Blossoming Calm and Synthetic Conditional Silence are the stored carrier's
-- other two durations (CR 611.2a's "until your next turn", CR 611.2b's "for as
-- long as"), the second synthetic for the reason its own group states.
--
-- Exploration and Azusa, Lost but Seeking are the CR 305.2 pair, and they are a
-- PAIR on purpose: they grant different numbers of extra land plays, which is
-- what tells a real count apart from a boolean-plus-one.
--
-- Null Chamber also brings CR 201.4's card-name choice and CR 614.1c's entry
-- replacement in with it, so the group covers Parun.Engine.Replacement's
-- EntryRewrite.ChooseCardNames arm and Parun.Engine.Action.playableLands as well.
-- Conjurer's Ban is the same two prohibitions on the STORED carrier, which is
-- what makes the pair worth having: its name is chosen by CR 608.2c during the
-- resolution rather than by CR 614.1c as a permanent enters, so the rows it
-- stores carry the name baked (Parun.Types.ActivePlayerEffect.choices).
-- Cheering Fanatic is the stored carrier's other producer, whose source stays on
-- the battlefield and names again (data/scenarios/cost).
--
-- Runed Halo is the card-name choice's other shape -- CR 614.1c with ONE chooser
-- rather than Null Chamber's two -- and the pool's one card that gives a PLAYER
-- protection from a CHOSEN NAME, so it carries rule 702.16b's and rule 702.16c's
-- player halves in with it (Parun.Engine.Target.targetable and
-- Parun.Engine.Sba.fallsOff). The Stasis Coffin is the other quality shape, one
-- the card states. Curse of Vitality is the enchant-player Aura on the other side
-- of both.
--
-- Artificial Evolution and Magical Hack reach Edgewalker for CR 612.1, a
-- rule reaching this axis from outside it: the word naming which spells a player
-- static ability discounts is printed text like any other, so a text change moves
-- the discount off it. Magical Hack reaches the STORED carrier too, at Synthetic
-- Conditional Silence on the stack, where the word it swaps is the one CR
-- 611.2b's duration counts.
--
-- The Ten Rings and Sea Gate Restoration are the CR 613.11 TIMESTAMP pair, and
-- they are a pair on purpose: a set maximum hand size and a removed one disagree,
-- so which of them entered later decides the answer -- and one rides each carrier.
-- Their outcomes, with Reliquary Tower, Minamo Scrollkeeper, Gnat Miser, Zhao,
-- Blood Moon and Nerd Rage, are scenarios (data/scenarios/player-effect); only
-- the stored effect's timestamp, which no check kind reads, stays here.
--
-- Void Winnower brings CR 601.3a's LOOKAHEAD, and Molten Disaster is the second
-- half of that pair: a prohibition on even mana values, against an {X} spell
-- whose mana value is even only while it sits in a hand (CR 202.3e).
--
-- Cease-Fire is the TARGETED seat, and the reason it is a three-seat fixture:
-- its restriction is stored against one player the spell chose (CR 601.2c)
-- rather than against a scope, which two seats cannot tell from "your opponent".
--
-- Spider-Punk brings CR 701.6a onto the axis, with Cancel and Stifle as the two
-- counterers it has to stop -- the one place this file reaches
-- Parun.Engine.Event's countering funnel. Prowling Serpopard is its NARROWED
-- counterpart, in data/scenarios/cast-permission: one board, one Cancel, and the
-- filter alone deciding whether the victim spell survives.
--
-- Oppressive Rays is CR 601.2f's ACTIVATION side, on a criterion no other group
-- here has: CR 303.4b's "enchanted", answered off the source the row carries.
-- Brothers of Fire is the taxed ability, and the group runs two of them so that
-- "the tax reached this object" is told apart from "the tax reached everything".
--
-- Scout's Warning is CR 601.1a's PLAY-scoped sibling of Vedalken Orrery's
-- CastAsThoughItHadFlash, and the one producer whose criterion a LAND card can
-- match: Dryad Arbor is a creature land, so its play (never a cast, CR 305.1)
-- is what Parun.Engine.Action.landTimingOk has to reach. Its grant is also
-- Expiry.WhenUsed -- CR 611.2a's "or until you play a matching card,
-- whichever comes first" -- so Mountain beside it is the
-- Filter's own negative and Goblin Piker proves the same grant widens a CAST.
--
-- Ethersworn Canonist asks the per-player question of a filtered count of the
-- turn's casts; Angelic Arbiter's is a scenario.
module Parun.PlayerEffectSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Cast as Cast
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.CostAdjustments as CostAdjustments.Engine
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.SourceContext as SourceContext
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Action as Action.Type
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.AffectedPlayers as AffectedPlayers
import qualified Parun.Types.AppliedReduction as AppliedReduction
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.CostAdjustments as CostAdjustments
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.KeywordCostChange as KeywordCostChange
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerEffect as PlayerEffect.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.VariableChoice as VariableChoice
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone

-- The object every assertion below about a QUALITY-FREE prohibition passes to
-- prohibitsCasting, and a made-up one: CR 601.3's "can't cast spells" (Silence)
-- and "can't cast more than one spell" (Rule of Law) do not depend on WHICH
-- spell, and handing them a real card would suggest a dependence the rule does
-- not have. Nothing dereferences it -- only PlayerEffect.CantCastMatching reads
-- the object, and no board below carries one -- so an id no fixture mints is
-- the honest argument. That arm is asked about a real proposal instead, through
-- Cast.castable, in
-- Parun.CastProhibitionSpec's Null Chamber ones.
anySpellId :: ObjectId.ObjectId
anySpellId = ObjectId.MkObjectId 999999

isCast :: Action.Type.Action -> Bool
isCast action = case action of
  Action.Type.Cast {} -> True
  Action.Type.Play {} -> False
  Action.Type.Activate _ _ -> False
  Action.Type.TurnFaceUp {} -> False
  Action.Type.Unlock _ _ -> False
  Action.Type.DiscardFromHand _ -> False
  Action.Type.PerformAsASorcery _ -> False
  Action.Type.TurnConspiracyFaceUp _ -> False
  Action.Type.Plot {} -> False
  Action.Type.Foretell _ -> False
  Action.Type.Suspend _ -> False
  Action.Type.PutCompanionIntoHand -> False
  Action.Type.RollPlanarDie -> False
  Action.Type.RepeatPass -> False
  Action.Type.PassUntilEmpty -> False
  Action.Type.RerollShownDie _ _ -> False
  Action.Type.Ignore _ _ -> False
  Action.Type.EndEffect {} -> False
  Action.Type.MakeLaterPayment {} -> False
  Action.Type.PayLifeForMana _ _ -> False
  Action.Type.ActivateManaAbility _ -> False
  Action.Type.Pass -> False

-- The CR 601.2f arithmetic, with no board at all. The unit half of the cost
-- axis; the gate cards below are the gameplay half.
red :: ManaSymbol.ManaSymbol
red = ManaSymbol.OfType (ManaType.Colored Color.Red)

blue :: ManaSymbol.ManaSymbol
blue = ManaSymbol.OfType (ManaType.Colored Color.Blue)

white :: ManaSymbol.ManaSymbol
white = ManaSymbol.OfType (ManaType.Colored Color.White)

black :: ManaSymbol.ManaSymbol
black = ManaSymbol.OfType (ManaType.Colored Color.Black)

green :: ManaSymbol.ManaSymbol
green = ManaSymbol.OfType (ManaType.Colored Color.Green)

-- CR 107.4c's {C}, the mana type that is not a colour. CR 118.7b names it
-- alongside the colours; CR 118.7d is the arm that is about it alone, where CR
-- 118.7c is about the coloured symbols above.
colorless :: ManaSymbol.ManaSymbol
colorless = ManaSymbol.OfType ManaType.Colorless

-- CR 107.4f's {G/P}. A Color rather than a ManaType, since every Phyrexian
-- symbol is coloured.
phyrexianGreen :: ManaSymbol.ManaSymbol
phyrexianGreen = ManaSymbol.Phyrexian Color.Green

-- CR 601.2f's adjustments as this suite's assertions state them: the increases,
-- the reductions each floored at zero and each SPILLING what the cost cannot use
-- (CR 118.7b-d), and no added components -- the floor is Heartstone's sentence
-- and Parun.Types.CostAdjustments.components is Brutal Suppression's, and no
-- spell-cost effect states either (the activation side of both is proved against
-- the card in Parun.ActivateSpec).
adjustments :: [ManaCost.ManaCost] -> [ManaCost.ManaCost] -> CostAdjustments.CostAdjustments
adjustments increases reductions =
  CostAdjustments.MkCostAdjustments
    { CostAdjustments.increases = increases,
      CostAdjustments.reductions = fmap (\reduction -> AppliedReduction.MkAppliedReduction reduction 0 Nothing) reductions,
      CostAdjustments.components = [],
      CostAdjustments.floors = [],
      CostAdjustments.keywordCost = KeywordCostChange.none
    }

-- `adjustments` with every reduction CONFINED to the coloured mana paid, which
-- is Edgewalker's "This effect reduces only the amount of colored mana you pay"
-- (CR 101.1) and the one thing that stops CR 118.7b-d's spill. The pair of
-- helpers is what lets a case assert the two readings against one cost.
confinedAdjustments :: [ManaCost.ManaCost] -> CostAdjustments.CostAdjustments
confinedAdjustments reductions =
  (adjustments [] reductions)
    { CostAdjustments.reductions = fmap (\reduction -> AppliedReduction.MkAppliedReduction reduction 0 (Just (ManaFilter.NotOfType ManaType.Colorless))) reductions
    }

-- A reduction by an amount of GENERIC mana (CR 118.7a) -- the Medallion's shape,
-- and the only shape a reduction had before Edgewalker.
generic :: Natural.Natural -> ManaCost.ManaCost
generic n = ManaCost.MkManaCost [ManaSymbol.Generic n]

-- Cost.total via a bare ManaCost, component-free -- this suite predates P8's
-- Cost/CostComponent generalization and exercises only the mana half
-- (spellCostAdjustments), so the wrap-and-unwrap stays local here instead of
-- rewriting every assertion below to a full Cost.Type.MkCost literal.
totalManaCost :: PlayerId.PlayerId -> ObjectId.ObjectId -> ManaCost.ManaCost -> GameState.GameState -> Maybe ManaCost.ManaCost
totalManaCost pid oid manaCost gs = Cost.Type.mana (Cost.total pid oid (Cost.Type.MkCost (Just manaCost) []) gs)

adjustmentSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
adjustmentSpec s =
  Spec.describe s "Adjustments" $ do
    Spec.it s "no adjustments is the identity on a printed cost" $
      Spec.assertEqWith
        s
        "unchanged"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] []) (ManaCost.MkManaCost [ManaSymbol.Generic 1, red]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1, red])

    Spec.it s "CR 601.2f an increase adds generic mana" $
      Spec.assertEqWith
        s
        "{R} taxed by {1} is {1}{R}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [generic 1] []) (ManaCost.MkManaCost [red]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1, red])

    Spec.it s "CR 601.2f an increase adds a coloured symbol" $
      Spec.assertEqWith
        s
        "{1}{B} taxed by Derelor's {B} is {1}{B}{B}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [ManaCost.MkManaCost [black]] []) (ManaCost.MkManaCost [ManaSymbol.Generic 1, black]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1, black, black])

    -- CR 118.7a: "Effects that reduce a cost by an amount of generic mana
    -- affect only the generic mana component of that cost. They can't affect
    -- the colored or colorless mana components."
    Spec.it s "CR 118.7a a reduction with no generic component to take is lost" $
      Spec.assertEqWith
        s
        "{U} reduced by {1} is still {U}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [generic 1]) (ManaCost.MkManaCost [blue]))
        (ManaCost.MkManaCost [blue])

    Spec.it s "CR 118.7a a reduction takes only the generic component" $
      Spec.assertEqWith
        s
        "{2}{U} reduced by {1} is {1}{U}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [generic 1]) (ManaCost.MkManaCost [ManaSymbol.Generic 2, blue]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1, blue])

    Spec.it s "CR 601.2f the total can't be reduced below {0}" $
      Spec.assertEqWith
        s
        "{1} reduced by {3} is {0}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [generic 3]) (ManaCost.MkManaCost [ManaSymbol.Generic 1]))
        (ManaCost.MkManaCost [])

    -- THE ORDER TEST, in the small. Increase first gives {1}{U}, which the
    -- reduction takes back to {U}. Reduce first loses the reduction to CR
    -- 118.7a's empty generic component, and the increase then leaves {1}{U}.
    Spec.it s "CR 601.2f every increase applies before any reduction" $
      Spec.assertEqWith
        s
        "{U} +{1} -{1} is {U}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [generic 1] [generic 1]) (ManaCost.MkManaCost [blue]))
        (ManaCost.MkManaCost [blue])

    -- CR 118.7's typed half, which CR 118.7a's generic half above cannot
    -- reach: a reduction that NAMES a mana type takes that type's symbols.
    Spec.it s "CR 118.7 a typed reduction takes the cost's matching symbols" $
      Spec.assertEqWith
        s
        "{1}{W}{B} reduced by {W}{B} is {1}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [white, black]]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, white, black]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1])

    Spec.it s "CR 118.7 one reducing symbol takes exactly one matching symbol" $
      Spec.assertEqWith
        s
        "{W}{W} reduced by {W} is {W}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [white]]) (ManaCost.MkManaCost [white, white]))
        (ManaCost.MkManaCost [white])

    -- THE HEADLINE FALSIFIER for the typed half, in its two readings. CR 118.7b:
    -- the {B} half is an amount of coloured mana this cost does not require, so
    -- it comes off the generic component instead and {1}{W} pays nothing at all.
    Spec.it s "CR 118.7b an excess typed reduction spills onto the generic component" $
      Spec.assertEqWith
        s
        "{1}{W} reduced by {W}{B} is {0}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [white, black]]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, white]))
        (ManaCost.MkManaCost [])

    -- THE OTHER READING, on the same cost and the same reduction, which is what
    -- makes the pair prove the flag rather than the arithmetic: Edgewalker's
    -- "This effect reduces only the amount of colored mana you pay" is card text
    -- CR 101.1 lets override CR 118.7b, and its own reminder text is the
    -- assertion -- "if you cast a Cleric spell with mana cost {1}{W}, it costs
    -- {1} to cast".
    Spec.it s "CR 101.1 a reduction confined to coloured mana drops the excess instead" $
      Spec.assertEqWith
        s
        "{1}{W} reduced by a confined {W}{B} is {1}"
        (CostAdjustments.Engine.applyAdjustments (confinedAdjustments [ManaCost.MkManaCost [white, black]]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, white]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1])

    -- Ruling: "If you have more than one of these on the battlefield, the cost
    -- reduction is cumulative." Cumulative, and still bounded by what the cost
    -- actually has to give -- the second pair finds no white and no black left,
    -- so CR 118.7c sends both symbols at the {1} and CR 601.2f floors the rest.
    Spec.it s "CR 118.7c two typed reductions pool, and the second spills onto the generic component" $
      Spec.assertEqWith
        s
        "{1}{W}{B} reduced by {W}{B} twice is {0}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [white, black], ManaCost.MkManaCost [white, black]]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, white, black]))
        (ManaCost.MkManaCost [])

    -- The same pooling under Edgewalker's own sentence, which is what two
    -- Edgewalkers really do: the second pair strands with nothing to take and
    -- nothing to spill onto.
    Spec.it s "CR 101.1 two confined typed reductions leave the generic component alone" $
      Spec.assertEqWith
        s
        "{1}{W}{B} reduced by a confined {W}{B} twice is {1}"
        (CostAdjustments.Engine.applyAdjustments (confinedAdjustments [ManaCost.MkManaCost [white, black], ManaCost.MkManaCost [white, black]]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, white, black]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1])

    -- CR 118.7c's own wording, which CR 118.7b's arm does not reach: the cost
    -- HAS a mana component of that colour and the reduction EXCEEDS it, so the
    -- colour goes to nothing and the DIFFERENCE comes off the generic component.
    -- {2}{W} reduced by {W}{W} keeps one generic mana; dropping the excess would
    -- leave {2}.
    Spec.it s "CR 118.7c a reduction exceeding the cost's colour spills the difference" $
      Spec.assertEqWith
        s
        "{2}{W} reduced by {W}{W} is {1}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [white, white]]) (ManaCost.MkManaCost [ManaSymbol.Generic 2, white]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1])

    -- CR 118.7d, the colourless half of the same sentence, which is a DIFFERENT
    -- mana type and not a colour: {2}{C} reduced by {C}{C} loses its {C} and one
    -- generic mana. Nothing in Parun.Engine.Cost reads the two arms apart -- both
    -- are an OfType -- and this case is what says so.
    Spec.it s "CR 118.7d the same holds of a colourless component" $
      Spec.assertEqWith
        s
        "{2}{C} reduced by {C}{C} is {1}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [colorless, colorless]]) (ManaCost.MkManaCost [ManaSymbol.Generic 2, colorless]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1])

    -- CR 118.7a is NOT the mirror image: a GENERIC reduction that exceeds the
    -- generic component stops there rather than spilling the other way onto the
    -- coloured symbols. The pair with the case above is what keeps the spill
    -- one-directional.
    Spec.it s "CR 118.7a a generic reduction never spills onto a coloured symbol" $
      Spec.assertEqWith
        s
        "{1}{W} reduced by {2} is {W}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [generic 2]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, white]))
        (ManaCost.MkManaCost [white])

    -- CR 118.7f, in the small: the two SIDES of the cancellation read a
    -- Phyrexian symbol differently. A reduction written {G/P} names green, and
    -- a cost written {G/P} names nothing yet -- so the same pair of symbols
    -- cancels in one direction and not the other. The board-level group below
    -- is what proves each half against a card.
    Spec.it s "CR 118.7f a Phyrexian reduction takes one mana of its colour" $
      Spec.assertEqWith
        s
        "{1}{G} reduced by {G/P} is {1}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [phyrexianGreen]]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, green]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1])

    Spec.it s "a Phyrexian symbol in the COST is not what a reduction of its colour takes" $
      Spec.assertEqWith
        s
        "{G/P} reduced by {G} is still {G/P}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [green]]) (ManaCost.MkManaCost [phyrexianGreen]))
        (ManaCost.MkManaCost [phyrexianGreen])

    -- CR 118.7e, in the small: WHICH TWO THINGS the payer is choosing between.
    -- "If a colored or colorless half is chosen, the cost is reduced by one mana
    -- of that type. If a generic half is chosen, the cost is reduced by an
    -- amount of generic mana equal to that half's number" -- so a colour/colour
    -- symbol offers two OfTypes and a monocolored one offers an OfType against
    -- CR 107.4e's {2}. Cost.announceReductions puts exactly this list on the
    -- wire, and the board-level groups below prove each half against a card.
    Spec.it s "CR 118.7e a hybrid reduction offers its two halves" $ do
      Spec.assertEqWith
        s
        "{W/U} offers {W} and {U}"
        (Production.hybridHalvesOf (ManaSymbol.Hybrid (Hybrid.MkHybrid (ManaType.Colored Color.White) (ManaType.Colored Color.Blue))))
        (Just [white, blue])
      Spec.assertEqWith
        s
        "{2/B} offers {B} and {2}"
        (Production.hybridHalvesOf (ManaSymbol.MonocoloredHybrid (ManaType.Colored Color.Black)))
        (Just [black, ManaSymbol.Generic 2])

    -- CR 107.4f's hybrid Phyrexian symbol offers its two colours and not its 2
    -- life (Production.hybridHalvesOf says why). The scenarios
    -- cr-118-7e-a-g-u-p-reduction-* and cr-118-7e-the-same-g-u-p-reduction-*
    -- prove each half against Synthetic Hybrid Phyrexian Discount.
    Spec.it s "CR 118.7e a hybrid Phyrexian reduction offers its two colours" $
      Spec.assertEqWith
        s
        "{G/U/P} offers {G} and {U}"
        (Production.hybridHalvesOf (ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian Color.Green Color.Blue)))
        (Just [green, blue])

    -- The symbols CR 118.7e does NOT reach, and each for its own reason: a
    -- printed amount of generic mana and a plain coloured symbol have one half
    -- to begin with, CR 118.7f gives a Phyrexian reduction its colour outright,
    -- and CR 118.7g makes an {S} reduction generic mana. A Just here would put a
    -- prompt in front of a player with nothing to decide.
    Spec.it s "a symbol with no halves is not asked about" $ do
      Spec.assertEqWith s "{1}" (Production.hybridHalvesOf (ManaSymbol.Generic 1)) Nothing
      Spec.assertEqWith s "{G}" (Production.hybridHalvesOf green) Nothing
      Spec.assertEqWith s "{G/P}" (Production.hybridHalvesOf phyrexianGreen) Nothing
      Spec.assertEqWith s "{S}" (Production.hybridHalvesOf ManaSymbol.Snow) Nothing

    -- Parun.Types.ManaSymbol calls `Hybrid t t` degenerate rather than illegal,
    -- and no card prints one. Both halves are the same symbol, so there is
    -- nothing to observe about the answer and CR 118.7e's prompt is elided --
    -- the one elision this rule permits.
    Spec.it s "a hybrid of one type offers one half, not the same one twice" $
      Spec.assertEqWith
        s
        "{W/W} offers {W}"
        (Production.hybridHalvesOf (ManaSymbol.Hybrid (Hybrid.MkHybrid (ManaType.Colored Color.White) (ManaType.Colored Color.White))))
        (Just [white])

    -- Both halves of a colour/colour hybrid really do bite a cost that prints
    -- both colours, which the board groups below cannot show: their cost prints
    -- one of the two, deliberately, so that the count tells the answers apart.
    -- These are the symbols announceReductions leaves behind, cancelled by
    -- applyAdjustments' ordinary typed path.
    Spec.it s "CR 118.7e either half of a {W/B} takes its own symbol" $ do
      Spec.assertEqWith
        s
        "{1}{W}{B} reduced by the white half is {1}{B}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [white]]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, white, black]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1, black])
      Spec.assertEqWith
        s
        "{1}{W}{B} reduced by the black half is {1}{W}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [black]]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, white, black]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1, white])

    -- CR 118.7g, in the small, and the other arm where the two sides part
    -- company. A reduction written {S} is an amount of GENERIC mana, so it
    -- comes off the generic component exactly as a {1} would.
    Spec.it s "CR 118.7g an {S} reduction takes that much generic mana" $
      Spec.assertEqWith
        s
        "{2}{U} reduced by {S} is {1}{U}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [ManaSymbol.Snow]]) (ManaCost.MkManaCost [ManaSymbol.Generic 2, blue]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1, blue])

    -- CR 107.4h's half of the same split: "Effects that reduce the amount of
    -- generic mana you pay don't affect {S} costs." So an {S} in a COST is no
    -- part of the generic component a reduction comes off -- were it counted
    -- there, the {1} below would survive the reduction and re-emit as generic.
    -- {1}{S} is Adarkar Windform's activation cost, not a printed mana cost:
    -- Magic's three {S} mana costs are Arcum's Astrolabe's {S}, Icehide Golem's
    -- {S} and Wowzer, the Aspirational's {C}{W}{U}{B}{R}{G}{S}, and none of them
    -- carries the generic component that makes the two readings differ.
    Spec.it s "CR 107.4h a generic reduction does not affect an {S} in the cost" $
      Spec.assertEqWith
        s
        "{1}{S} reduced by {1} is {S}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [generic 1]) (ManaCost.MkManaCost [ManaSymbol.Generic 1, ManaSymbol.Snow]))
        (ManaCost.MkManaCost [ManaSymbol.Snow])

    -- The two halves of ONE reduction, on the two halves of one cost: CR
    -- 118.7a routes the {1} to the generic component and the {U} takes the
    -- blue symbol, and neither reaches into the other's component.
    Spec.it s "CR 118.7a a mixed reduction splits by component" $
      Spec.assertEqWith
        s
        "{2}{U} reduced by {1}{U} is {1}"
        (CostAdjustments.Engine.applyAdjustments (adjustments [] [ManaCost.MkManaCost [ManaSymbol.Generic 1, blue]]) (ManaCost.MkManaCost [ManaSymbol.Generic 2, blue]))
        (ManaCost.MkManaCost [ManaSymbol.Generic 1])

-- alice controls Thalia and `n` untapped Mountains; her hand holds one
-- Lightning Bolt ({R} instant -- noncreature) and one Goblin Piker ({1}{R}
-- creature). Loaded fresh inside each case that needs it -- equivalent
-- because loading is deterministic and cached (batch-recipe.md).
thaliaBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Int -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
thaliaBoard mountain thalia lightningBolt piker n =
  let base = S.landsInPlay mountain n
      (_, gs1) = S.addPermanent thalia S.alice base
      (bolt, gs2) = S.addHandCard lightningBolt S.alice gs1
      (pikerId, gs3) = S.addHandCard piker S.alice gs2
   in ( bolt,
        pikerId,
        gs3
          { GameState.turn =
              (GameState.turn gs3)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Thalia, Guardian of Thraben {1}{W} Legendary Creature -- Human Soldier 2/1:
-- "First strike / Noncreature spells cost {1} more to cast."
thaliaSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
thaliaSpec s registry =
  Spec.describe s "Thalia" $ do
    Spec.it s "CR 601.2f a noncreature spell's total cost is one more" $ do
      mountain <- S.printingOf s registry "Mountain"
      thalia <- S.printingOf s registry "Thalia, Guardian of Thraben"
      lightningBolt <- S.printingOf s registry "Lightning Bolt"
      piker <- S.printingOf s registry "Goblin Piker"
      let (bolt, _, gs) = thaliaBoard mountain thalia lightningBolt piker 3
      Spec.assertEqWith
        s
        "{R} becomes {1}{R}"
        (totalManaCost S.alice bolt (ManaCost.MkManaCost [red]) gs)
        (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1, red]))

    -- Ruling: "Thalia's ability affects each spell that's not a creature
    -- spell, including your own." The Filter reads the PROJECTION.
    Spec.it s "a creature spell fails the effect's criterion, so it is unaffected" $ do
      mountain <- S.printingOf s registry "Mountain"
      thalia <- S.printingOf s registry "Thalia, Guardian of Thraben"
      lightningBolt <- S.printingOf s registry "Lightning Bolt"
      piker <- S.printingOf s registry "Goblin Piker"
      let (_, pikerId, gs) = thaliaBoard mountain thalia lightningBolt piker 3
      Spec.assertEqWith
        s
        "{1}{R} stays {1}{R}"
        (totalManaCost S.alice pikerId (ManaCost.MkManaCost [ManaSymbol.Generic 1, red]) gs)
        (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1, red]))

    -- The castability site; payment is a scenario
    -- (data/scenarios/player-effect/cr-601-2f-thalia-s-taxed-*). Taxing
    -- castability but not payment lets the player underpay; taxing payment but
    -- not castability offers a cast that cannot be afforded, and nothing
    -- REPAIRS a cast partway -- that is a wedged game, not a rejected action.
    Spec.it s "CR 601.2f castability is measured against the total cost" $ do
      mountain <- S.printingOf s registry "Mountain"
      thalia <- S.printingOf s registry "Thalia, Guardian of Thraben"
      lightningBolt <- S.printingOf s registry "Lightning Bolt"
      piker <- S.printingOf s registry "Goblin Piker"
      let (boltOne, _, oneLand) = thaliaBoard mountain thalia lightningBolt piker 1
          (boltTwo, _, twoLands) = thaliaBoard mountain thalia lightningBolt piker 2
          (_, pikerTwo, twoLandsAgain) = thaliaBoard mountain thalia lightningBolt piker 2
      Spec.assertBool s (not (S.castable S.alice boltOne oneLand)) "one Mountain is not enough for a taxed Bolt"
      Spec.assertBool s (S.castable S.alice boltTwo twoLands) "two Mountains are"
      Spec.assertBool s (S.castable S.alice pikerTwo twoLandsAgain) "and an untaxed creature spell needs only its printed two"

    -- The AnyPlayer scope: Thalia's controller is taxed (every assertion
    -- above is alice's own spell) and so is her opponent.
    Spec.it s "CR 611.1 the opponent is taxed too" $ do
      mountain <- S.printingOf s registry "Mountain"
      thalia <- S.printingOf s registry "Thalia, Guardian of Thraben"
      lightningBolt <- S.printingOf s registry "Lightning Bolt"
      piker <- S.printingOf s registry "Goblin Piker"
      let (_, _, gs) = thaliaBoard mountain thalia lightningBolt piker 3
          (bobBolt, withBob) = S.addHandCard lightningBolt S.bob gs
      Spec.assertEqWith
        s
        "bob's {R} is also {1}{R}"
        (totalManaCost S.bob bobBolt (ManaCost.MkManaCost [red]) withBob)
        (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1, red]))

-- alice controls `copies` Synthetic Phyrexian Discounts and `n` untapped
-- Forests; her hand holds one Longtusk Cub ({1}{G} green Cat) and one Mutagenic
-- Growth ({G/P} green instant). Loaded fresh inside each case that needs it --
-- equivalent because loading is deterministic and cached (batch-recipe.md).
phyrexianDiscountBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Int -> Int -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
phyrexianDiscountBoard forest discount cub growth copies n =
  let base = S.landsInPlay forest n
      put g _ = snd (S.addPermanent discount S.alice g)
      withCopies = Foldable.foldl' put base [1 .. copies]
      (cubId, gs1) = S.addHandCard cub S.alice withCopies
      (growthId, gs2) = S.addHandCard growth S.alice gs1
   in ( cubId,
        growthId,
        gs2
          { GameState.turn =
              (GameState.turn gs2)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Synthetic Phyrexian Discount {2} Artifact: "Green spells you cast cost {G/P}
-- less to cast."
--
-- SYNTHETIC, and the only synthetic in this file. CR 118.7f exists to say what
-- a reduction written with a Phyrexian mana symbol does, so nothing in the
-- rules forbids the printing -- the pool merely lacks one. All 41 cards whose
-- oracle text carries a Phyrexian symbol (Scryfall, 2026-08-05) spend it in a
-- COST, never as the amount of a reduction, and none of the 539 cards saying
-- "less to cast" names one.
--
-- Green because Mutagenic Growth's whole cost is {G/P}, and the third case below
-- aims this reduction straight at it: the two sides of the
-- cancellation read the same symbol differently, and matching the colours is
-- what makes that visible rather than merely stipulated.
phyrexianDiscountSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
phyrexianDiscountSpec s registry =
  Spec.describe s "SyntheticPhyrexianDiscount" $ do
    -- THE HEADLINE FALSIFIER, and it separates all three readings of the
    -- reduction at once. CR 118.7f takes "one mana of that symbol's color", so
    -- {1}{G} loses its {G} and keeps its {1}. Reading the symbol as generic
    -- would leave {G}; reading it as no type at all -- what the arm did before
    -- -- would leave {1}{G} untouched.
    Spec.it s "CR 118.7f a reduction written {G/P} takes one green mana off the cost" $ do
      forest <- S.printingOf s registry "Forest"
      discount <- S.printingOf s registry "Synthetic Phyrexian Discount"
      cub <- S.printingOf s registry "Longtusk Cub"
      growth <- S.printingOf s registry "Mutagenic Growth"
      let (cubId, _, gs) = phyrexianDiscountBoard forest discount cub growth 1 2
      Spec.assertEqWith
        s
        "{1}{G} becomes {1}"
        (totalManaCost S.alice cubId (ManaCost.MkManaCost [ManaSymbol.Generic 1, green]) gs)
        (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1]))

    -- THE OTHER SIDE of the same symbol, and the reason CR 118.7f is a rule
    -- about REDUCTIONS only. Mutagenic Growth's printed {G/P} is a symbol its
    -- controller has not yet announced a route for (CR 601.2b precedes CR
    -- 601.2f), so there is no green mana in the cost for a green reduction to
    -- cancel -- Edgewalker's ruling read this way round, "if you choose to pay
    -- such a cost with {W} or {B}, Edgewalker can reduce that part of the
    -- cost". The reduction here is spent by nothing.
    --
    -- CR 118.7b turns the unspent green into one GENERIC mana, and this cost has
    -- no generic component for CR 118.7a to take it off, so {G/P} is the answer
    -- whether the stranded symbol spills or not.
    Spec.it s "an unannounced Phyrexian symbol in the COST offers nothing to cancel" $ do
      forest <- S.printingOf s registry "Forest"
      discount <- S.printingOf s registry "Synthetic Phyrexian Discount"
      cub <- S.printingOf s registry "Longtusk Cub"
      growth <- S.printingOf s registry "Mutagenic Growth"
      let (_, growthId, gs) = phyrexianDiscountBoard forest discount cub growth 1 2
      Spec.assertEqWith
        s
        "{G/P} stays {G/P}"
        (totalManaCost S.alice growthId (ManaCost.MkManaCost [phyrexianGreen]) gs)
        (Just (ManaCost.MkManaCost [phyrexianGreen]))

    -- NO colour-criterion case here, deliberately. A non-green spell prints no
    -- {G} either, so a {G/P} reduction would take nothing from it whatever the
    -- Filter said -- the assertion would pass for the wrong reason, and it did
    -- under mutation. Parun.Engine.Filter's colour atom is proved by the
    -- SapphireMedallion group instead, and the mutation that DOES discriminate
    -- here (this card's HasColor Green flipped to Red) breaks the cases that
    -- assert a discount.

    -- The castability site, as the Edgewalker group tests it; payment is a
    -- scenario (data/scenarios/player-effect/cr-601-2f-a-g-p-*). One Forest is
    -- the amount that tells {1} apart from {1}{G}.
    Spec.it s "CR 601.2f castability is measured against the total cost" $ do
      forest <- S.printingOf s registry "Forest"
      discount <- S.printingOf s registry "Synthetic Phyrexian Discount"
      cub <- S.printingOf s registry "Longtusk Cub"
      growth <- S.printingOf s registry "Mutagenic Growth"
      let (discounted, _, withDiscount) = phyrexianDiscountBoard forest discount cub growth 1 1
          (undiscounted, _, bare) = phyrexianDiscountBoard forest discount cub growth 0 1
      Spec.assertBool s (not (S.castable S.alice undiscounted bare)) "one Forest cannot pay a printed {1}{G}"
      Spec.assertBool s (S.castable S.alice discounted withDiscount) "but it can pay the discounted {1}"

-- alice controls `copies` Synthetic Snow Discounts and `n` untapped Forests; her
-- hand holds one Longtusk Cub ({1}{G} green Cat) and one Goblin Piker ({1}{R}
-- red Goblin). Loaded fresh inside each case that needs it -- equivalent because
-- loading is deterministic and cached (batch-recipe.md).
snowDiscountBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Int -> Int -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
snowDiscountBoard forest discount cub piker copies n =
  let base = S.landsInPlay forest n
      put g _ = snd (S.addPermanent discount S.alice g)
      withCopies = Foldable.foldl' put base [1 .. copies]
      (cubId, gs1) = S.addHandCard cub S.alice withCopies
      (pikerId, gs2) = S.addHandCard piker S.alice gs1
   in ( cubId,
        pikerId,
        gs2
          { GameState.turn =
              (GameState.turn gs2)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Synthetic Snow Discount {2} Artifact: "Green spells you cast cost {S} less to
-- cast."
--
-- SYNTHETIC, and the file's second. CR 118.7g exists to say what a reduction
-- written with snow mana symbols does, so nothing in the rules forbids the
-- printing -- the pool merely lacks one. All 46 cards whose oracle text carries
-- an {S} (Scryfall, 2026-08-05, digital-only printings included) spend it in a
-- cost or measure how much of it was spent, never as the amount of a reduction,
-- and no card's text contains "{S} less".
--
-- The criterion is green, and which criterion it is does not matter to CR
-- 118.7g: what the rule turns the {S} into is GENERIC mana, which is no more
-- particular about the spell than about the cost. What DOES matter is the spell
-- the reduction is aimed at, and green puts Longtusk Cub's {1}{G} in hand -- a
-- cost with a generic component, where 0-vs-1 is directly visible. Aim the same
-- reduction at a cost without one and both readings agree, which is the trap
-- this group's cases are shaped to avoid.
snowDiscountSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
snowDiscountSpec s registry =
  Spec.describe s "SyntheticSnowDiscount" $ do
    -- THE HEADLINE FALSIFIER. CR 118.7g reduces the cost by one GENERIC mana,
    -- so {1}{G} loses its {1} and keeps its {G}. Reading the {S} as nothing at
    -- all -- what the arm did before -- leaves {1}{G} untouched, and reading it
    -- as a typed symbol would have to name a type CR 107.4h says it has not
    -- got.
    Spec.it s "CR 118.7g a reduction written {S} takes one generic mana off the cost" $ do
      forest <- S.printingOf s registry "Forest"
      discount <- S.printingOf s registry "Synthetic Snow Discount"
      cub <- S.printingOf s registry "Longtusk Cub"
      piker <- S.printingOf s registry "Goblin Piker"
      let (cubId, _, gs) = snowDiscountBoard forest discount cub piker 1 2
      Spec.assertEqWith
        s
        "{1}{G} becomes {G}"
        (totalManaCost S.alice cubId (ManaCost.MkManaCost [ManaSymbol.Generic 1, green]) gs)
        (Just (ManaCost.MkManaCost [green]))

    -- The colour criterion, and unlike the Phyrexian group's it DISCRIMINATES:
    -- a generic reduction does not care what the cost prints, so {1}{R} would
    -- lose its {1} just as {1}{G} does if the Filter let the reduction reach
    -- it. Flipping this card's HasColor Green to Red breaks this case and the
    -- headline both.
    Spec.it s "a red spell fails the effect's criterion, so its generic component survives" $ do
      forest <- S.printingOf s registry "Forest"
      discount <- S.printingOf s registry "Synthetic Snow Discount"
      cub <- S.printingOf s registry "Longtusk Cub"
      piker <- S.printingOf s registry "Goblin Piker"
      let (_, pikerId, gs) = snowDiscountBoard forest discount cub piker 1 2
      Spec.assertEqWith
        s
        "{1}{R} stays {1}{R}"
        (totalManaCost S.alice pikerId (ManaCost.MkManaCost [ManaSymbol.Generic 1, red]) gs)
        (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1, red]))

    -- The castability site, as the Edgewalker and Phyrexian groups test it;
    -- payment is a scenario (data/scenarios/player-effect/cr-601-2f-an-s-*). One
    -- Forest is the amount that tells {G} apart from
    -- {1}{G}.
    Spec.it s "CR 601.2f castability is measured against the total cost" $ do
      forest <- S.printingOf s registry "Forest"
      discount <- S.printingOf s registry "Synthetic Snow Discount"
      cub <- S.printingOf s registry "Longtusk Cub"
      piker <- S.printingOf s registry "Goblin Piker"
      let (discounted, _, withDiscount) = snowDiscountBoard forest discount cub piker 1 1
          (undiscounted, _, bare) = snowDiscountBoard forest discount cub piker 0 1
      Spec.assertBool s (not (S.castable S.alice undiscounted bare)) "one Forest cannot pay a printed {1}{G}"
      Spec.assertBool s (S.castable S.alice discounted withDiscount) "but it can pay the discounted {G}"

-- alice controls `copies` reducers and `n` untapped lands of one printing; her
-- hand holds one `spell` and one Sol Ring ({1} colourless Artifact). Shared by
-- the two hybrid-reduction groups below, which differ in which hybrid symbol
-- their reducer is written with and in which black spell that symbol is aimed
-- at. The land is a Swamp everywhere but the one gate case that needs a board
-- producing no black mana. Loaded fresh inside each case that needs it --
-- equivalent because loading is deterministic and cached (batch-recipe.md).
hybridDiscountBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Int -> Int -> (ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
hybridDiscountBoard land discount spell solRing copies n =
  let base = S.landsInPlay land n
      put g _ = snd (S.addPermanent discount S.alice g)
      withCopies = Foldable.foldl' put base [1 .. copies]
      (spellId, gs1) = S.addHandCard spell S.alice withCopies
      (ringId, gs2) = S.addHandCard solRing S.alice gs1
   in ( spellId,
        ringId,
        gs2
          { GameState.turn =
              (GameState.turn gs2)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      )

-- Synthetic Monocolored Hybrid Discount {2} Artifact: "Black spells you cast
-- cost {2/B} less to cast."
--
-- SYNTHETIC, and the file's third. CR 118.7e exists to say what a reduction
-- written with a hybrid mana symbol does, so nothing in the rules forbids the
-- printing -- the pool merely lacks one. Of the 38,542 cards in Scryfall's
-- Oracle Cards bulk (2026-08-06, which carries un-set, playtest and digital-only
-- printings), not one states a reduction whose amount contains a hybrid symbol;
-- the three whose text puts a hybrid symbol in the same sentence as "less"
-- (Fiend Artisan, Eagle's Rescue, Reaping Willow) all spend it in an activation
-- cost beside a "mana value N or less".
--
-- {2/B} is CR 118.7e's own worked example, and the shape whose two halves differ
-- in the NUMBER of mana they take: "one black mana" against "two generic mana".
-- Khabál Ghoul's {2}{B} is the cost both halves bite -- it has a black symbol
-- for the one and a generic component of two for the other -- which is what
-- makes the pair below disagree by a whole land. THREE SWAMPS is the board that
-- tells the three readings apart: full price taps three, the {B} half taps two,
-- the {2} half taps one.
--
-- CR 118.7b-c cannot reach this group: the {2} half is generic mana and the {B}
-- half finds a black symbol waiting for it, so neither half is ever the excess
-- that rule spills onto the generic component.
monocoloredHybridDiscountSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
monocoloredHybridDiscountSpec s registry =
  Spec.describe s "SyntheticMonocoloredHybridDiscount" $ do
    -- CR 118.7e AT THE GATE. Two Swamps cannot pay Khabál Ghoul's printed
    -- {2}{B}, and either half of the reduction brings it into range: the {B}
    -- half leaves {2} and the {2} half leaves {B}. The control differs in ONE
    -- thing, the reducer's presence.
    Spec.it s "CR 118.7e a hybrid reduction makes a spell castable that full price does not" $ do
      swamp <- S.printingOf s registry "Swamp"
      discount <- S.printingOf s registry "Synthetic Monocolored Hybrid Discount"
      ghoul <- S.printingOf s registry "Khabál Ghoul"
      solRing <- S.printingOf s registry "Sol Ring"
      let (discounted, _, withDiscount) = hybridDiscountBoard swamp discount ghoul solRing 1 2
          (undiscounted, _, bare) = hybridDiscountBoard swamp discount ghoul solRing 0 2
      Spec.assertBool s (not (S.castable S.alice undiscounted bare)) "two Swamps cannot pay a printed {2}{B}"
      Spec.assertBool s (S.castable S.alice discounted withDiscount) "but they can pay it reduced"

    -- WHICH half the gate has to reach for. One Swamp pays only the {2} half's
    -- {B}: the {B} half leaves {2}, which one Swamp cannot pay. So a gate that
    -- resolved the symbol one fixed way -- or took the first resolution -- would
    -- answer False here, where CR 118.7e gives the choice to the payer and makes
    -- the honest question whether SOME resolution pays.
    Spec.it s "CR 118.7e the gate reaches the half that pays and not merely the first" $ do
      swamp <- S.printingOf s registry "Swamp"
      discount <- S.printingOf s registry "Synthetic Monocolored Hybrid Discount"
      ghoul <- S.printingOf s registry "Khabál Ghoul"
      solRing <- S.printingOf s registry "Sol Ring"
      let (discounted, _, withDiscount) = hybridDiscountBoard swamp discount ghoul solRing 1 1
          (undiscounted, _, bare) = hybridDiscountBoard swamp discount ghoul solRing 0 1
      Spec.assertBool s (not (S.castable S.alice undiscounted bare)) "one Swamp cannot pay a printed {2}{B}"
      Spec.assertBool s (S.castable S.alice discounted withDiscount) "but it can pay the {2} half's {B}"

    -- THE OTHER DIRECTION, and the reason the gate cannot pick a half either:
    -- two Radiant Fountains make {C}{C}, which pays the {B} half's leftover {2}
    -- and cannot pay the {2} half's leftover {B}. With the case above, no fixed
    -- half answers both.
    Spec.it s "CR 118.7e the gate reaches the coloured half too" $ do
      fountain <- S.printingOf s registry "Radiant Fountain"
      discount <- S.printingOf s registry "Synthetic Monocolored Hybrid Discount"
      ghoul <- S.printingOf s registry "Khabál Ghoul"
      solRing <- S.printingOf s registry "Sol Ring"
      let (discounted, _, withDiscount) = hybridDiscountBoard fountain discount ghoul solRing 1 2
          (undiscounted, _, bare) = hybridDiscountBoard fountain discount ghoul solRing 0 2
      Spec.assertBool s (not (S.castable S.alice undiscounted bare)) "colourless mana cannot pay a printed {2}{B}"
      Spec.assertBool s (S.castable S.alice discounted withDiscount) "but it can pay the {B} half's {2}"

    -- The negative the two cases above need, and it differs from them in the
    -- mana alone: with no Swamps at all neither half is payable, so a gate that
    -- answered True whenever a resolution EXISTS fails here.
    Spec.it s "CR 118.7e the gate offers no cast that no half can pay" $ do
      swamp <- S.printingOf s registry "Swamp"
      discount <- S.printingOf s registry "Synthetic Monocolored Hybrid Discount"
      ghoul <- S.printingOf s registry "Khabál Ghoul"
      solRing <- S.printingOf s registry "Sol Ring"
      let (ghoulId, _, gs) = hybridDiscountBoard swamp discount ghoul solRing 1 0
      Spec.assertBool s (not (S.castable S.alice ghoulId gs)) "no mana pays either half"

-- alice holds nine Plains cards; the board is otherwise empty unless a
-- printing is named. Loaded fresh inside each case that needs it --
-- equivalent because loading is deterministic and cached (batch-recipe.md).
reliquaryHandOfNine :: Printing.Printing -> [Printing.Printing] -> GameState.GameState
reliquaryHandOfNine plains extra =
  let gs0 = Setup.emptyGame S.bothPlayers
      put g printing = snd (S.addPermanent printing S.alice g)
      withExtra = Foldable.foldl' put gs0 extra
      add g _ = snd (S.addHandCard plains S.alice g)
   in Foldable.foldl' add withExtra [1 .. 9 :: Int]

reliquaryCleanup :: GameState.GameState -> GameState.GameState
reliquaryCleanup gs = S.runPure S.identityAnswer gs (Engine.runTurnBasedActions (Phase.Ending EndingStep.Cleanup))

-- Reliquary Tower, a Land: "You have no maximum hand size. / {T}: Add {C}."
reliquaryTowerSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
reliquaryTowerSpec s registry =
  Spec.describe s "ReliquaryTower" $ do
    Spec.it s "CR 402.2 the maximum hand size is normally seven" $ do
      plains <- S.printingOf s registry "Plains"
      Spec.assertEqWith s "seven" (PlayerEffect.maximumHandSize S.alice (reliquaryHandOfNine plains [])) (Just 7)

    Spec.it s "CR 514.1 nine cards at cleanup discards down to seven" $ do
      plains <- S.printingOf s registry "Plains"
      let after = reliquaryCleanup (reliquaryHandOfNine plains [])
      Spec.assertEqWith s "hand" (S.handSize S.alice after) 7
      Spec.assertEqWith s "two discarded" (Foldable.length (Game.zoneMembers Zone.Graveyard S.alice after)) 2

-- alice's board with BOTH maximum-hand-size effects live, built in one of the two
-- orders: `ringsFirst` decides whether The Ten Rings' printed CR 613.7a effect is
-- older or newer than Sea Gate Restoration's stored CR 613.7b one.
--
-- The two CARRIERS are the point, and no board of two permanents can replace them.
-- A permanent takes a fresh ObjectId every time it arrives (Event.placeObject), so
-- GameState.battlefield's Set walks two printed carriers in the very order their
-- timestamps give, and a board of two printed effects cannot tell the readings
-- apart. Printed against STORED can: the gather concatenates the two lists, so
-- without the sort every stored effect is read last whatever its stamp.
--
-- Five Plains in hand, ten in the library: the sorcery draws hand-plus-one, so
-- alice ends on eleven cards -- one over The Ten Rings' maximum, which is what
-- makes the cleanup discard tell the two readings apart. The library is stocked
-- past the draw so CR 104.3c decks nobody.
ringsAndRestoration :: Bool -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (GameState.GameState, ObjectId.ObjectId)
ringsAndRestoration ringsFirst plains island tenRings restoration =
  let gs0 = Setup.emptyGame S.bothPlayers
      add printing g _ = snd (S.addPermanent printing S.alice g)
      stockHand g _ = snd (S.addHandCard plains S.alice g)
      stockLibrary g _ = snd (S.addLibraryCard plains S.alice g)
      -- Seven Islands, because the sorcery costs {4}{U}{U}{U} and is CAST rather
      -- than placed on the stack: a modal double-faced card put there by hand has
      -- no chosen half, and CR 712.8b makes that choice part of casting it.
      withLands = Foldable.foldl' (add island) gs0 [1 .. 7 :: Int]
      stocked = Foldable.foldl' stockLibrary (Foldable.foldl' stockHand withLands [1 .. 5 :: Int]) [1 .. 10 :: Int]
      (spellId, withSpell) = S.addHandCard restoration S.alice stocked
      ready =
        withSpell
          { GameState.turn =
              (GameState.turn withSpell)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          }
      frontName = CardName.MkCardName (Text.pack "Sea Gate Restoration")
      cast g = S.runPure S.identityAnswer g (Cast.castSpell S.manaPerformer S.alice spellId frontName Facing.FaceUp)
      resolve g = S.runPure S.identityAnswer g Stack.resolveTop
      rings = S.addPermanent tenRings S.alice
   in if ringsFirst
        then let (ringsId, withRings) = rings ready in (resolve (cast withRings), ringsId)
        else let (ringsId, withRings) = rings (resolve (cast ready)) in (withRings, ringsId)

-- The Ten Rings, a Legendary Artifact: "Your maximum hand size is ten." Its
-- other line, the end-step draw to ten, is Parun.TriggerSpec's.
--
-- Sea Gate Restoration, the front face of a modal double-faced card: "Draw cards
-- equal to the number of cards in your hand plus one. You have no maximum hand
-- size for the rest of the game." Only the front face is cast here; the back
-- face's "you may pay 3 life" is exercised in Parun.ReplacementSpec.
--
-- Together they are the pair CR 613.11's timestamp order decides, one on each
-- carrier: a SET maximum and a REMOVED one disagree, and Reliquary Tower's own
-- ruling says the later of the two wins. Both orders are built, so neither answer
-- can be reached by a fold that ignores the order.
theTenRingsSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
theTenRingsSpec s registry =
  Spec.describe s "TheTenRings" $ do
    -- The fixture's own claim, asserted rather than assumed: the stored effect
    -- really is the OLDER of the two on this board, so the gather has to move it
    -- ahead of the printed one it is concatenated behind. Without this the case
    -- below could pass on a board where the two orders agreed.
    Spec.it s "CR 613.7 the stored effect is older than the printed one" $ do
      plains <- S.printingOf s registry "Plains"
      tenRings <- S.printingOf s registry "The Ten Rings"
      restoration <- S.printingOf s registry "Sea Gate Restoration"
      island <- S.printingOf s registry "Island"
      let (board, ringsId) = ringsAndRestoration False plains island tenRings restoration
      Spec.assertEqWith s "one stored effect" (fmap ActivePlayerEffect.effect (StoredEffects.playerEffects (GameState.stored board))) [PlayerEffect.Type.NoMaximumHandSize]
      Spec.assertEqWith
        s
        "and it began before The Ten Rings entered"
        (fmap (\stored -> Just (ActivePlayerEffect.timestamp stored) < fmap Object.timestamp (Game.lookupObject ringsId board)) (StoredEffects.playerEffects (GameState.stored board)))
        [True]

-- Seed a stored player effect keyed to a REAL battlefield object, not
-- S.addPlayerEffect's stand-in id 998 -- so a S.youControlSource condition
-- check has something to genuinely hold or fail against. Mirrors
-- ExpirySpec's whileEffect, adapted to ActivePlayerEffect.
addPlayerEffectAt ::
  ObjectId.ObjectId ->
  Expiry.Type.Expiry ->
  AffectedPlayers.AffectedPlayers PlayerId.PlayerId ->
  PlayerEffect.Type.PlayerEffect ->
  PlayerId.PlayerId ->
  GameState.GameState ->
  GameState.GameState
addPlayerEffectAt source expiry scope effect controller gs =
  let (ts, gs1) = Game.freshTimestamp gs
      active =
        ActivePlayerEffect.MkActivePlayerEffect
          { ActivePlayerEffect.source = source,
            ActivePlayerEffect.controller = controller,
            ActivePlayerEffect.choices = SourceContext.choicesOf (Game.acquisitionOf source gs) source gs,
            ActivePlayerEffect.timestamp = ts,
            ActivePlayerEffect.began = Bookkeeping.nextEventGroup (GameState.bookkeeping gs),
            ActivePlayerEffect.expiry = expiry,
            ActivePlayerEffect.scope = scope,
            ActivePlayerEffect.effect = effect,
            ActivePlayerEffect.ability = Nothing,
            ActivePlayerEffect.slots = mempty
          }
   in gs1 {GameState.stored = (GameState.stored gs1) {StoredEffects.playerEffects = active : StoredEffects.playerEffects (GameState.stored gs1)}}

-- A real permanent on the battlefield, so the effect's condition can
-- genuinely hold rather than being false by construction. Loaded fresh
-- inside each case that needs it -- equivalent because loading is
-- deterministic and cached (batch-recipe.md).
storedConditional :: Printing.Printing -> (ObjectId.ObjectId, GameState.GameState)
storedConditional piker =
  let (srcId, withSrc) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
      conditional =
        addPlayerEffectAt
          srcId
          (Expiry.Type.While (While.MkWhile S.alice S.youControlSource Nothing WhileLimit.Unlimited))
          (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent))
          PlayerEffect.Type.CantCastSpells
          S.alice
          withSrc
   in (srcId, conditional)

-- The STORED carrier: a player effect that outlives the object that made it.
-- Hand-built here, exactly as ExpirySpec hand-builds a ContinuousEffect. Every
-- expiry now has a card driving it end to end (the Silence, Blossoming Calm and
-- Synthetic Conditional Silence scenarios in data/scenarios/cast-prohibition);
-- these stay because they discriminate shapes no single card reaches -- two
-- AtTurnOf entries keyed to two players on one handoff being the sharpest.
storedSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
storedSpec s registry =
  Spec.describe s "Stored" $ do
    let base = Setup.emptyGame S.bothPlayers
        silenced =
          S.addPlayerEffect
            Expiry.Type.AtCleanup
            (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent))
            PlayerEffect.Type.CantCastSpells
            S.alice
            base

    Spec.it s "CR 611.1 a stored effect applies through its scope" $
      do
        Spec.assertBool s (PlayerEffect.prohibitsCasting S.bob anySpellId VariableChoice.Announced silenced) "bob is prohibited"
        Spec.assertBool s (not (PlayerEffect.prohibitsCasting S.alice anySpellId VariableChoice.Announced silenced)) "alice is not"

    Spec.it s "CR 514.2 the cleanup sweep drops an AtCleanup player effect" $
      let after = Expiry.dropAtCleanup silenced
       in do
            Spec.assertEqWith s "one stored before" (Foldable.length (StoredEffects.playerEffects (GameState.stored silenced))) 1
            Spec.assertEqWith s "none after" (StoredEffects.playerEffects (GameState.stored after)) []
            Spec.assertBool s (not (PlayerEffect.prohibitsCasting S.bob anySpellId VariableChoice.Announced after)) "and bob may cast again"

    Spec.it s "CR 514.2 the cleanup sweep keeps a Never player effect" $
      let forever = S.addPlayerEffect Expiry.Type.Never (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent)) PlayerEffect.Type.CantCastSpells S.alice base
       in Spec.assertEqWith s "survives" (Foldable.length ((StoredEffects.playerEffects . GameState.stored) (Expiry.dropAtCleanup forever))) 1

    -- THE DISCRIMINATING SHAPE: two entries, keyed to the two different
    -- players, on the SAME handoff. An indiscriminate sweep (one that
    -- dropped every stored player effect) would pass the old
    -- single-entry version of this test; here it would wrongly drop
    -- bob's still-live entry too.
    Spec.it s "CR 611.2a the handoff sweep drops only the entry keyed to the player whose turn began" $
      let forBob = S.addPlayerEffect (Expiry.Type.AtTurnOf S.bob) (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent)) PlayerEffect.Type.CantCastSpells S.alice base
          armed = S.addPlayerEffect (Expiry.Type.AtTurnOf S.alice) (AffectedPlayers.Scoped (PlayerScope.Related PlayerRelation.Opponent)) PlayerEffect.Type.CantCastSpells S.alice forBob
          bobsTurn = S.runPure S.identityAnswer armed Engine.handoffTurn
       in do
            Spec.assertEqWith s "bob is active" (TurnRegisters.activePlayer (GameState.turn bobsTurn)) S.bob
            Spec.assertEqWith
              s
              "the bob-keyed entry ended; the alice-keyed entry survives"
              (fmap ActivePlayerEffect.expiry (StoredEffects.playerEffects (GameState.stored bobsTurn)))
              [Expiry.Type.AtTurnOf S.alice]

    -- The POSITIVE case: while the condition genuinely holds, the sweep
    -- must leave the effect in place and report that nothing changed.
    -- Without this, "deletes on failure" is indistinguishable from
    -- "empties the list unconditionally".
    Spec.it s "CR 611.2b the conditional sweep keeps a player effect whose condition still holds" $ do
      piker <- S.printingOf s registry "Goblin Piker"
      let (_, conditional) = storedConditional piker
          (changed, swept) = Engine.runGamePure S.identityAnswer conditional (Expiry.sweepConditional Nothing)
      Spec.assertBool s (PlayerEffect.prohibitsCasting S.bob anySpellId VariableChoice.Announced conditional) "still prohibited while the source stands"
      Spec.assertBool s (not changed) "the sweep reports no change"
      Spec.assertEqWith s "still stored" (Foldable.length (StoredEffects.playerEffects (GameState.stored swept))) 1
      Spec.assertBool s (PlayerEffect.prohibitsCasting S.bob anySpellId VariableChoice.Announced swept) "still prohibited after a no-op sweep"

    Spec.it s "CR 611.2b the conditional sweep deletes a player effect whose condition has failed" $ do
      piker <- S.printingOf s registry "Goblin Piker"
      let (srcId, conditional) = storedConditional piker
          gone = S.runPure S.identityAnswer conditional (Event.destroy Settle.none Regenerability.Regenerable [srcId])
          (changed, swept) = Engine.runGamePure S.identityAnswer gone (Expiry.sweepConditional Nothing)
      Spec.assertBool s changed "the sweep reports a change"
      Spec.assertEqWith s "deleted, not masked" (StoredEffects.playerEffects (GameState.stored swept)) []
      Spec.assertBool s (not (PlayerEffect.prohibitsCasting S.bob anySpellId VariableChoice.Announced swept)) "no longer prohibited"

-- The board is BOB's turn on purpose: the "only casting is stopped" ruling
-- names playing a land and activating an ability, and both are only
-- available to the active player or need his own permanents. alice casts
-- Silence at instant speed during his main phase, which is the card's real
-- use. Loaded fresh inside each case that needs it -- equivalent because
-- loading is deterministic and cached (batch-recipe.md).
silenceBoard :: Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState)
silenceBoard plains silence mountain prodigalSorcerer piker =
  let gs0 = Setup.emptyGame S.bothPlayers
      -- alice: two Plains, two Silences in hand.
      (_, gs1) = S.addPermanent plains S.alice gs0
      (_, gs2) = S.addPermanent plains S.alice gs1
      (silenceId, gs3) = S.addHandCard silence S.alice gs2
      (silence2Id, gs4) = S.addHandCard silence S.alice gs3
      -- bob: two Mountains, a Prodigal Sorcerer (a NON-mana activated
      -- ability), a Goblin Piker in hand to cast and a Mountain in hand to
      -- play.
      (_, gs5) = S.addPermanent mountain S.bob gs4
      (_, gs6) = S.addPermanent mountain S.bob gs5
      (_, gs7) = S.addPermanent prodigalSorcerer S.bob gs6
      (pikerId, gs8) = S.addHandCard piker S.bob gs7
      (landId, gs9) = S.addHandCard mountain S.bob gs8
   in ( silenceId,
        silence2Id,
        pikerId,
        landId,
        gs9
          { GameState.turn =
              (GameState.turn gs9)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.bob,
                  TurnRegisters.priority = Just S.bob
                }
          }
      )

-- alice casts Silence and it resolves.
silenceAfter :: (Stack.HasCallStack) => Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> Printing.Printing -> (ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId, GameState.GameState, GameState.GameState)
silenceAfter plains silence mountain prodigalSorcerer piker =
  let (silenceId, silence2Id, pikerId, landId, before) = silenceBoard plains silence mountain prodigalSorcerer piker
      resolveAll gs = S.runPure S.identityAnswer gs Engine.priorityLoop
      after :: GameState.GameState
      after = resolveAll (S.runPure S.identityAnswer before (S.cast S.alice silenceId))
   in (silenceId, silence2Id, pikerId, landId, before, after)

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.PlayerEffect" $ do
  adjustmentSpec s
  thaliaSpec s registry
  phyrexianDiscountSpec s registry
  snowDiscountSpec s registry
  monocoloredHybridDiscountSpec s registry
  reliquaryTowerSpec s registry
  theTenRingsSpec s registry
  storedSpec s registry
