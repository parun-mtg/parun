{-# LANGUAGE Safe #-}

-- Instructions to players, and of damage and life (Parun.Types.Effect), as the
-- predicates Oracle text words them with (CR 608.2c).
module Parun.Oracle.Effect.Player where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Cost as Cost
import qualified Parun.Oracle.Filter as Filter
import qualified Parun.Oracle.Predicate as Predicate
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ColorSpread as ColorSpread
import qualified Parun.Types.CountedDiscard as CountedDiscard
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamagePart as DamagePart
import qualified Parun.Types.DealDamage as DealDamage
import qualified Parun.Types.Discard as Discard
import qualified Parun.Types.Draw as Draw
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.FlipCoin as FlipCoin
import qualified Parun.Types.HiddenZone as HiddenZone
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.LifeLoss as LifeLoss
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.ManaAddition as ManaAddition
import qualified Parun.Types.ManaProduction as ManaProduction
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerQuantity as PlayerQuantity
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerSacrifices as PlayerSacrifices
import qualified Parun.Types.PlayersWho as PlayersWho
import qualified Parun.Types.PreventNextDamage as PreventNextDamage
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RandomCard as RandomCard
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.SkipWindow as SkipWindow
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TheseDiscard as TheseDiscard
import qualified Parun.Types.TurnKind as TurnKind
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Zone as Zone

-- | "[Player] draws [cards]" (CR 121.1). Any other draw is not spelled out
-- here.
drew :: Target.Context -> Draw.Draw -> [Predicate.Predicate]
drew context d
  | Maybe.isNothing (Draw.slot d),
    Maybe.isNothing (Draw.counted d),
    Maybe.isNothing (Draw.among d) = do
      a <- Target.amounts context (Draw.quantity d)
      count <- case Target.reading a of
        Target.Stated q -> Target.cards q
        -- Free for a count: "a card for each" (Theft of Dreams) or "cards
        -- equal to the number of" (Dream Salvage).
        Target.ForEach n each' -> fmap (<> Text.pack " for each " <> each') (Target.cards (Quantity.Literal n))
        Target.EqualTo equal -> [Text.pack "cards equal to " <> equal]
      Predicate.naming (Target.names a) (Predicate.imperative context (Draw.player d) (Text.pack "draw " <> count) (Text.pack "draws " <> count))
  | otherwise = []

-- | "[Player] skips their next combat phase" (CR 614.10): one skip of a
-- combat phase, a draw step (Fatigue) or a turn, waiting for the next (CR
-- 614.10a). Free for you:
-- "Skip your next turn." (Magosi, the Waterveil) or "You skip your next
-- turn." (Meditate). Any other skip is not spelled out here.
skipped :: Target.Context -> SkipPhase.SkipPhase -> [Predicate.Predicate]
skipped context s
  | SkipPhase.uses s == Uses.Once,
    SkipPhase.duration s == Duration.Indefinite,
    SkipPhase.count s == SkipPhase.defaultCount = do
      window <- case SkipPhase.selector s of
        SkipWindow.PartOfTurn PhaseSelector.CombatPhase -> [Text.pack "combat phase"]
        SkipWindow.PartOfTurn (PhaseSelector.Step (Phase.Beginning BeginningStep.DrawStep)) -> [Text.pack "draw step"]
        SkipWindow.WholeTurn TurnKind.AnyTurn -> [Text.pack "turn"]
        _ -> []
      (who, person) <- Target.player context (SkipPhase.player s)
      case person of
        Target.Second -> fmap (Predicate.MkPredicate (Just who) (Text.pack "skip your next " <> window) [] [] Nothing) [True, False]
        Target.Third -> [Predicate.MkPredicate (Just who) (Text.pack "skips their next " <> window) [] [] Nothing False]
        Target.ThirdPlural -> [Predicate.MkPredicate (Just who) (Text.pack "skip their next " <> window) [] [] Nothing False]
  | otherwise = []

-- | "[Player] gains [life]" (CR 119.3).
gained :: Target.Context -> PlayerQuantity.PlayerQuantity -> [Predicate.Predicate]
gained context g = do
  a <- Target.amounts context (PlayerQuantity.quantity g)
  n <- life a
  Predicate.naming (Target.names a) (Predicate.declarative context (PlayerQuantity.player g) (Text.pack "gain " <> n) (Text.pack "gains " <> n))

-- | "Flip a coin" (CR 705.1): one coin, whose outcome a later clause reads
-- (Parun.Oracle.Effect.condition).
flipped :: Target.Context -> FlipCoin.FlipCoin -> [Predicate.Predicate]
flipped context f
  | FlipCoin.count f == FlipCoin.defaultCount,
    Maybe.isNothing (FlipCoin.misses f),
    Maybe.isNothing (FlipCoin.each f) =
      Predicate.imperative context (FlipCoin.flipper f) (Text.pack "flip a coin") (Text.pack "flips a coin")
  | otherwise = []

-- | "Roll the planar die" (CR 901.9).
rolledPlanarDie :: Target.Context -> [Predicate.Predicate]
rolledPlanarDie context = Predicate.imperative context (PlayerRef.Relative PlayerRelation.You) (Text.pack "roll the planar die") (Text.pack "rolls the planar die")

-- | "Abandon this scheme" (CR 701.33): the scheme's controller, the
-- archenemy, abandons the source.
abandoned :: Target.Context -> [Predicate.Predicate]
abandoned context = Predicate.imperative context (PlayerRef.Relative PlayerRelation.You) (Text.pack "abandon this scheme") (Text.pack "abandons this scheme")

-- | "[Player] loses the game" (CR 104.3e).
lostGame :: Target.Context -> PlayerRef.PlayerRef -> [Predicate.Predicate]
lostGame context who = Predicate.declarative context who (Text.pack "lose the game") (Text.pack "loses the game")

-- | "[Player] loses [life]" (CR 119.3), by an effect and untallied.
lost :: Target.Context -> LifeLoss.LifeLoss -> [Predicate.Predicate]
lost context l
  | LifeLoss.cause l == LifeLossCause.ByEffect,
    Maybe.isNothing (LifeLoss.tally l) = do
      a <- Target.amounts context (LifeLoss.quantity l)
      n <- life a
      Predicate.naming (Target.names a) (Predicate.declarative context (LifeLoss.player l) (Text.pack "lose " <> n) (Text.pack "loses " <> n))
  | otherwise = []

-- | "Add [mana]" (CR 106.1): your ordinary mana, unrestricted.
addedMana :: Target.Context -> ManaAddition.ManaAddition -> [Predicate.Predicate]
addedMana context a
  | ManaAddition.player a == PlayerRef.Relative PlayerRelation.You,
    ManaAddition.retention a == ManaRetention.Ordinary,
    Maybe.isNothing (ManaAddition.rider a),
    Maybe.isNothing (ManaAddition.whenSpent a) = do
      spent <- maybe [[]] (restricted context) (ManaAddition.restriction a)
      amount' <- Target.amounts context (ManaAddition.count a)
      (symbols, phrase) <- case Target.reading amount' of
        Target.Stated q -> added (ManaAddition.production a) q
        -- Mana for each object counted stands alone: "Add {B} for each
        -- Swamp you control." (Cabal Coffers).
        Target.ForEach n each' -> do
          -- Not a spread: "for each" gives every unit one choice, so a
          -- choice per unit reads "where X is" below.
          Monad.guard (ManaAddition.production a /= ManaProduction.AnyColor ColorSpread.AnyCombination)
          (_, phrase) <- added (ManaAddition.production a) (Quantity.Literal n)
          [(Predicate.Described, phrase <> Text.pack " for each " <> each')]
        -- One colour for every unit: "Add X mana of any one color, where X
        -- is ..." (Deathbloom Ritualist, CR 105.4).
        Target.EqualTo equal
          | ManaAddition.production a == ManaProduction.AnyColor ColorSpread.OneColor ->
              [(Predicate.Described, Text.pack "X mana of any one color, where X is " <> equal)]
          -- A choice per unit: "Add X mana in any combination of colors,
          -- where X is ..." (Axebane Guardian, CR 105.4).
          | ManaAddition.production a == ManaProduction.AnyColor ColorSpread.AnyCombination ->
              [(Predicate.Described, Text.pack "X mana in any combination of colors, where X is " <> equal)]
          | otherwise -> []
      -- Three or more symbols of mana restricted, whose wordings multiply
      -- past what the checks can read, are not spelled out here.
      Monad.guard (Foldable.null spent || not (Text.isPrefixOf (Text.pack "{") phrase && Text.length phrase > 6))
      let chosenFirst = case Target.reading amount' of
            Target.EqualTo equal
              | ManaAddition.production a == ManaProduction.AnyColor ColorSpread.OneColor ->
                  [Text.pack "choose a color. Add an amount of mana of that color equal to " <> equal]
            _ -> []
      fmap (\verb -> Predicate.MkPredicate Nothing verb spent (Target.names amount') (Just symbols) False) ((Text.pack "add " <> phrase) : chosenFirst)
  | otherwise = []

-- | The sentence after the mana it restricts (CR 106.6): "Spend this mana
-- only to cast artifact spells or activate abilities of artifacts" (Vedalken
-- Engineer), of the payments of casting a spell and activating an ability
-- alone, each alternative one wording Oracle text uses (a spell or spells,
-- "an ability of an artifact source", "or to activate"). A restriction to
-- more than one kind of spell is not spelled out here.
restricted :: Target.Context -> ManaRestriction.ManaRestriction -> [[Text.Text]]
restricted context r
  | r {ManaRestriction.casts = Nothing, ManaRestriction.activations = Nothing} /= ManaRestriction.none = []
  | otherwise = do
      let plain g = case g of
            Filter.Type.Or _ -> False
            Filter.Type.And gs -> Foldable.all plain gs
            _ -> True
          spell = Filter.noun (Text.pack "spell") (Just (Text.pack "spells"))
          origin = Filter.noun (Text.pack "source") (Just (Text.pack "sources"))
          battlefield = Filter.Type.IsInZone Zone.Battlefield
          conjuncts g = case g of
            Filter.Type.And gs -> gs
            _ -> [g]
          -- The wordings of one restriction, paired so that they add rather
          -- than multiply: each is (cast, activate).
          casts f = do
            Monad.guard (plain f)
            p <- Filter.phrase f (Target.keyword context)
            one <- Filter.describe Filter.Singular Target.permanent (Filter.merge p spell)
            many <- Filter.describe Filter.Plural Target.permanent (Filter.merge p spell)
            pure (many, Prose.article one <> Text.pack " " <> one)
          -- "Activate an ability of an Elemental" (Primal Beyond).
          alone f = do
            p <- Filter.phrase (Filter.Type.And (filter (/= battlefield) (conjuncts f))) (Target.keyword context)
            one <- Filter.describe Filter.Singular Target.permanent p
            pure (Text.pack "activate an ability of " <> Prose.article one <> Text.pack " " <> one)
          activates f = do
            Monad.guard (plain f)
            case filter (/= battlefield) (conjuncts f) of
              [] -> pure (Text.pack "activate abilities", Text.pack "activate an ability", Text.pack "activate abilities", Text.pack "activate an ability")
              more -> do
                p <- Filter.phrase (Filter.Type.And more) (Target.keyword context)
                many <- Filter.describe Filter.Plural Target.permanent p
                one <- Filter.describe Filter.Singular Target.permanent p
                source <- Filter.describe Filter.Singular Target.permanent (Filter.merge p origin)
                sources <- Filter.describe Filter.Plural Target.permanent (Filter.merge p origin)
                pure (Text.pack "activate abilities of " <> many, Text.pack "activate an ability of " <> Prose.article source <> Text.pack " " <> source, Text.pack "activate abilities of " <> sources, Text.pack "activate an ability of " <> Prose.article one <> Text.pack " " <> one)
          only :: [Text.Text] -> [[Text.Text]]
          only = fmap (\purpose -> [Text.pack "Spend this mana only to " <> purpose <> Text.pack "."])
      case (ManaRestriction.casts r, ManaRestriction.activations r) of
        (Just c, Nothing) -> do
          (many, single) <- casts c
          only (fmap (Text.pack "cast " <>) [many, single])
        (Nothing, Just a) -> do
          (many, single, sources, one) <- activates a
          only (ListUtils.nubOrd [many, single, sources, one])
        (Just c, Just a) -> do
          (many, single) <- casts c
          (activateMany, activateSingle, activateSources, activateOne) <- activates a
          only . ListUtils.nubOrd $
            [ Text.pack "cast " <> many <> Text.pack " or " <> activateMany,
              Text.pack "cast " <> single <> Text.pack " or " <> activateSingle,
              Text.pack "cast " <> single <> Text.pack " or to " <> activateSingle,
              Text.pack "cast " <> many <> Text.pack " or " <> activateSources,
              Text.pack "cast " <> many <> Text.pack " and " <> activateSources,
              activateSingle <> Text.pack " or cast " <> single,
              -- Primal Beyond.
              Text.pack "cast " <> single <> Text.pack " or " <> activateOne
            ]
              <> fmap ((Text.pack "cast " <> single <> Text.pack " or ") <>) (alone a)
        (Nothing, Nothing) -> []

-- | "That player sacrifices a creature of their choice" (CR 701.21a): a
-- stated number of permanents a player a slot names chooses. Free: "of their
-- choice" or not, Oracle wording edicts both ways. A player named otherwise
-- is not spelled out here.
sacrificedBy :: Target.Context -> PlayerSacrifices.PlayerSacrifices -> [Predicate.Predicate]
sacrificedBy context s = case s of
  PlayerSacrifices.MkPlayerSacrifices who Nothing f [] (Quantity.Literal n) Nothing Nothing CardSelection.ByChoice
    | slotted who -> do
        p <- Filter.phrase f (Target.keyword context)
        noun <- Cost.some n (Filter.MkNoun (Text.pack "permanent") (Just (Text.pack "permanents"))) p
        choice <- [Text.pack " of their choice", Text.empty]
        Predicate.imperative context who (Text.pack "sacrifice " <> noun) (Text.pack "sacrifices " <> noun <> choice)
  _ -> []

-- | "Prevent the next [N] damage that would be dealt to [object] this turn"
-- (CR 615.7).
prevented :: Target.Context -> PreventNextDamage.PreventNextDamage effect -> [Predicate.Predicate]
prevented context p = preventedAll context [p]

-- | Shields alike but for their recipients, as one sentence names them: "prevent
-- the next 1 damage that would be dealt to each creature and each player this
-- turn" (Kitsune Palliator), one CR 615.11 shield per object either way.
preventedAll :: Target.Context -> [PreventNextDamage.PreventNextDamage effect] -> [Predicate.Predicate]
preventedAll context shields = case shields of
  p : _
    | PreventNextDamage.duration p == Duration.UntilEndOfTurn,
      Maybe.isNothing (PreventNextDamage.whatRecipient p),
      Maybe.isNothing (PreventNextDamage.whoRecipient p),
      Maybe.isNothing (PreventNextDamage.chosenSource p),
      PreventNextDamage.whatSource p == Filter.Type.And [],
      Foldable.null (PreventNextDamage.riders p),
      Just refs <- traverse PreventNextDamage.ref shields -> do
        whos <- traverse (Target.object context Target.Each) refs
        n <- Target.amount (PreventNextDamage.quantity p)
        let kind = case PreventNextDamage.kind p of
              Nothing -> Text.empty
              Just DamageKind.Combat -> Text.pack "combat "
              Just DamageKind.Noncombat -> Text.pack "noncombat "
        [Predicate.MkPredicate Nothing (Text.pack "prevent the next " <> n <> Text.pack " " <> kind <> Text.pack "damage that would be dealt to " <> Prose.listing "and" (fmap Target.wording whos) <> Text.pack " this turn") [] (Foldable.concatMap Target.mentions whos) Nothing False]
  _ -> []

-- | Whether a reference names the players a slot holds.
slotted :: PlayerRef.PlayerRef -> Bool
slotted ref = case ref of
  PlayerRef.InSlot _ -> True
  PlayerRef.EachInSlot _ -> True
  _ -> False

-- | "[Player] discards [cards]", of the player's choice or at random (CR
-- 701.9). Cards another player chooses, a set the instruction names, or cards
-- revealed as they go are not spelled out here.
discarded :: Target.Context -> Discard.Discard -> [Predicate.Predicate]
discarded context d = case d of
  Discard.Counted c | not (CountedDiscard.revealed c) -> do
    n <- Target.cards (CountedDiscard.quantity c)
    Predicate.imperative context (CountedDiscard.player c) (Text.pack "discard " <> n) (Text.pack "discards " <> n)
  Discard.These t
    | ObjectRef.RandomCard r <- TheseDiscard.cards t,
      RandomCard.zone r == HiddenZone.Hand,
      RandomCard.filter r == Filter.Type.And [] -> do
        n <- Target.cards (RandomCard.count r)
        let random = n <> Text.pack " at random"
        Predicate.imperative context (RandomCard.player r) (Text.pack "discard " <> random) (Text.pack "discards " <> random)
  _ -> []

-- | The mana an instruction adds: "{G}", "{C}{C}", "one mana of any color",
-- "two mana in any combination of colors", "two mana of different colors",
-- "two mana of any one color and two mana of any other color" (CR 106.1).
added :: ManaProduction.ManaProduction -> Quantity.Quantity -> [(Predicate.Mana, Text.Text)]
added production count = case (production, count) of
  (ManaProduction.OfType t, Quantity.Literal n)
    | n >= 1 ->
        let symbols = Text.concat (List.genericReplicate n (Text.pack "{" <> Cost.manaType t <> Text.pack "}"))
         in (Predicate.Symbols symbols, symbols) : (if n >= 3 then [(Predicate.Described, Prose.cardinal n <> Text.pack " {" <> Cost.manaType t <> Text.pack "}")] else [])
  (ManaProduction.AnyColor _, Quantity.Literal 1) -> [(Predicate.Described, Text.pack "one mana of any color")]
  (ManaProduction.InCommanderIdentity, Quantity.Literal 1) -> [(Predicate.Described, Text.pack "one mana of any color in your commander's color identity")]
  (ManaProduction.AnyColor ColorSpread.OneColor, Quantity.Literal n)
    | n >= 2 -> [(Predicate.Described, Prose.cardinal n <> Text.pack " mana of any one color")]
  (ManaProduction.AnyColor ColorSpread.AnyCombination, Quantity.Literal n)
    | n >= 2 -> [(Predicate.Described, Prose.cardinal n <> Text.pack " mana in any combination of colors")]
  (ManaProduction.AnyColor (ColorSpread.DifferentColors 1), Quantity.Literal n)
    | n >= 2 -> [(Predicate.Described, Prose.cardinal n <> Text.pack " mana of different colors")]
  (ManaProduction.AnyColor (ColorSpread.DifferentColors perColor), Quantity.Literal n)
    | perColor >= 2 && n == 2 * toInteger perColor ->
        let run = Prose.cardinal (toInteger perColor)
         in [(Predicate.Described, run <> Text.pack " mana of any one color and " <> run <> Text.pack " mana of any other color")]
  _ -> []

-- | "[Source] deals [amount] damage to [recipient]", one part after another
-- ("4 damage to any target and 2 damage to you"), or damage divided among a
-- slot's targets (CR 601.2d). Parts naming groups share an amount they share
-- ("X damage to each creature and each player", Earthquake); any other part
-- states its own ("1 damage to any target and 1 damage to you", Brothers of
-- Fire). The source is the card, or an object a slot names ("Target creature
-- you control deals damage", Soul's Fire).
dealDamage :: Target.Context -> DealDamage.DealDamage -> [Predicate.Predicate]
dealDamage context d
  | Maybe.isJust (DealDamage.dealers d) || Maybe.isJust (DealDamage.excess d) || Maybe.isJust (DealDamage.tally d) || Maybe.isJust (DealDamage.damaged d) || Maybe.isJust (DealDamage.excessTally d) || DealDamage.psychic d = []
  -- CR 615.12, said after the damage: "and the damage can't be prevented"
  -- (Lightning Surge) or a sentence of its own (Pinpoint Avalanche).
  | DealDamage.unpreventable d = do
      p <- dealDamage context d {DealDamage.unpreventable = False}
      [p {Predicate.verb = Predicate.verb p <> Text.pack " and the damage can't be prevented"}, p {Predicate.after = Predicate.after p <> [Text.pack "The damage can't be prevented."]}]
  | otherwise = do
      source <- Target.object context Target.All (ObjectRef.InSlot (Maybe.fromMaybe Target.selfSlot (DealDamage.dealer d)))
      -- The source is the sentence's subject, so the amount calls it "it":
      -- "deals damage equal to its power" (Ghitu Fire-Eater).
      let measured = context {Target.self = Text.pack "it"}
      case Foldable.toList (DealDamage.parts d) of
        [DamagePart.MkDamagePart (ObjectRef.InSlot s) (Quantity.Share t)]
          | s == t -> do
              (ref, total) <- Target.among context s
              n <- Target.amount total
              -- Free: a creature-or-planeswalker slot reads "creatures and/or
              -- planeswalkers" (Dragonlord Atarka).
              let plain = Target.wording ref
              among <- ListUtils.nubOrd [plain, Text.Extra.replace ('c' :| "reatures and planeswalkers") (Text.pack "creatures and/or planeswalkers") plain]
              [Predicate.MkPredicate (Just source) (Text.pack "deals " <> n <> Text.pack " damage divided as you choose among " <> among) [] (Target.mentions ref) Nothing False]
        -- The creature an Equipment was attached to (CR 301.5c), which the
        -- clause names after the condition it holds only if there is one
        -- (Unforge).
        [DamagePart.MkDamagePart (ObjectRef.HostOfBound (HostOfBound.MkHostOfBound s Nothing False)) q] -> do
          announced <- Target.target context s
          Just noun <- [Text.stripPrefix (Text.pack "target ") (Target.wording announced)]
          Monad.guard (noun == Text.pack "Equipment")
          a <- Target.amounts measured q
          Target.Stated amount <- [Target.reading a]
          n <- Target.amount amount
          let text = Text.pack "If that Equipment was attached to a creature, " <> Target.wording source <> Text.pack " deals " <> n <> Text.pack " damage to that creature"
          [Predicate.MkPredicate Nothing text [] (Target.names a) Nothing False]
        -- "For each player, ... damage to that player and each creature that
        -- player controls equal to ..." (Incite Rebellion): one count, read
        -- for each recipient's controller.
        [DamagePart.MkDamagePart (ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing)) q, DamagePart.MkDamagePart creatures@(ObjectRef.EachMatching _) q']
          | q == q' -> do
              ref <- Target.object context Target.Each creatures
              Monad.guard (Target.wording ref == Text.pack "each creature")
              a <- Target.amounts measured q
              Target.EqualTo e <- [Target.reading a]
              Monad.guard (Text.isSuffixOf (Text.pack " they control") e)
              let text = Text.pack "For each player, " <> Target.wording source <> Text.pack " deals damage to that player and each creature that player controls equal to " <> e
              [Predicate.MkPredicate Nothing text [] (Target.names a) Nothing False]
        parts -> do
          let shared = Foldable.all (groupable . DamagePart.ref) parts
              groups
                | shared = List.groupBy (\a b -> DamagePart.quantity a == DamagePart.quantity b) parts
                | otherwise = fmap pure parts
          -- Free when the card deals damage to itself: its own name or "itself"
          -- (Reckless Embermage).
          let itself = Maybe.isNothing (DealDamage.dealer d) && Foldable.any ((== ObjectRef.InSlot Target.selfSlot) . DamagePart.ref) parts
          recipients <-
            context : (Monad.guard itself *> [context {Target.self = Text.pack "itself"}])
          rendered <- traverse (damagePart recipients measured) groups
          -- Free: several amounts all one count read "X damage to ... and X
          -- damage to itself, where X is the number of ..." (Sunflare Shaman).
          let plain = [Predicate.MkPredicate (Just source) (Text.pack "deals " <> Text.intercalate (Text.pack " and ") (fmap fst rendered)) [] (Foldable.concatMap snd rendered) Nothing False]
              named = do
                variable <- traverse (damagePartX recipients measured) groups
                case variable of
                  (_, e, _) : _ : _
                    | Foldable.all (\(_, e', _) -> e' == e) variable ->
                        [Predicate.MkPredicate (Just source) (Text.pack "deals " <> Text.intercalate (Text.pack " and ") (fmap (\(t, _, _) -> t) variable) <> Text.pack ", where X is " <> e) [] (Foldable.concatMap (\(_, _, ms) -> ms) variable) Nothing False]
                  _ -> []
              -- Free: equal amounts to two groups of objects, the second said as extra
              -- damage ("1 damage to each nonblack creature and an additional 1
              -- damage to each green creature", Kaervek's Hex).
              additional = case parts of
                [p1@(DamagePart.MkDamagePart (ObjectRef.EachMatching _) _), p2@(DamagePart.MkDamagePart (ObjectRef.EachMatching _) _)]
                  | DamagePart.quantity p1 == DamagePart.quantity p2 -> do
                      (first, ms1) <- damagePart recipients measured [p1]
                      (second, ms2) <- damagePart recipients measured [p2]
                      [Predicate.MkPredicate (Just source) (Text.pack "deals " <> first <> Text.pack " and an additional " <> second) [] (ms1 <> ms2) Nothing False]
                _ -> []
              -- Free: a later part reads "1 additional damage" (Tropical Storm).
              later = case fmap fst rendered of
                first : rest@(_ : _)
                  | Foldable.all (each . DamagePart.ref) parts ->
                      let extra = fmap (Text.Extra.replace (' ' :| "damage to") (Text.pack " additional damage to")) rest
                       in [Predicate.MkPredicate (Just source) (Text.pack "deals " <> Text.intercalate (Text.pack " and ") (first : extra)) [] (Foldable.concatMap snd rendered) Nothing False]
                _ -> []
          plain <> named <> additional <> later

-- | Whether a damage part may share its amount with a neighbour: a group, or
-- the controller ("1 damage to you and each creature you control", Hail
-- Storm).
groupable :: ObjectRef.ObjectRef -> Bool
groupable ref = each ref || ref == ObjectRef.InSlot Target.youSlot

-- | Whether the reference names a group rather than one object or player:
-- "each creature", "each player".
each :: ObjectRef.ObjectRef -> Bool
each ref = case ref of
  ObjectRef.EachMatching _ -> True
  ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.AnyPlayer) Nothing Nothing) -> True
  ObjectRef.Players (PlayersWho.MkPlayersWho (PlayerRef.Relative PlayerRelation.Opponent) Nothing Nothing) -> True
  _ -> False

-- | Damage parts sharing an amount: "2 damage to each creature and each
-- player", or damage equal to a number the second context reads. Free:
-- "equal to" after the recipients (Rockslide Ambush) or before them (Soul's
-- Fire), after first for a count and before first for anything else. Damage
-- "for each" object counted reads "1 damage to target opponent for each
-- creature card in your graveyard" (Lotleth Giant).
damagePart :: Target.Context -> Target.Context -> [DamagePart.DamagePart] -> [(Text.Text, [SlotName.SlotName])]
damagePart context measured group = case group of
  first : _ -> do
    a <- Target.amounts measured (DamagePart.quantity first)
    refs <- traverse (Target.object context Target.Each . DamagePart.ref) group
    let listed = Prose.listing "and" (fmap Target.wording refs)
        theirs kinds = 'e' :| "ach opponent and each " <> kinds
        -- Free: the opponents' permanents after "each opponent" are "they
        -- control" (Tectonic Hazard), "creature or planeswalker" then
        -- "creature and planeswalker" (End the Festivities).
        free =
          [ ("creature an opponent controls", "creature they control"),
            ("creature or planeswalker an opponent controls", "creature and planeswalker they control")
          ]
    -- A player a trigger already named reads "them" in the damage clause
    -- (Davriel, Rogue Shadowmage).
    recipients <-
      listed
        : ( do
              (from, to) <- free
              let replaced = Text.Extra.replace (theirs from) (Text.pack (NonEmpty.toList (theirs to))) listed
              Monad.guard (replaced /= listed)
              pure replaced
          )
          <> (Monad.guard (listed == Text.pack "that player") *> [Text.pack "them"])
    let to = Text.pack "damage to " <> recipients
    text <- case Target.reading a of
      Target.Stated q -> do
        n <- Target.amount q
        -- Free: each amount spelled out again for the opponents' creatures
        -- (Dagger Caster).
        let again = Text.Extra.replace ('e' :| "ach opponent and each creature an opponent controls") (Text.pack "each opponent and " <> n <> Text.pack " damage to each creature your opponents control")
        n <> Text.pack " " <> to : (Monad.guard (again to /= to) *> [n <> Text.pack " " <> again to])
      Target.ForEach 1 each' -> [Text.pack "1 " <> to <> Text.pack " for each " <> each']
      Target.ForEach _ _ -> []
      Target.EqualTo e ->
        let later = to <> Text.pack " equal to " <> e
            before = Text.pack "damage equal to " <> e <> Text.pack " to " <> recipients
         in if counted (DamagePart.quantity first) then [later, before] else [before, later]
    [(text, Foldable.concatMap Target.mentions refs <> Target.names a)]
  [] -> []

-- | Whether an amount is a count of objects.
counted :: Quantity.Quantity -> Bool
counted q = case q of
  Quantity.Count _ -> True
  _ -> False

-- | One group of damage parts whose amount is a count, as "X damage to
-- ..." with the count's words, which the caller states once after every group
-- ("where X is the number of ...").
damagePartX :: Target.Context -> Target.Context -> [DamagePart.DamagePart] -> [(Text.Text, Text.Text, [SlotName.SlotName])]
damagePartX context measured group = case group of
  first : _ | counted (DamagePart.quantity first) -> do
    a <- Target.amounts measured (DamagePart.quantity first)
    refs <- traverse (Target.object context Target.Each . DamagePart.ref) group
    case Target.reading a of
      Target.EqualTo e -> [(Text.pack "X damage to " <> Prose.listing "and" (fmap Target.wording refs), e, Foldable.concatMap Target.mentions refs <> Target.names a)]
      _ -> []
  _ -> []

-- | An amount of life: "4 life", "2 life for each creature you control",
-- "life equal to its power". Free for a count: "for each" (Fruition) or
-- "equal to the number of" (Clearwater Goblet).
life :: Target.Amount -> [Text.Text]
life a = case Target.reading a of
  Target.Stated q -> fmap (<> Text.pack " life") (Target.amount q)
  Target.ForEach n each' -> [Text.pack (show n <> " life for each ") <> each']
  Target.EqualTo e -> [Text.pack "life equal to " <> e]
