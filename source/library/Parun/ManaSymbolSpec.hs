{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Parun.Engine.Mana over the symbols themselves (CR 107.4): snow, hybrid,
-- monocolored hybrid and Phyrexian mana, total cost, and choosing which mana to
-- spend. Split out of Parun.ManaSpec, which keeps the machinery.
module Parun.ManaSymbolSpec where

import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Cost as Cost
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Engine.Replay as Replay
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.ManaSourceSpec as ManaSourceSpec
import qualified Parun.ManaSpec as ManaSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter
import qualified Parun.Types.ManaNarrowing as ManaNarrowing
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PaymentSubject as PaymentSubject
import qualified Parun.Types.PhyrexianPayment as PhyrexianPayment
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.ProductionTag as ProductionTag
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Response as Response
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

ruinousPowersSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
ruinousPowersSpec s = Spec.describe s "The Ruinous Powers" $ do
  -- CR 609.4b's "as though it were mana of any color", which The Ruinous
  -- Powers grants on its exiled card: a colorless unit pays {U}, and a red one
  -- still cannot pay {C}, where ManaSpending.AnyType would let it.
  Spec.it s "CR 609.4b mana spent as though it were of any color pays {U} with {C} but not {C} with {R}" $ do
    let unitOf t = ManaUnit.MkManaUnit {ManaUnit.manaType = t, ManaUnit.tags = Set.empty, ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}
        costOf t = ManaCost.MkManaCost [ManaSymbol.OfType t]
        pool t = Mana.Type.MkMana [unitOf t]
        spentUnder spending demand supply = fmap fst (Mana.spend [] spending 0 (costOf demand) (pool supply))
    Spec.assertEqWith s "{C} pays {U} under any color" (spentUnder (ManaSpending.AnyColor ManaFilter.Any) (ManaType.Colored Color.Blue) ManaType.Colorless) (Just (Mana.Type.MkMana []))
    Spec.assertEqWith s "{R} does not pay {C} under any color" (spentUnder (ManaSpending.AnyColor ManaFilter.Any) ManaType.Colorless (ManaType.Colored Color.Red)) Nothing
    Spec.assertEqWith s "{R} pays {C} under any type" (spentUnder ManaSpending.AnyType ManaType.Colorless (ManaType.Colored Color.Red)) (Just (Mana.Type.MkMana []))
    Spec.assertEqWith s "{C} does not pay {U} as produced" (spentUnder ManaSpending.AsProduced (ManaType.Colored Color.Blue) ManaType.Colorless) Nothing

-- Icehide Golem's whole printed cost. Restated rather than read off the card,
-- as a literal cost keeps the assertions saying what they mean; Parun.CardsSpec pins it against
-- data/cards/icehide-golem.json.
snowCost :: ManaCost.ManaCost
snowCost = ManaCost.MkManaCost [ManaSymbol.Snow]

-- One red mana, produced by a basic snow source and by a basic nonsnow one.
-- These are what tapping a Snow-Covered Mountain and a Mountain really put in a
-- pool, which is itself one of the assertions below; the payment tests then
-- build a pool out of them directly, because `Mana.spend` is a pure function of
-- one.
snowRed :: ManaUnit.ManaUnit
snowRed = basicRed {ManaUnit.tags = Set.fromList [ProductionTag.Supertype Supertype.Basic, ProductionTag.Supertype Supertype.Snow, ProductionTag.CardType CardType.Land]}

basicRed :: ManaUnit.ManaUnit
basicRed =
  ManaUnit.MkManaUnit
    { ManaUnit.manaType = ManaType.Colored Color.Red,
      ManaUnit.tags = Set.fromList [ProductionTag.Supertype Supertype.Basic, ProductionTag.CardType CardType.Land],
      ManaUnit.retention = ManaRetention.Ordinary,
      ManaUnit.restrictions = Set.empty,
      ManaUnit.rider = Nothing,
      ManaUnit.spendTrigger = Nothing,
      ManaUnit.sourceChoices = Nothing,
      ManaUnit.sourceLastExiled = Nothing,
      ManaUnit.producer = Nothing,
      ManaUnit.undecided = False
    }

-- CR 107.4h: "When used in a cost, the snow mana symbol {S} represents a cost
-- that can be paid with one mana of any type produced by a snow source (see rule
-- 106.3). Effects that reduce the amount of generic mana you pay don't affect
-- {S} costs. ... Snow is neither a color nor a type of mana."
--
-- The gameplay cases are scenarios (data/scenarios/mana-symbol); this is the
-- unit call on `Mana.spend`.
snowSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
snowSpec s = Spec.describe s "Snow" $ do
  -- The assignment, not merely the count. Both units are red and only one is
  -- snow, so a payment that took the head of the pool would be right half the
  -- time -- hence both orders.
  Spec.it s "CR 107.4h payment spends the snow mana out of a mixed pool, whichever end it is at" $ do
    Spec.assertEqWith
      s
      "snow first"
      (Mana.spend [] ManaSpending.AsProduced 0 snowCost (Mana.Type.MkMana [snowRed, basicRed]))
      (Just (Mana.Type.MkMana [basicRed], 0))
    Spec.assertEqWith
      s
      "snow last"
      (Mana.spend [] ManaSpending.AsProduced 0 snowCost (Mana.Type.MkMana [basicRed, snowRed]))
      (Just (Mana.Type.MkMana [basicRed], 0))

-- One colorless mana carrying no production tag: what CR 106.11 turns an "add
-- {S}" into when the source is not snow, and the unit every assertion below
-- compares against.
plainColorless :: ManaUnit.ManaUnit
plainColorless = ManaUnit.MkManaUnit {ManaUnit.manaType = ManaType.Colorless, ManaUnit.tags = Set.singleton (ProductionTag.CardType CardType.Land), ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}

-- CR 106.11: "If an effect would add mana represented by one or more snow mana
-- symbols to a player's mana pool, that much colorless mana is added to that
-- player's mana pool."
--
-- A rewrite rule, and the two halves of the rewrite are separable. The AMOUNT
-- and the TYPE come from this rule -- one colorless mana per symbol. Whether
-- that mana is SNOW does not: CR 107.4h and CR 106.3 make that a fact about the
-- source, so it is exactly as true of an "add {S}" as of an "add {C}".
--
-- Synthetic Snow Symbol is deliberately a NONSNOW land (search of Scryfall on
-- 2026-08-06 with include_extras, for o:"add {S}", o:"adds {S}" and
-- oracle:"{S}" oracle:add, finds no printing that adds {S} at all, snow or
-- otherwise). Nonsnow is what makes these tests about CR 106.11 rather than
-- about snow sources: a snow printing would let productionTagsGiven, which
-- snowSpec already covers, carry the {S} assertions on its own.
snowSymbolSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
snowSymbolSpec s registry = Spec.describe s "SyntheticSnowSymbol" $ do
  -- The rewrite itself, read off the pool: two symbols, two mana, colorless, and
  -- untagged. The first three are CR 106.11 and each is a separate way to get it
  -- wrong; the fourth is CR 107.4h, and is here because the pool is the only
  -- place a tag stamped by mistake would show.
  Spec.it s "CR 106.11 tapping it adds two colorless mana, neither of them snow" $ do
    snowSymbol <- S.printingOf s registry "Synthetic Snow Symbol"
    let board = S.landsInPlay snowSymbol 1
        tapped = case Game.zoneMembers Zone.Battlefield S.alice board of
          [] -> []
          oid : _ -> ManaSpec.poolUnits (S.runPure S.identityAnswer board (S.tapForMana oid))
    Spec.assertEqWith s "two colorless mana, tagged land and not snow" tapped [plainColorless, plainColorless]

  -- CR 107.4h from the other side, and THE case this card exists for: the symbol
  -- that produced the mana says nothing about whether the mana is snow. The
  -- control inverts both halves at once -- a Snow-Covered Mountain is a snow
  -- source whose mana was never written {S}, and it is the one that pays. So the
  -- negative here cannot be passing merely because the board is short of mana:
  -- the same board casts a {2} spell (the Liquimetal Coating case below).
  Spec.it s "CR 107.4h {S}-produced mana from a nonsnow source does not pay {S}" $ do
    snowSymbol <- S.printingOf s registry "Synthetic Snow Symbol"
    snowMountain <- S.printingOf s registry "Snow-Covered Mountain"
    icehideGolem <- S.printingOf s registry "Icehide Golem"
    let board = S.landsInPlay snowSymbol 1
        (g, spellId) = S.handOne icehideGolem board
        control = S.landsInPlay snowMountain 1
        (cg, controlSpellId) = S.handOne icehideGolem control
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.Generic 2]) board) "it pays {2}"
    Spec.assertBool s (not (Mana.canPay Cost.manaActivations S.alice snowCost board)) "but it does not pay {S}"
    Spec.assertBool s (not (S.castable S.alice spellId g)) "so the Golem cannot be cast off it"
    Spec.assertBool s (S.castable S.alice controlSpellId cg) "though it can off a Snow-Covered Mountain"

  -- CR 106.11's "colorless", pinned where a colour would show: an {S} rewritten
  -- to a coloured mana would pay a coloured symbol, and this board pays none.
  Spec.it s "CR 106.11 the mana is colorless, so it pays no coloured symbol" $ do
    snowSymbol <- S.printingOf s registry "Synthetic Snow Symbol"
    let board = S.landsInPlay snowSymbol 1
        pays color = Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored color)]) board
    Spec.assertBool s (not (Foldable.any pays [Color.White, Color.Blue, Color.Black, Color.Red, Color.Green])) "no colour is payable"
    Spec.assertBool
      s
      (Mana.canPay Cost.manaActivations S.alice (ManaCost.MkManaCost [ManaSymbol.OfType ManaType.Colorless]) board)
      "but {C} is"

-- alice controls `n` copies of `first` and `m` copies of `second`, and nothing
-- else. Both are lands in every caller, but nothing here requires it.
mixedLands :: Printing.Printing -> Printing.Printing -> Int -> Int -> GameState.GameState
mixedLands first second n m =
  let base = S.landsInPlay first n
   in Foldable.foldl' (\g _ -> snd (S.addPermanent second S.alice g)) base [1 .. m]

redGreen :: ManaSymbol.ManaSymbol
redGreen = ManaSymbol.Hybrid (Hybrid.MkHybrid (ManaType.Colored Color.Red) (ManaType.Colored Color.Green))

redSymbol :: ManaSymbol.ManaSymbol
redSymbol = ManaSymbol.OfType (ManaType.Colored Color.Red)

-- CR 107.4e: "A hybrid symbol such as {W/U} can be paid with either white or blue
-- mana." Its example is exactly this shape: "{G/W}{G/W} can be paid by spending
-- {G}{G}, {G}{W}, or {W}{W}."
hybridSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
hybridSpec s registry = Spec.describe s "Hybrid" $ do
  Spec.it s "CR 107.4e one {R/G} is payable from either half, and from neither otherwise" $ do
    mountain <- S.printingOf s registry "Mountain"
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    let cost = ManaCost.MkManaCost [redGreen]
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice cost (S.landsInPlay mountain 1)) "a Mountain pays it"
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice cost (mixedLands mountain forest 0 1)) "a Forest pays it"
    Spec.assertBool s (not (Mana.canPay Cost.manaActivations S.alice cost (S.landsInPlay island 1))) "an Island does not"
    Spec.assertBool s (not (Mana.canPay Cost.manaActivations S.alice cost (S.landsInPlay mountain 0))) "and nothing does not"

greenMana, blueMana :: ManaType.ManaType
greenMana = ManaType.Colored Color.Green
blueMana = ManaType.Colored Color.Blue

-- The `announces` shape for CR 107.4e's COLOUR/COLOUR hybrid: answers
-- Prompt.AnnounceHybridHalf with `half` whenever it is on offer, and defers
-- everything else to S.identityAnswer.
announcesHalf :: ManaType.ManaType -> Prompt.Prompt r -> r
announcesHalf half p = case p of
  Prompt.AnnounceHybridHalf _ _ _ _ offers ->
    if Foldable.elem half (NonEmpty.toList offers) then half else NonEmpty.head offers
  _ -> S.identityAnswer p

-- Every colour/colour hybrid announcement the engine asked for, in the order it
-- asked -- CR 601.2b's "for each of those symbols" again.
halfAnnouncements :: [Response.Response] -> [ManaType.ManaType]
halfAnnouncements responses =
  let announcement r = case r of
        Response.AnnouncedHybridHalf half -> Just half
        _ -> Nothing
   in Maybe.mapMaybe announcement responses

twoOrRed :: ManaSymbol.ManaSymbol
twoOrRed = ManaSymbol.MonocoloredHybrid (ManaType.Colored Color.Red)

-- CR 107.4e's other half: "a monocolored hybrid symbol such as {2/B} can be paid
-- with either one black mana or two mana of any type."
--
-- Flame Javelin ({2/R}{2/R}{2/R}) throughout, because the symbol only becomes
-- interesting in bulk: one of them is barely distinguishable from {R}, three of
-- them span {R}{R}{R} to {6}.
monocoloredHybridSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
monocoloredHybridSpec s = Spec.describe s "MonocoloredHybrid" $ do
  -- What CR 118.13a's announcement leaves behind. Both halves are payable
  -- out of this pool and they leave DIFFERENT pools behind, so the choice
  -- is observable and `spend` makes it: it takes the fewest units. No gameplay
  -- road reaches it any more -- a cast, an activation, a CR 118.12 pay gate, a
  -- special action, a combat toll and a mana ability's own activation cost all
  -- settle every {2/X} through `announce` first -- so this calls `spend`
  -- directly, as a fence under the rule Mana.resolutions still states.
  Spec.it s "CR 601.2b with nothing announced, spend takes a {2/R}'s one-mana half" $
    let red = ManaUnit.MkManaUnit {ManaUnit.manaType = ManaType.Colored Color.Red, ManaUnit.tags = Set.empty, ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}
        colorless = ManaUnit.MkManaUnit {ManaUnit.manaType = ManaType.Colorless, ManaUnit.tags = Set.empty, ManaUnit.retention = ManaRetention.Ordinary, ManaUnit.restrictions = Set.empty, ManaUnit.rider = Nothing, ManaUnit.spendTrigger = Nothing, ManaUnit.sourceChoices = Nothing, ManaUnit.sourceLastExiled = Nothing, ManaUnit.producer = Nothing, ManaUnit.undecided = False}
     in Spec.assertEqWith
          s
          "the {R} is spent and both {C} remain -- the other half would spend both {C} and leave the {R}"
          (Mana.spend [] ManaSpending.AsProduced 0 (ManaCost.MkManaCost [twoOrRed]) (Mana.Type.MkMana [red, colorless, colorless]))
          (Just (Mana.Type.MkMana [colorless, colorless], 0))

-- Mutagenic Growth's printed cost. Restated rather than read off the card, for
-- as a literal cost keeps the assertions saying what they mean; CardSpec pins it against
-- data/cards/mutagenic-growth.json.
phyrexianCost :: ManaCost.ManaCost
phyrexianCost = ManaCost.MkManaCost [ManaSymbol.Phyrexian Color.Green]

-- Answers Prompt.AnnouncePhyrexianPayment with `way` whenever it is on offer,
-- and defers everything else to S.identityAnswer -- the prefersSource shape. The
-- "whenever it is on offer" is what makes the two elision cases below
-- discriminating: an interpreter asking for the life route on a board that does
-- not offer it must not get it.
announces :: PhyrexianPayment.PhyrexianPayment -> Prompt.Prompt r -> r
announces way p = case p of
  Prompt.AnnouncePhyrexianPayment _ _ _ _ offers ->
    if Foldable.elem way (NonEmpty.toList offers) then way else NonEmpty.head offers
  _ -> S.identityAnswer p

-- Every announcement the engine asked for, in the order it asked -- which is CR
-- 601.2b's "for each of those symbols", so the LENGTH is how many of a cost's
-- Phyrexian symbols were a real choice and how many were forced.
phyrexianAnnouncements :: [Response.Response] -> [PhyrexianPayment.PhyrexianPayment]
phyrexianAnnouncements responses =
  let announcement r = case r of
        Response.AnnouncedPhyrexianPayment way -> Just way
        _ -> Nothing
   in Maybe.mapMaybe announcement responses

-- Cast `oid` under `answer` and resolve what it put on the stack, returning the
-- transcript of everything the engine asked alongside the final state.
castAndResolve ::
  (Stack.HasCallStack) =>
  (forall r. Prompt.Prompt r -> r) ->
  GameState.GameState ->
  ObjectId.ObjectId ->
  ([Response.Response], GameState.GameState)
castAndResolve answer gs oid =
  let ((_, cast), asked) = Replay.record answer gs (S.cast S.alice oid)
   in (asked, snd (S.runPureWith answer cast Stack.resolveTop))

-- alice at `n` life and nothing else on the board.
aliceAt :: Integer -> GameState.GameState
aliceAt n = ManaSpec.atLife n (Setup.emptyGame S.bothPlayers)

-- CR 107.4f: "A Phyrexian mana symbol represents a cost that can be paid either
-- with one mana of its color or by paying 2 life."
--
-- Mutagenic Growth ({G/P}) throughout -- a plain pump, so every assertion below
-- is about the symbol and nothing else.
--
-- TWO PATHS, and which one a case takes decides who chooses. A case calling
-- Cost.payMana directly pays an UNANNOUNCED cost, where the least-life rule still
-- decides -- a fence under that rule rather than a gameplay road, no engine path
-- leaving a Phyrexian symbol unannounced; a case going through Cast.castSpell announces first, under CR
-- 118.13a, and the player decides. The scenarios in data/scenarios/mana-symbol
-- are the second path.
phyrexianSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
phyrexianSpec s registry = Spec.describe s "Phyrexian" $ do
  -- The mana route. The life assertion is what makes this discriminating:
  -- both routes are open here, and paying life as WELL as the mana, or
  -- INSTEAD of it, would each read as "paid" without it.
  --
  -- It also pins what Cost.payMana does with an UNANNOUNCED cost, which is
  -- what this and the four cases after it exercise: they call Cost.payMana
  -- directly, so no announcement has happened and the least-life
  -- rule still decides, which here means none. A cast goes through
  -- Cast.castSpell instead and asks -- see the scenarios in
  -- data/scenarios/mana-symbol.
  Spec.it s "CR 107.4f one {G/P} is paid with one green mana and no life" $ do
    forest <- S.printingOf s registry "Forest"
    let gs = S.landsInPlay forest 1
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice phyrexianCost gs) "canPay says yes"
    let (paid, after) = S.runPureWith S.identityAnswer gs (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice phyrexianCost)
    Spec.assertBool s paid "and it really is paid"
    Spec.assertEqWith s "the Forest is tapped" (S.tappedCount S.alice after) 1
    Spec.assertEqWith s "nothing left floating" (ManaSpec.poolSize S.alice after) 0
    Spec.assertEqWith s "life untouched" (S.lifeOf S.alice after) (Just 20)

  -- The life route, with a land on the battlefield that cannot help. The tap
  -- count is the discriminator: a payment path that tapped the Mountain
  -- first and then paid life would still leave alice at 18.
  Spec.it s "CR 107.4f one {G/P} is paid by 2 life when no green mana can be made" $ do
    mountain <- S.printingOf s registry "Mountain"
    let gs = S.landsInPlay mountain 1
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice phyrexianCost gs) "canPay says yes"
    let (paid, after) = S.runPureWith S.identityAnswer gs (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice phyrexianCost)
    Spec.assertBool s paid "and it really is paid"
    Spec.assertEqWith s "exactly 2 life" (S.lifeOf S.alice after) (Just 18)
    Spec.assertEqWith s "the Mountain is untouched" (S.tappedCount S.alice after) 0
    Spec.assertEqWith s "nothing left floating" (ManaSpec.poolSize S.alice after) 0

  -- CR 119.4: "the player may do so only if their life total is greater than
  -- or equal to the amount of the payment." Two is the boundary, and the
  -- payment that takes alice to exactly 0 is legal -- CR 704.5a's loss is a
  -- state-based action afterwards, not a bar on the payment.
  Spec.it s "CR 119.4 a {G/P} is payable at 2 life and unpayable at 1" $ do
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice phyrexianCost (aliceAt 2)) "2 life is enough"
    Spec.assertBool s (not (Mana.canPay Cost.manaActivations S.alice phyrexianCost (aliceAt 1))) "1 life is not"
    Spec.assertBool s (not (Mana.canPay Cost.manaActivations S.alice phyrexianCost (aliceAt 0))) "0 life is not"
    let (paid, after) = S.runPureWith S.identityAnswer (aliceAt 2) (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice phyrexianCost)
    Spec.assertBool s paid "paying at 2 really works"
    Spec.assertEqWith s "and takes her to 0" (S.lifeOf S.alice after) (Just 0)
    let (failed, unchanged) = S.runPureWith S.identityAnswer (aliceAt 1) (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice phyrexianCost)
    Spec.assertBool s (not failed) "at 1 the payment fails"
    Spec.assertEqWith s "and CR 601.2h leaves the life total alone" (S.lifeOf S.alice unchanged) (Just 1)

  -- Mana.resolutions' SORT, pinned -- the least-life rule has to hold across
  -- symbols and not merely within one, and the per-symbol product alone does
  -- not give that. CR 601.2b's nonhybrid equivalents of {2/R}{G/P} leave the
  -- product in the order 0, 2, 0, 2 life, so unsorted the first PAYABLE entry
  -- on this board is the 2-life one.
  --
  -- A lone Birds of Paradise and two Islands make all four orderings matter:
  -- {R}{G} is impossible (one Birds makes one mana), {R} plus 2 life works,
  -- {G} plus {2} works and costs nothing, and {2} plus 2 life works. The
  -- least is zero, and parun must find it.
  Spec.it s "CR 107.4f the least-life route is found across symbols, not only within one" $ do
    birds <- S.printingOf s registry "Birds of Paradise"
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    forest <- S.printingOf s registry "Forest"
    let cost = ManaCost.MkManaCost [twoOrRed, ManaSymbol.Phyrexian Color.Green]
    Spec.assertEqWith
      s
      "the {G} plus {2} route, costing no life"
      (Mana.lifeNeeded (PaymentSubject.ForNeither Nothing ManaNarrowing.none) Cost.manaActivations ManaSpending.AsProduced S.alice cost (mixedLands island birds 2 1))
      (Just 0)
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice cost (mixedLands island birds 2 1)) "and it is payable"
    -- The discriminator: the same cost and the same three permanents, but a
    -- Mountain in the Birds' place makes no green, so every surviving route
    -- costs 2 life and the answer really does depend on the board.
    Spec.assertEqWith
      s
      "with a Mountain instead, 2 life is the cheapest there is"
      (Mana.lifeNeeded (PaymentSubject.ForNeither Nothing ManaNarrowing.none) Cost.manaActivations ManaSpending.AsProduced S.alice cost (mixedLands island mountain 2 1))
      (Just 2)
    Spec.assertEqWith
      s
      "and a lone {G/P} off nothing at all is 2 as well"
      (Mana.lifeNeeded (PaymentSubject.ForNeither Nothing ManaNarrowing.none) Cost.manaActivations ManaSpending.AsProduced S.alice phyrexianCost (Setup.emptyGame S.bothPlayers))
      (Just 2)
    Spec.assertEqWith
      s
      "while a lone {G/P} with a Forest is 0"
      (Mana.lifeNeeded (PaymentSubject.ForNeither Nothing ManaNarrowing.none) Cost.manaActivations ManaSpending.AsProduced S.alice phyrexianCost (S.landsInPlay forest 1))
      (Just 0)

  -- The budget is recomputed as sources are tapped, not fixed when the
  -- payment starts, and a Birds of Paradise is what makes the difference
  -- observable: it COULD make green, so parun starts with a budget of zero
  -- life and taps it -- and when the player names blue instead, the mana way
  -- is gone and CR 107.4f's 2 life is all that is left. parun pays it rather
  -- than failing the payment, which is the same MORE PERMISSIVE posture
  -- Cost.payMana's haddock takes towards a mis-tapped colour. Reached only
  -- because this calls Cost.payMana directly, with nothing announced.
  Spec.it s "CR 107.4f a Birds tapped for blue still pays a {G/P}, out of life" $ do
    birds <- S.printingOf s registry "Birds of Paradise"
    let (_, gs) = S.addPermanent birds S.alice (Setup.emptyGame S.bothPlayers)
        (paidBlue, afterBlue) = S.runPureWith (ManaSpec.prefersColor Color.Blue) gs (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice phyrexianCost)
    Spec.assertBool s paidBlue "the cost is still paid"
    Spec.assertEqWith s "by 2 life" (S.lifeOf S.alice afterBlue) (Just 18)
    Spec.assertEqWith s "the Birds was tapped on the way" (S.tappedCount S.alice afterBlue) 1
    Spec.assertEqWith s "and its blue mana is still floating" (ManaSpec.poolSize S.alice afterBlue) 1
    -- The control: the same board and the same card, one different answer.
    let (paidGreen, afterGreen) = S.runPureWith (ManaSpec.prefersColor Color.Green) gs (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice phyrexianCost)
    Spec.assertBool s paidGreen "green pays it too"
    Spec.assertEqWith s "and costs no life at all" (S.lifeOf S.alice afterGreen) (Just 20)
    Spec.assertEqWith s "with nothing left floating" (ManaSpec.poolSize S.alice afterGreen) 0

-- The one Goblin Piker on the battlefield. The Piker is added before the spell is
-- cast and never moves, so this is a lookup and not a choice; a board with no
-- Piker would fail the assertion that reads it.
pikerOn :: GameState.GameState -> ObjectId.ObjectId
pikerOn gs =
  let isPiker oid = fmap Face.name (Game.faceOf oid gs) == Just (CardName.MkCardName $ Text.pack "Goblin Piker")
   in case filter isPiker (Set.toAscList (GameState.battlefield gs)) of
        oid : _ -> oid
        [] -> ObjectId.MkObjectId 0

-- Synthetic Phyrexian Toll ({G/P} Instant, "As an additional cost to cast this
-- spell, pay 2 life. Target creature gets +2/+2 until end of turn.") -- Mutagenic
-- Growth with CR 118.8's additional cost bolted on, and the card CR 118.3 was
-- waiting for.
--
-- Without K'rrik, Son of Yawgmoth (data/scenarios/krrik-son-of-yawgmoth),
-- CR 107.4f's Phyrexian symbol is the only MANA symbol that spends life, so it is
-- the only way one cost can demand life TWICE: once through the mana part and
-- once through a component. CR 118.3 measures the demand whole -- "a player can't
-- pay a cost without having the necessary resources to pay it fully" -- so the
-- question this card asks, and no other card in the pool can, is whether parun
-- adds the two before comparing them to a life total.
--
-- SYNTHETIC, since no printing pairs them on one card, and legitimate because
-- nothing in the CR keeps them apart: CR 118.8's additional cost and CR 107.4f's
-- symbol are independent, and the Defiler cycle already puts a 2-life additional
-- cost onto spells that may carry the symbol -- Defiler of Vigor onto Birthing
-- Pod ({3}{G/P}, a green permanent spell by CR 202.2d). What keeps that pairing
-- out of this spec is that the Defiler's cost is OPTIONAL (CR 118.8b) and its
-- reduction is conditional on having paid it, so the board would have to answer
-- a prompt before CR 118.3 was asked anything -- two questions where this spec
-- wants one.
--
-- The board is phyrexianSpec's throughout -- a Goblin Piker to target, and the
-- Toll in hand -- so the only thing that varies between these cases is alice's
-- life total and whether a Forest is out.
phyrexianTollSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
phyrexianTollSpec s registry = Spec.describe s "SyntheticPhyrexianToll" $ do
  -- THE case. With no green source the symbol costs 2 life and the additional
  -- cost costs 2 more, so CR 118.3's "fully" is 4 -- and 3 is not 4, however
  -- comfortably it covers each half on its own.
  --
  -- 4 life is the control, and it is what makes this about the SUM rather than
  -- about the board: one more life and the same card off the same empty
  -- battlefield casts. It is also CR 119.4's boundary, where the payment takes
  -- alice to exactly 0 -- legal, with CR 704.5a's loss a state-based action
  -- afterwards rather than a bar on the payment.
  Spec.it s "CR 118.3 a {G/P} beside an additional 2 life costs 4, so 3 life is not enough" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    toll <- S.printingOf s registry "Synthetic Phyrexian Toll"
    let inHandAt n =
          let (_, withPiker) = S.addPermanent piker S.alice (aliceAt n)
           in S.handOne toll withPiker
        castableAt n = let (g, tollId) = inHandAt n in S.castable S.alice tollId g
        castsAt n =
          let (g, tollId) = inHandAt n
           in Foldable.length (TurnRegisters.stack (GameState.turn (snd (Engine.runGamePure S.identityAnswer g (S.cast S.alice tollId)))))
    Spec.assertBool s (not (castableAt 3)) "at 3 life it is not castable, though either half alone would be payable"
    Spec.assertEqWith s "and it does not cast" (castsAt 3) 0
    Spec.assertBool s (castableAt 4) "at 4 life it is"
    Spec.assertEqWith s "and it does cast" (castsAt 4) 1

  -- The same sum reaching CR 601.2b's announcement. A Forest opens the mana
  -- route, so at 3 life the cast is legal -- but only that way, because the life
  -- route would still want 2 on top of the component's 2. The interpreter asks
  -- for the life route and must not be given it, exactly as the CR 119.4 floor
  -- case in phyrexianSpec does with a bare {G/P} at 1 life.
  Spec.it s "CR 601.2b at 3 life the additional cost closes the life route, and nothing is asked" $ do
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    toll <- S.printingOf s registry "Synthetic Phyrexian Toll"
    let (_, withPiker) = S.addPermanent piker S.alice (S.landsInPlay forest 1)
        (gs, tollId) = S.handOne toll (ManaSpec.atLife 3 withPiker)
    Spec.assertBool s (S.castable S.alice tollId gs) "castable, by the mana route alone"
    let (asked, resolved) = castAndResolve (announces PhyrexianPayment.PaysLife) gs tollId
    Spec.assertEqWith s "no choice existed, so none was asked" (phyrexianAnnouncements asked) []
    Spec.assertEqWith s "the Forest paid the symbol" (S.tappedCount S.alice resolved) 1
    Spec.assertEqWith s "so only the additional cost's 2 life was paid" (S.lifeOf S.alice resolved) (Just 1)
    Spec.assertEqWith s "the Toll resolved" (Foldable.length (TurnRegisters.stack (GameState.turn resolved))) 0
    Spec.assertEqWith s "and the Piker really was pumped" (Projection.powerOf (pikerOn resolved) resolved) (Just 4)

  -- The control for the case above, and the guard against a floor that simply
  -- refuses: two more life is enough for BOTH routes, so the choice comes back
  -- and the engine asks. Answering life leaves the Forest untapped, which is the
  -- discriminator -- a life total alone could be produced by paying life on TOP
  -- of the mana.
  Spec.it s "CR 118.13a at 5 life both routes are payable again, and the player is asked" $ do
    forest <- S.printingOf s registry "Forest"
    piker <- S.printingOf s registry "Goblin Piker"
    toll <- S.printingOf s registry "Synthetic Phyrexian Toll"
    let (_, withPiker) = S.addPermanent piker S.alice (S.landsInPlay forest 1)
        (gs, tollId) = S.handOne toll (ManaSpec.atLife 5 withPiker)
        (asked, resolved) = castAndResolve (announces PhyrexianPayment.PaysLife) gs tollId
    Spec.assertEqWith s "the engine asked rather than deciding" (phyrexianAnnouncements asked) [PhyrexianPayment.PaysLife]
    Spec.assertEqWith s "the Forest is untapped" (S.tappedCount S.alice resolved) 0
    Spec.assertEqWith s "and 4 life paid the whole cost" (S.lifeOf S.alice resolved) (Just 1)
    Spec.assertEqWith s "the Toll resolved" (Foldable.length (TurnRegisters.stack (GameState.turn resolved))) 0

-- Answers BOTH of a hybrid Phyrexian symbol's announcements -- `way` for
-- Prompt.AnnouncePhyrexianPayment and `half` for Prompt.AnnounceHybridHalf --
-- whenever each is on offer, deferring everything else to S.identityAnswer.
-- `announces` and `announcesHalf` composed, and the "whenever it is on offer"
-- half of each is what makes the elision cases above discriminating.
announcesBoth :: PhyrexianPayment.PhyrexianPayment -> ManaType.ManaType -> Prompt.Prompt r -> r
announcesBoth way half p = case p of
  Prompt.AnnouncePhyrexianPayment {} -> announces way p
  Prompt.AnnounceHybridHalf {} -> announcesHalf half p
  _ -> S.identityAnswer p

-- Synthetic Hybrid Phyrexian Sigil ({G/U/P} Instant, "Target creature gets +1/+1
-- until end of turn") -- a card whose WHOLE mana cost is one hybrid Phyrexian
-- symbol, which no printing is.
--
-- SYNTHETIC because the rule is otherwise unobservable, not because no card
-- prints the symbol. All four printings are compleated planeswalkers and every
-- one of them prints BOTH of its symbol's colours elsewhere in the same cost
-- ({2}{G}{G/U/P}{U}, {1}{G}{G/W/P}{W}, {2}{R}{R/G/P}{G}, {1}{R}{R/W/P}{W}), so
-- CR 202.2d's clause about the SYMBOL cannot be told apart from the printed
-- coloured symbols beside it -- Tamiyo is green and blue either way. The same
-- goes for CR 202.3g's contribution of 1, which on a five-symbol cost is one
-- fifth of the answer. Mutagenic Growth plays exactly this role for the
-- monocoloured symbol one group up.
--
-- It also makes the half a BOARD fact rather than a transcript one: a Gyre
-- Engineer's "{T}: Add {G}{U}" oversupplies the cost, and which of the two
-- floats afterwards is which half was announced.
sigilSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
sigilSpec s registry = Spec.describe s "SyntheticHybridPhyrexianSigil" $ do
  Spec.it s "CR 107.4f/202.2d a hybrid Phyrexian symbol makes its object BOTH colours" $ do
    sigil <- S.printingOf s registry "Synthetic Hybrid Phyrexian Sigil"
    let (oid, gs) = S.addPermanent sigil S.alice (Setup.emptyGame S.bothPlayers)
    Spec.assertEqWith
      s
      "green AND blue, from the one symbol"
      (Projection.colorsOf oid gs)
      (Set.fromList [Color.Green, Color.Blue])
    Spec.assertEqWith s "CR 202.3g: one symbol, mana value 1" (Foldable.sum (fmap Quantity.manaValueOf (Game.manaCostFacesOf oid gs))) 1

  -- The half, at board level. Gyre Engineer ("{T}: Add {G}{U}") is the
  -- oversupply the Slippery Bogle case one group up uses for CR 107.4e's
  -- hybrid: one activation puts BOTH halves in the pool, the Sigil spends one,
  -- and WHICH ONE FLOATS is the announcement. An assertion that could not
  -- differ on Tamiyo's board, where every route taps all five lands.
  Spec.it s "CR 601.2b whichever half of {G/U/P} is announced, the OTHER floats" $ do
    gyreEngineer <- S.printingOf s registry "Gyre Engineer"
    piker <- S.printingOf s registry "Goblin Piker"
    sigil <- S.printingOf s registry "Synthetic Hybrid Phyrexian Sigil"
    let (_, withEngineer) = S.addPermanent gyreEngineer S.alice (Setup.emptyGame S.bothPlayers)
        (_, withPiker) = S.addPermanent piker S.alice withEngineer
        (gs, sigilId) = S.handOne sigil withPiker
        castWith half = castAndResolve (announcesBoth PhyrexianPayment.PaysMana half) gs sigilId
        (askedGreen, afterGreen) = castWith greenMana
        (askedBlue, afterBlue) = castWith blueMana
    Spec.assertEqWith s "green paid, so BLUE floats" (ManaSpec.poolTypes S.alice afterGreen) [blueMana]
    Spec.assertEqWith s "blue paid, so GREEN floats" (ManaSpec.poolTypes S.alice afterBlue) [greenMana]
    Spec.assertEqWith s "and both halves were really asked" (halfAnnouncements askedGreen, halfAnnouncements askedBlue) ([greenMana], [blueMana])
    Spec.assertEqWith s "neither cost life" (S.lifeOf S.alice afterGreen, S.lifeOf S.alice afterBlue) (Just 20, Just 20)

  -- Parun.Engine.Mana.waysOf's three rows, read directly off an UNANNOUNCED
  -- cost -- no gameplay road leaves one unannounced, so this is the only
  -- reading that asks this function what the symbol
  -- costs rather than what CR 601.2b left behind. The Phyrexian group's
  -- least-life case one group up is the same reading for the monocoloured
  -- symbol.
  --
  -- Three boards, and the answers differ on all three: either component colour
  -- pays it for nothing, and with neither in play CR 107.4f's 2 life is what is
  -- left.
  Spec.it s "CR 107.4f an unannounced {G/U/P} costs no life off EITHER colour, and 2 off neither" $ do
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    let lifeOff = Mana.lifeNeeded (PaymentSubject.ForNeither Nothing ManaNarrowing.none) Cost.manaActivations ManaSpending.AsProduced S.alice hybridPhyrexianCost
    Spec.assertEqWith s "a Forest pays the green half" (lifeOff (S.landsInPlay forest 1)) (Just 0)
    Spec.assertEqWith s "an Island pays the blue half" (lifeOff (S.landsInPlay island 1)) (Just 0)
    Spec.assertEqWith s "a Mountain pays neither, so 2 life" (lifeOff (S.landsInPlay mountain 1)) (Just 2)
    Spec.assertEqWith s "and off an empty board it is 2 as well" (lifeOff (Setup.emptyGame S.bothPlayers)) (Just 2)
    Spec.assertBool s (Mana.canPay Cost.manaActivations S.alice hybridPhyrexianCost (S.landsInPlay mountain 1)) "and the life route is payable at 20"

  -- CR 107.4f's third way, and the whole cost is it: no land at all, so the
  -- mana route is unpayable, nothing is asked, and 2 life casts the spell.
  Spec.it s "CR 107.4f off no land at all, 2 life pays the whole cost" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    sigil <- S.printingOf s registry "Synthetic Hybrid Phyrexian Sigil"
    let (_, withPiker) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        (gs, sigilId) = S.handOne sigil withPiker
        (asked, resolved) = castAndResolve (announcesBoth PhyrexianPayment.PaysMana greenMana) gs sigilId
    Spec.assertEqWith s "CR 107.4f: 2 life" (S.lifeOf S.alice resolved) (Just 18)
    Spec.assertEqWith s "no mana route existed, so nothing was asked" (phyrexianAnnouncements asked) []
    Spec.assertEqWith s "nor about a half" (halfAnnouncements asked) []
    Spec.assertEqWith s "and the Sigil resolved" (Foldable.length (TurnRegisters.stack (GameState.turn resolved))) 0

-- The Sigil's printed cost, restated rather than read off the card -- the
-- phyrexianCost posture, and Parun.CardSpec pins it against
-- data/cards/synthetic-hybrid-phyrexian-sigil.json.
hybridPhyrexianCost :: ManaCost.ManaCost
hybridPhyrexianCost = ManaCost.MkManaCost [ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian Color.Green Color.Blue)]

-- CR 601.2h: "The player pays the total cost." Which mana leaves their pool is
-- part of that payment, and CR 107.4b makes a generic symbol one of the same
-- choices, since any type pays it.
--
-- Two units a rule can tell apart are what makes the choice observable at all.
-- The board has both axes: a Snow-Covered Mountain and a Mountain each add one
-- red mana and CR 107.4h reads the difference, while CR 106.4's retention --
-- Shizuko, Caller of Autumn's -- separates two green.
spendChoiceSpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spendChoiceSpec s = Spec.describe s "Choosing which mana to spend" $ do
  -- The other axis, same shape: CR 106.4's retention rides one unit, so the
  -- mana the payer spares is the mana CR 500.5's sweep does or does not take.
  Spec.it s "CR 601.2h paying {G} out of a retained and an ordinary green spends the one the payer names" $ do
    let floated = seededPool [ManaSourceSpec.retainedGreen, ManaSourceSpec.plainGreen]
        spends :: ManaUnit.ManaUnit -> (forall r. Prompt.Prompt r -> r)
        spends unit p = case p of
          Prompt.ChooseManaToSpend {} -> unit
          _ -> S.identityAnswer p
        payGreen unit = S.runPureWith (spends unit) floated (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice greenOnly)
        thenGreen gs = fst (S.runPureWith S.identityAnswer (Mana.emptiedManaPools Map.empty gs) (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice greenOnly))
        (sparedPaid, spared) = payGreen ManaSourceSpec.plainGreen
        (spentPaid, spent) = payGreen ManaSourceSpec.retainedGreen
    Spec.assertBool s (thenGreen spared) "sparing the retained green, a second {G} is paid after the pool empties"
    Spec.assertBool s (not (thenGreen spent)) "spending it, nothing survives to pay the second"
    Spec.assertBool s (sparedPaid && spentPaid) "both boards paid the first {G}"
    Spec.assertEqWith s "and the pools say which unit went" (ManaSourceSpec.poolOf S.alice spared, ManaSourceSpec.poolOf S.alice spent) ([ManaSourceSpec.retainedGreen], [ManaSourceSpec.plainGreen])

  -- The elision, and the reason it is sound: ManaUnit derives Eq, and two units
  -- that are equal are the same thing. Nothing the game can ask distinguishes
  -- them, so asking would be noise.
  Spec.it s "CR 601.2h two equal units raise no question" $ do
    Spec.assertEqWith s "paid, and asked nothing" (payCounting [basicRed, basicRed] redOnly) (True, 0)

  -- The elision that carries the predicate. These two units ARE distinguishable
  -- -- one is snow -- but {2} spends both whichever order they go in, so every
  -- way of paying leaves the same pool and there is no observable choice. A
  -- predicate written over the units rather than over the OUTCOMES would ask
  -- here.
  Spec.it s "CR 107.4b {2} spends the whole pool however it is paid, so nothing is asked" $ do
    Spec.assertEqWith s "paid, and asked nothing" (payCounting [snowRed, basicRed] (ManaCost.MkManaCost [ManaSymbol.Generic 2])) (True, 0)

  -- And the choice IS asked once the same pool has one unit to spare, which is
  -- what says the case above turns on the outcome rather than on the cost's
  -- shape.
  Spec.it s "CR 107.4b paying {1} out of the same two units asks which" $ do
    Spec.assertEqWith s "paid, and asked once" (payCounting [snowRed, basicRed] (ManaCost.MkManaCost [ManaSymbol.Generic 1])) (True, 1)

  -- FILTERED, NOT TRUSTED, Cost.chooseSource's posture: an answer naming a unit
  -- that was not offered must not spend one. The payment still happens, out of
  -- the first offered unit.
  Spec.it s "CR 601.2h an answer outside the offered set does not spend it" $ do
    let liar :: Prompt.Prompt r -> r
        liar p = case p of
          Prompt.ChooseManaToSpend {} -> ManaSourceSpec.plainGreen
          _ -> S.identityAnswer p
        (paid, after) = S.runPureWith liar (seededPool [snowRed, basicRed]) (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice (ManaCost.MkManaCost [ManaSymbol.Generic 1]))
    Spec.assertBool s paid "the {1} is paid"
    Spec.assertEqWith s "out of an offered unit, and the green was never in the pool" (ManaSourceSpec.poolOf S.alice after) [basicRed]

-- A pool and nothing else: no permanent anywhere, so CR 601.2g's window has no
-- source to offer and the only question a payment asks is which mana to spend.
seededPool :: [ManaUnit.ManaUnit] -> GameState.GameState
seededPool units = Mana.addMana S.alice units (Setup.emptyGame S.bothPlayers)

-- Pay `cost` out of `units`, counting the questions asked about which mana goes.
payCounting :: [ManaUnit.ManaUnit] -> ManaCost.ManaCost -> (Bool, Int)
payCounting units cost =
  let answerer :: Prompt.Prompt r -> State.State Int r
      answerer p = case p of
        Prompt.ChooseManaToSpend _ _ candidates -> do
          State.modify' (+ 1)
          pure (NonEmpty.head candidates)
        _ -> pure (S.identityAnswer p)
   in case State.runState (Engine.runGame answerer (seededPool units) (Cost.payMana S.manaPerformer (PaymentSubject.ForNeither Nothing ManaNarrowing.none) ManaSpending.AsProduced S.alice cost)) 0 of
        ((paid, _), asked) -> (paid, asked)

-- {R} and {G} on their own, the one-symbol costs the pairs above pay.
redOnly :: ManaCost.ManaCost
redOnly = ManaCost.MkManaCost [redSymbol]

greenOnly :: ManaCost.ManaCost
greenOnly = ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Green)]

-- CR 107.4h's third sentence conjoined with CR 202.2: a card may ask not only
-- whether snow mana was spent but what COLOR it was. That is one question about
-- ONE unit -- snow-produced AND of a color the spell is -- so the record the arm
-- above reads is keyed by tag with the colors beside it
-- (Parun.Engine.Filter.View.manaSpentTagColors), and
-- Quantity.TagWasSpentOfOwnColor is the atom. Two tests of the tag and the color
-- separately are a different and wider question: a colorless snow mana beside a
-- green nonsnow one passes both and this clause neither.
--
-- Boreal Outrider: "Whenever you cast a creature spell, if {S} of any of that
-- spell's colors was spent to cast it, that creature enters with an additional
-- +1/+1 counter on it." The clause is an intervening "if" (CR 603.4) aimed by
-- Quantity.AgainstSlot at Binding.castSpell, since it asks about the spell that
-- triggered the ability and not about the Outrider. The effect is a floating
-- CR 614.1c row naming that spell by the same slot, which finds the permanent
-- the spell becomes because Parun.Engine.Event.Carry.carryOver re-keys it as the
-- spell resolves (CR 614.1, 614.12, 608.3a).
--
-- FOUR boards, differing in nothing but which of the two lands paying the spell
-- is snow. Green snow mana pays a green spell's {G} on the first; RED snow mana
-- pays the same spell's generic on the second, which satisfies TagWasSpent Snow
-- and this clause not at all; neither land is snow on the third; both are on the
-- fourth. Same seats, same Outrider, same spell, two mana spent every time.
borealOutriderSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
borealOutriderSpec s registry = Spec.describe s "BorealOutrider" $ do
  -- The behavioural assertions first, and each can differ: an implementation that
  -- never reads the colors leaves the first Honor Guard a 3/1, one that reads
  -- only the tag makes the second a 4/2, and one whose row cannot find the
  -- permanent the spell became leaves the first a 3/1 too.
  Spec.it s "CR 202.2 / 614.12 whole card: the creature enters with the counter only when the snow mana was one of its own colors" $ do
    matchingBoard <- outriderBoard s registry "Snow-Covered Forest" "Mountain"
    offColorBoard <- outriderBoard s registry "Forest" "Snow-Covered Mountain"
    noSnowBoard <- outriderBoard s registry "Forest" "Mountain"
    Spec.assertEqWith s "green snow mana paid the green spell's {G}, so the 3/1 Honor Guard enters with a counter" (S.powerToughnessOf (honorGuardOn matchingBoard) matchingBoard) (Just (4, 2))
    Spec.assertEqWith s "red snow mana paid the same spell's generic, which is no color of it, so the Honor Guard enters without one" (S.powerToughnessOf (honorGuardOn offColorBoard) offColorBoard) (Just (3, 1))
    Spec.assertEqWith s "and with no snow mana spent at all it enters without one too" (S.powerToughnessOf (honorGuardOn noSnowBoard) noSnowBoard) (Just (3, 1))
    -- The fourth board spends TWO snow mana of two colors, one of them the
    -- spell's, which is what makes the record's per-tag color set a UNION rather
    -- than whichever unit was recorded first.
    bothSnowBoard <- outriderBoard s registry "Snow-Covered Forest" "Snow-Covered Mountain"
    Spec.assertEqWith s "and one snow mana of the spell's color beside one of another color still fires it" (S.powerToughnessOf (honorGuardOn bothSnowBoard) bothSnowBoard) (Just (4, 2))
    -- The supporting check, insensitive to the clause by construction: the spell
    -- resolves on all four boards whatever the "if" said, so this cannot be what
    -- the assertions above are reading.
    Spec.assertEqWith s "and every spell resolved" (fmap (S.countOnBattlefieldByName (CardName.MkCardName $ Text.pack "Tomakul Honor Guard") S.alice) [matchingBoard, offColorBoard, noSnowBoard, bothSnowBoard]) [1, 1, 1, 1]

-- Alice casts Tomakul Honor Guard, a green 3/1 costing {1}{G}, off exactly two
-- lands while her Boreal Outrider watches. `greenLand` pays the {G} and
-- `genericLand` the {1}; those two names decide NOTHING else about the board.
--
-- The cast trigger goes on the stack above the spell that fired it (CR 603.3)
-- and so resolves first (CR 608.1), which is the order the two resolveTops run
-- in.
outriderBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> String -> String -> m GameState.GameState
outriderBoard s registry greenLand genericLand = do
  green <- S.printingOf s registry greenLand
  other <- S.printingOf s registry genericLand
  outrider <- S.printingOf s registry "Boreal Outrider"
  entrant <- S.printingOf s registry "Tomakul Honor Guard"
  let (_, board) = S.addPermanent outrider S.alice (S.landsFor other S.alice 1 (S.landsInPlay green 1))
      (gs, spellId) = S.handOne entrant board
  pure (S.runPure S.identityAnswer gs (S.cast S.alice spellId *> Engine.placePendingTriggers *> Stack.resolveTop *> Stack.resolveTop))

-- Alice's Tomakul Honor Guard on the battlefield, or a placeholder id that reads
-- as nothing -- `bergStriderOn` above's posture, so a board where the spell never
-- resolved answers empty rather than throwing. The PERMANENT and not the spell,
-- which is CR 400.7d's exception the way Berg Strider needs it.
honorGuardOn :: GameState.GameState -> ObjectId.ObjectId
honorGuardOn gs =
  let isGuard oid = fmap Face.name (Game.faceOf oid gs) == Just (CardName.MkCardName $ Text.pack "Tomakul Honor Guard")
   in case filter isGuard (Set.toAscList (GameState.battlefield gs)) of
        oid : _ -> oid
        [] -> ObjectId.MkObjectId 0

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Mana" $ do
  hybridSpec s registry
  monocoloredHybridSpec s
  phyrexianSpec s registry
  phyrexianTollSpec s registry
  sigilSpec s registry
  snowSpec s
  snowSymbolSpec s registry
  ruinousPowersSpec s
  spendChoiceSpec s
  borealOutriderSpec s registry
