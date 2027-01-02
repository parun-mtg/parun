{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}

-- | Rules of thumb for the prompts the search bot (Parun.Play.Search) does
-- not search, cheap enough to answer every seat's in a playout: combat,
-- which card or permanent is worth most, and which colour or subtype suits a
-- deck. They read what every player may see
-- (CR 400.2), the chooser's own hand and which cards their own library holds,
-- never in what order, by generic characteristics, never by an effect's
-- identity. A heuristic, not a rule: nothing in the rules core reads it.
-- Parun.TacticsSpec's boards are the proof.
module Parun.Play.Tactics where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Engine.AskedOf as AskedOf
import qualified Parun.Engine.Combat as Combat
import qualified Parun.Engine.Commander as Commander
import qualified Parun.Engine.Cost as Engine.Cost
import qualified Parun.Engine.Damage as Damage
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Engine.Modal as Modal
import qualified Parun.Engine.PlayerEffect as PlayerEffect
import qualified Parun.Engine.Production as Production
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection.View
import qualified Parun.Engine.Replacement as Replacement
import qualified Parun.Engine.Subtype as Subtype
import qualified Parun.Extra.Integer as Integer
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Polarity as Polarity
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivatedAbilitySource as ActivatedAbilitySource
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat.Type
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Polarity as Polarity.Type
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Source as Source
import qualified Parun.Types.Subtype as Subtype.Type
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggerEntry as TriggerEntry
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.XDecision as XDecision
import qualified Parun.Types.Zone as Zone

-- | The answer a rule of thumb gives a prompt its player decides for
-- themselves, Nothing where none does.
judged :: Asked.Asked GameState.GameState r -> Maybe r
judged asked =
  let gs = Asked.game asked
      prompt = Asked.prompt asked
   in if AskedOf.deciderOf prompt /= AskedOf.subjectOf prompt
        then Nothing
        else case prompt of
          Prompt.DeclareAttackers _ pid offered -> Just (attackers pid offered gs)
          Prompt.DeclareBlockers _ pid candidates _ -> Just (blockers pid candidates gs)
          Prompt.DeclareBands {} -> Just []
          Prompt.AssignCombatDamage _ _ _ thresholds paid lethal power -> assignment thresholds paid lethal power gs
          Prompt.ChooseCombatDamageMeasure _ _ _ measures -> Just (fst (Foldable.maximumBy (Ord.comparing snd) measures))
          Prompt.ChooseDiscard _ pid cards count _ -> Just (List.genericTake count (leastWanted pid cards gs))
          Prompt.Bottom _ pid cards count -> Just (List.genericTake count (leastWanted pid cards gs))
          Prompt.ChooseScry _ pid cards -> Just (sifted pid cards gs)
          Prompt.ChooseSurveil _ pid cards -> Just (sifted pid cards gs)
          Prompt.ChooseFateseal _ _ owner cards -> let (unwanted, wanted) = sifted owner cards gs in Just (wanted, reverse unwanted)
          Prompt.ChooseExplore _ pid _ card -> Just (if wants pid gs card then OptionalDecision.Declines else OptionalDecision.Exercises)
          Prompt.ChooseClash _ pid _ card _ _ -> Just (if wants pid gs card then LibraryPosition.Top else LibraryPosition.Bottom)
          Prompt.ChoosePayLifeOnEntry _ pid _ amount -> Just (if lifeOf pid gs - toInteger amount >= frail then OptionalDecision.Exercises else OptionalDecision.Declines)
          Prompt.ChooseRevealOnEntry _ _ _ candidates -> Just (Just (NonEmpty.head candidates))
          Prompt.ChooseSacrifices _ _ _ candidates count _ -> Just (cheapest count candidates gs)
          Prompt.ChooseReturns _ _ _ candidates count -> Just (cheapest count candidates gs)
          Prompt.ChooseTaps _ _ _ TapState.Tapped candidates count -> Just (cheapest count candidates gs)
          Prompt.ChooseBlight _ _ _ candidates -> Just (Foldable.minimumBy (Ord.comparing (worthOf gs)) candidates)
          Prompt.ChooseBolster _ _ _ candidates -> Just (dearest candidates gs)
          Prompt.ChooseLegend _ _ _ candidates _ -> Just (dearest candidates gs)
          Prompt.ChooseCopyTarget _ _ copier candidates -> Just (fmap (\some -> dearest some gs) (NonEmpty.nonEmpty (ending copier candidates gs)))
          Prompt.ChooseCardInGraveyard _ pid _ candidates _ -> Just (prized pid candidates gs)
          Prompt.ChooseCardFromAmong _ pid _ candidates -> Just (prized pid candidates gs)
          Prompt.Search _ pid cards most -> Just (List.genericTake most (reverse (leastWanted pid cards gs)))
          -- With no greatest, as much as any player has life.
          Prompt.ChooseX _ _ oid _ least greatest | paidInMana oid gs -> Just (XDecision.Announces (Maybe.fromMaybe (Foldable.foldl' max least (fmap (Integer.toNaturalSaturating . Player.life) (GameState.players gs))) greatest))
          -- From the command zone it can be cast again (CR 903.8). Beside one
          -- already there under Spice Rack's limit it would be put into the
          -- graveyard and offered again without end.
          Prompt.ReturnCommander _ pid _ _ -> Just (if not (Foldable.null (Commander.inCommandZone pid gs)) && Maybe.isJust (PlayerEffect.commanderLimit pid gs) then CommandZoneDecision.Leaves else CommandZoneDecision.Returns)
          Prompt.ChooseColor _ pid oid colors -> chosenColor pid oid colors gs
          Prompt.ChooseManaType _ pid oid types -> chosenManaType pid oid types gs
          Prompt.ChooseSubtype _ pid oid family among -> chosenSubtype pid oid family (filter (Subtype.offered family among) Subtype.Type.every) gs
          Prompt.ChooseLibraryEnd _ pid oid _ -> Just (if fmap Object.owner (Game.lookupObject oid gs) == Just pid && wants pid gs oid then LibraryPosition.Top else LibraryPosition.Bottom)
          Prompt.ChooseDamageSource _ pid _ candidates -> menacing pid candidates gs
          Prompt.ChooseDefender _ _ players -> Just (Foldable.minimumBy (Ord.comparing (\player -> lifeOf player gs)) players)
          Prompt.ChooseRingBearer _ _ candidates -> Just (dearest candidates gs)
          Prompt.ChooseAmass _ _ _ candidates -> Just (dearest candidates gs)
          Prompt.ChooseEncode _ _ _ candidates -> Just (Just (dearest candidates gs))
          Prompt.ChooseBehold _ _ _ candidates -> Just (Foldable.minimumBy (Ord.comparing (worthOf gs)) candidates)
          -- Offered cheapest first.
          Prompt.ChooseReducedCost _ _ _ totals -> Just (NonEmpty.head totals)
          Prompt.OrderTriggers _ _ entries -> Just (resolving entries)
          Prompt.OrderCostComponents _ _ parts -> Just (movingLast (fmap snd parts))
          _ -> Nothing

-- | Whether the spell or ability announced pays its X in mana (CR 107.3a),
-- which its controller has back the next turn, rather than in life or cards.
paidInMana :: ObjectId.ObjectId -> GameState.GameState -> Bool
paidInMana oid gs = Foldable.elem ManaSymbol.Variable . foldMap ManaCost.unwrap $ case fmap Object.source (Game.lookupObject oid gs) of
  Just (Source.OfAbility src) -> Cost.mana (ActivatedAbility.cost (ActivatedAbilitySource.ability src))
  _ -> PC.manaCost (Projection.project oid gs)

-- | The parts of a cost in the order paid (CR 601.2h): the one moving the
-- source last, a source gone being no longer there to tap.
movingLast :: [NonEmpty.NonEmpty (CostComponent.CostComponent Keyword.Keyword)] -> [Natural.Type.Natural]
movingLast = fmap fst . List.sortOn (Foldable.any ((== Just True) . Engine.Cost.sourceOnly) . snd) . zip [0 ..]

-- | One player's triggers in the order put on the stack (CR 603.3b), the last
-- resolving first: those adding a token, a permanent or a card
-- (Polarity.adds) resolve before the rest, which may then reach it.
resolving :: [TriggerEntry.TriggerEntry] -> [Natural.Type.Natural]
resolving entries =
  let adding = Foldable.any Polarity.adds . Modal.allEffects . TriggeredAbility.modal . TriggerEntry.ability
   in fmap fst (List.sortOn (adding . snd) (zip [0 ..] entries))

-- | The colour `pid` chooses for `oid`, by what its face does with the choice:
-- the one they 'need' where it adds mana of it, their opponents' where it
-- harms what has it and their own where it helps (Polarity.chosenPolarity);
-- Nothing where it does none of these, or no card has an offered colour.
chosenColor :: PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty Color.Color -> GameState.GameState -> Maybe Color.Color
chosenColor pid oid colors gs = do
  face <- Game.faceOf oid gs
  let tallied tally = foremost (\color -> Map.findWithDefault 0 color tally) colors
  if Polarity.addsChosen face
    then foremost (need pid gs) colors
    else
      Polarity.chosenPolarity face >>= \polarity -> case polarity of
        Polarity.Type.Harms -> tallied (opposingColors pid gs)
        Polarity.Type.Helps -> tallied (ownTally pid (foldMap CardColors.cardColors . flip Game.cardOf gs) PC.colors gs)

-- | The type of mana `pid` chooses for `oid`: the colour they 'need', or their
-- opponents' where it is the quality a ward is from (CR 105.2c), colorless
-- never being either.
chosenManaType :: PlayerId.PlayerId -> ObjectId.ObjectId -> NonEmpty.NonEmpty ManaType.ManaType -> GameState.GameState -> Maybe ManaType.ManaType
chosenManaType pid oid types gs = do
  colors <- NonEmpty.nonEmpty (Maybe.mapMaybe ManaSymbolText.colorOfManaType (NonEmpty.toList types))
  fmap ManaType.Colored $ case Game.faceOf oid gs >>= Polarity.chosenPolarity of
    Just Polarity.Type.Harms -> foremost (\color -> Map.findWithDefault 0 color (opposingColors pid gs)) colors
    _ -> foremost (need pid gs) colors

-- | The subtype of the family `pid` chooses for `oid`, of those offered: the
-- basic land type making the colour they 'need' (CR 305.6); the creature type
-- most of their cards share, or, where the face harms what has it
-- (Polarity.chosenPolarity), most creatures on the battlefield have on their
-- opponents' side over their own. Nothing for another family.
chosenSubtype :: PlayerId.PlayerId -> ObjectId.ObjectId -> SubtypeFamily.SubtypeFamily -> [Subtype.Type.Subtype] -> GameState.GameState -> Maybe Subtype.Type.Subtype
chosenSubtype pid oid family subtypes gs = do
  offered <- NonEmpty.nonEmpty subtypes
  let tallied tally = foremost (\subtype -> Map.findWithDefault 0 subtype tally) offered
      printed = foldMap (foldMap (Set.fromList . TypeLine.subtypes . Face.typeLine) . Card.faces) . flip Game.cardOf gs
  case family of
    SubtypeFamily.BasicLandType -> foremost (maybe 0 (need pid gs) . (ManaSymbolText.colorOfManaType Monad.<=< Subtype.subtypeMana)) offered
    SubtypeFamily.CreatureType -> case Game.faceOf oid gs >>= Polarity.chosenPolarity of
      Just Polarity.Type.Harms -> tallied (Map.unionsWith (+) (fmap (\(owner, _, pc) -> Map.fromSet (const (if owner == Just pid then -1 else 1)) (PC.subtypes pc)) (standing gs)))
      _ -> tallied (ownTally pid printed PC.subtypes gs)
    _ -> Nothing

-- | The option scoring highest, Nothing where none scores above zero.
foremost :: (a -> Rational) -> NonEmpty.NonEmpty a -> Maybe a
foremost score options =
  let (most, best) = Foldable.maximumBy (Ord.comparing fst) (fmap (\option -> (score option, option)) options)
   in if most > 0 then Just best else Nothing

-- | How far `pid` is short of a colour of mana: the symbols of it in the costs
-- of the cards they may yet cast ('castable'), over one more than the
-- permanents they control that make it.
need :: PlayerId.PlayerId -> GameState.GameState -> Color.Color -> Rational
need pid gs =
  let board = Projection.projectAll gs
      symbols oid = do
        face <- foldMap (Foldable.toList . Card.faces) (Game.cardOf oid gs)
        symbol <- foldMap ManaCost.unwrap (Face.manaCost face)
        ManaSymbolText.symbolColors symbol
      owed = Map.fromListWith (+) (Foldable.concatMap (\(weight, oid) -> fmap (\color -> (color, weight)) (symbols oid)) (castable pid gs))
      making oid = Set.fromList (Maybe.mapMaybe (ManaSymbolText.colorOfManaType . ManaUnit.manaType) (Foldable.concatMap Production.yieldUnits (Production.manaOptionsOfGiven board oid gs)))
      made = Map.fromListWith (+) (Foldable.concatMap (\(owner, oid, _) -> if owner == Just pid then fmap (\color -> (color, 1)) (Set.toList (making oid)) else []) (standing gs))
   in \color -> Map.findWithDefault 0 color owed / (1 + Map.findWithDefault 0 color made)

-- | The cards `pid` may yet cast: those in their hand and command zone, each
-- counting for three, and those in their library.
castable :: PlayerId.PlayerId -> GameState.GameState -> [(Rational, ObjectId.ObjectId)]
castable pid gs =
  let zoned weight zone = fmap ((,) weight) (Game.zoneMembers zone pid gs)
   in zoned 3 Zone.Hand <> zoned 3 Zone.Command <> zoned 1 Zone.Library

-- | How many of `pid`'s cards have each quality: those 'castable', read as
-- printed, and the permanents they control, each counting for three.
ownTally :: (Ord a) => PlayerId.PlayerId -> (ObjectId.ObjectId -> Set.Set a) -> (PC.ProjectedCharacteristics -> Set.Set a) -> GameState.GameState -> Map.Map a Rational
ownTally pid printed projected gs =
  Map.unionsWith
    (+)
    ( fmap (\(weight, oid) -> Map.fromSet (const weight) (printed oid)) (castable pid gs)
        <> fmap (\(owner, _, pc) -> if owner == Just pid then Map.fromSet (const 3) (projected pc) else Map.empty) (standing gs)
    )

-- | What `pid`'s opponents have of each colour: a point and its 'worth' for
-- each permanent, and more than any for a spell on the stack, about to do its
-- worst.
opposingColors :: PlayerId.PlayerId -> GameState.GameState -> Map.Map Color.Color Rational
opposingColors pid gs =
  let opposing = maybe False (/= pid)
      permanents = fmap (\(owner, _, pc) -> (owner, toRational (1 + worth pc), pc)) (standing gs)
      spells = fmap (\oid -> (Projection.View.controllerOf oid gs, 1000, Projection.project oid gs)) (TurnRegisters.stack (GameState.turn gs))
   in Map.unionsWith (+) (fmap (\(_, weight, pc) -> Map.fromSet (const weight) (PC.colors pc)) (filter (\(owner, _, _) -> opposing owner) (permanents <> spells)))

-- | Each permanent as projected, beside its controller.
standing :: GameState.GameState -> [(Maybe PlayerId.PlayerId, ObjectId.ObjectId, PC.ProjectedCharacteristics)]
standing gs =
  let grants = Projection.View.controlGrants gs
   in fmap (\(oid, pc) -> (Projection.View.controllerOfGiven grants oid gs, oid, pc)) (Map.toList (Projection.projectAll gs))

-- | The source of damage `pid` guards against (CR 609.7a), of those an opponent
-- controls: a spell or ability on the stack first, then an attacker, then the
-- one worth most.
menacing :: PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> GameState.GameState -> Maybe ObjectId.ObjectId
menacing pid candidates gs =
  let attacking = Combat.Type.attackers (TurnRegisters.combat (GameState.turn gs))
      stacked oid = Foldable.elem oid (TurnRegisters.stack (GameState.turn gs))
      opposing oid = maybe False (/= pid) (Projection.View.controllerOf oid gs)
   in fmap (Foldable.maximumBy (Ord.comparing (\oid -> (stacked oid, Map.member oid attacking, worthOf gs oid)))) (NonEmpty.nonEmpty (NonEmpty.filter opposing candidates))

-- | The life total below which a player's life is guarded.
frail :: Integer
frail = 6

-- | A player's life total (CR 119.1).
lifeOf :: PlayerId.PlayerId -> GameState.GameState -> Integer
lifeOf pid gs = maybe 0 Player.life (Map.lookup pid (GameState.players gs))

-- | A creature as combat reads it.
data Fighter = MkFighter
  { -- | The creature.
    creature :: ObjectId.ObjectId,
    -- | CR 510.1a: the damage it deals each time it does.
    strikes :: Integer,
    -- | CR 120.6: the damage it takes yet to destroy it.
    endures :: Integer,
    -- | What it is worth ('worth').
    price :: Integer,
    -- | Its keywords.
    has :: Keyword.Keyword -> Bool
  }

-- | The creature as combat reads it, from the board projected.
fighter :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> ObjectId.ObjectId -> Fighter
fighter board gs oid =
  let pc = Maybe.fromMaybe (Projection.project oid gs) (Map.lookup oid board)
      marked = maybe 0 (toInteger . Object.damage) (Game.lookupObject oid gs)
   in MkFighter
        { creature = oid,
          strikes = max 0 (Maybe.fromMaybe 0 (PC.power pc)),
          endures = Maybe.fromMaybe 0 (Projection.lethalDamageMeasure pc) - marked,
          price = worth pc,
          has = \keyword -> Map.member keyword (PC.keywords pc)
        }

-- | The damage a creature deals over a combat, CR 702.4b's two steps counted.
dealt :: Fighter -> Integer
dealt x
  | has x Keyword.TripleStrike = 3 * strikes x
  | has x Keyword.DoubleStrike = 2 * strikes x
  | otherwise = strikes x

-- | Which of two creatures fighting die, CR 702.7b's first strike read.
bout :: Fighter -> Fighter -> (Bool, Bool)
bout one two =
  let early x = Foldable.any (has x) [Keyword.FirstStrike, Keyword.DoubleStrike, Keyword.TripleStrike]
      late x = has x Keyword.LastStrike && not (early x)
      -- CR 702.12b: an indestructible creature is not destroyed.
      slays damage x y = not (has y Keyword.Indestructible) && damage > 0 && (damage >= endures y || has x Keyword.Deathtouch)
      first x y = ((early x && not (early y)) || (late y && not (late x))) && slays (strikes x) x y
   in (slays (dealt two) two one && not (first one two), slays (dealt one) one two && not (first two one))

-- | Whether CR 509.1b's evasion abilities let `blocker` block `attacker`.
blockable :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics -> GameState.GameState -> Fighter -> Fighter -> Bool
blockable board gs attacker blocker =
  Foldable.all
    (\allows -> allows board (creature blocker) (creature attacker) gs)
    [ Combat.evasionAllowsGiven,
      Combat.fearAllowsGiven,
      Combat.intimidateAllowsGiven,
      \pcs -> Combat.shadowAllowsGiven pcs Set.empty,
      Combat.horsemanshipAllowsGiven,
      Combat.skulkAllowsGiven,
      Combat.nimbleAllowsGiven
    ]

-- | The attackers declared (CR 508.1a), of those offered: every one where the
-- damage their opponents' blockers cannot stop kills; otherwise each no single
-- blocker beats, one trading with a creature worth as much not being beaten,
-- less the weakest held back while the swing back would kill and holding them
-- back averts it.
attackers :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
attackers pid offered gs =
  let field = fielded pid offered gs
      beaten x wall =
        let (dies, slain) = bout x wall
         in blockable (layout field) gs x wall && dies && not (slain && price wall >= price x)
      willing = List.sortOn strikes (filter (\x -> strikes x > 0 && not (Foldable.any (beaten x) (guards field))) (sendable field))
   in if kills field
        then offered
        else fmap creature (Maybe.fromMaybe willing (Foldable.find (survives field . fmap creature) (List.tails willing)))

-- | The declarations of attackers, less each leaving its player open to a
-- swing back that would kill where staying home averts it, unless the attack
-- offered may kill first ('attackers'' reading of both) or some creature must
-- attack (CR 508.1d). Parun.SearchSpec's tapped Hill Giant is the proof.
prudent :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> [[ObjectId.ObjectId]] -> [[ObjectId.ObjectId]]
prudent pid offered gs declarations =
  let field = fielded pid offered gs
   in if kills field || not (survives field []) || not (Combat.legalAttackDeclaration pid [] gs)
        then declarations
        else filter (survives field) declarations

-- | A declaration of attackers as combat reads it.
data Field = MkField
  { -- | The board projected.
    layout :: Map.Map ObjectId.ObjectId PC.ProjectedCharacteristics,
    -- | The creatures offered.
    sendable :: [Fighter],
    -- | The opponents' creatures that may block.
    guards :: [Fighter],
    -- | Whether every creature offered attacking deals an opponent damage
    -- their blockers cannot stop that kills.
    kills :: Bool,
    -- | Whether the player survives every opposing creature attacking next
    -- turn, once these attackers are sent.
    survives :: [ObjectId.ObjectId] -> Bool
  }

-- | This player's declaration, these creatures offered.
fielded :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> Field
fielded pid offered gs =
  let board = Projection.projectAll gs
      grants = Projection.View.controlGrants gs
      others = filter (/= pid) (Map.keys (GameState.players gs))
      sending = fmap (fighter board gs) offered
      blocking = fmap (fighter board gs) (Foldable.concatMap (\x -> Combat.legalBlockers x gs) others)
      -- Each blocker stops the strongest attacker left it can block.
      unstopped = Foldable.foldl' (\left wall -> maybe left (\x -> List.deleteBy (\a b -> creature a == creature b) x left) (Foldable.find (\x -> blockable board gs x wall) left)) (List.sortOn (Ord.Down . dealt) sending) blocking
      creatures owner = do
        (oid, pc) <- Map.toList board
        Monad.guard (Set.member CardType.Creature (PC.cardTypes pc))
        Monad.guard (Projection.View.controllerOfGiven grants oid gs == Just owner)
        pure (fighter board gs oid)
      theirs = List.sortOn (Ord.Down . dealt) (Foldable.concatMap creatures others)
      untapped oid = fmap Object.tapped (Game.lookupObject oid gs) == Just TapState.Untapped
      home sent = Foldable.length (filter (\x -> untapped (creature x) && (has x Keyword.Vigilance || Foldable.notElem (creature x) sent)) (creatures pid))
   in MkField
        { layout = board,
          sendable = sending,
          guards = blocking,
          kills = Foldable.any (\x -> Foldable.sum (fmap dealt unstopped) >= lifeOf x gs) others,
          survives = \sent -> Foldable.sum (fmap dealt (drop (home sent) theirs)) < lifeOf pid gs
        }

-- | The blockers declared (CR 509.1a), of those offered beside the attackers
-- each may block: the strongest attacker first, each blocked by the creature
-- faring best against it where that is worth its while, else by two that
-- destroy it for less than it is worth; then, while the damage left would
-- kill, by the creature worth least, two against menace (CR 702.111b).
blockers :: PlayerId.PlayerId -> [(ObjectId.ObjectId, [ObjectId.ObjectId])] -> GameState.GameState -> Map.Map ObjectId.ObjectId (Set.Set ObjectId.ObjectId)
blockers pid candidates gs =
  let board = Projection.projectAll gs
      declared = Combat.Type.attackers (TurnRegisters.combat (GameState.turn gs))
      incoming = List.sortOn (Ord.Down . dealt) (fmap (fighter board gs) (Map.keys declared))
      -- The damage an attacker deals the player unblocked.
      threat x = if Map.lookup (creature x) declared == Just (AttackTarget.OfPlayer pid) then dealt x else 0
      life = lifeOf pid gs
      pressed = life - Foldable.sum (fmap threat incoming) < frail
      saved x = if pressed then 3 * threat x else threat x
      mine = fmap (Bifunctor.bimap (fighter board gs) Set.fromList) candidates
      free taken x = do
        (blocker, allowed) <- mine
        Monad.guard (Map.notMember (creature blocker) taken)
        Monad.guard (Set.member (creature x) allowed)
        pure blocker
      onto x = Foldable.foldl' (\taken blocker -> Map.insert (creature blocker) (Set.singleton (creature x)) taken)
      gain x blocker = let (slain, dies) = bout x blocker in (if slain then price x else 0) - (if dies then price blocker else 0) + saved x
      single x available = do
        best <- NonEmpty.nonEmpty (List.sortOn (Ord.Down . gain x) available)
        Monad.guard (gain x (NonEmpty.head best) > 0)
        pure [NonEmpty.head best]
      paired x available = Maybe.listToMaybe $ do
        one : later <- List.tails (List.sortOn price available)
        two <- later
        let lost = Foldable.maximum (0 : fmap price (filter (snd . bout x) [one, two]))
        Monad.guard (not (has x Keyword.Indestructible) && dealt one + dealt two >= endures x && price x + saved x > lost)
        pure [one, two]
      worthwhile taken x =
        let available = free taken x
            chosen = Foldable.asum ((Monad.guard (not (has x Keyword.Menace)) *> [single x available]) <> [paired x available])
         in maybe taken (onto x taken) chosen
      sound = Foldable.foldl' worthwhile Map.empty incoming
      blocked taken = Set.unions (Map.elems taken)
      left taken = Foldable.sum (fmap threat (filter (\x -> Set.notMember (creature x) (blocked taken)) incoming))
      chump taken x
        | left taken < life || threat x == 0 || Set.member (creature x) (blocked taken) = taken
        | otherwise =
            let needed = if has x Keyword.Menace then 2 else 1
                spent = take needed (List.sortOn price (free taken x))
             in if Foldable.length spent == needed then onto x taken spent else taken
   in Foldable.foldl' chump sound incoming

-- | A creature's combat damage divided (CR 510.1c-d): the damage left to
-- destroy each creature it can, the one worth most first, and what remains to
-- the player or permanent attacked where CR 702.19b's gates are cleared, else
-- to the first; Nothing where that clears no gate.
assignment :: Map.Map Recipient.Recipient Natural.Type.Natural -> Map.Map Recipient.Recipient Natural.Type.Natural -> Map.Map Recipient.Recipient Natural.Type.Natural -> Natural.Type.Natural -> GameState.GameState -> Maybe (Map.Map Recipient.Recipient Natural.Type.Natural)
assignment thresholds paid lethal power gs =
  let priced r = maybe 0 (worthOf gs) (Recipient.objectOf r)
      (fought, past) = List.partition (\r -> Damage.tier r == 0) (Map.keys thresholds)
      ranked = List.sortOn (Ord.Down . priced) fought
      owed amounts r = Natural.minusSaturating (Map.findWithDefault 0 r amounts) (Map.findWithDefault 0 r paid)
      spend amounts = Foldable.foldl' (\(remaining, given) r -> let due = owed amounts r in if due > 0 && due <= remaining then (remaining - due, Map.insertWith (+) r due given) else (remaining, given)) (power, Map.empty)
      -- Every gate cleared and the rest past them, where the power reaches.
      through = do
        farthest <- NonEmpty.nonEmpty (List.sortOn Damage.tier past)
        let (remaining, given) = spend thresholds (ranked <> NonEmpty.init farthest)
        Monad.guard (remaining > 0)
        pure (Map.insertWith (+) (NonEmpty.last farthest) remaining given)
      amongst = do
        first <- Maybe.listToMaybe (ranked <> past)
        let (remaining, given) = spend lethal ranked
            rest = Maybe.fromMaybe first (Foldable.find (\r -> Map.member r given) ranked)
        pure (if remaining > 0 then Map.insertWith (+) rest remaining given else given)
      cleared division = Damage.wellFormedAssignment thresholds power division && Damage.tiersCleared thresholds (Map.unionWith (+) paid division) Set.empty division
   in Foldable.find cleared (Maybe.catMaybes [through, amongst])

-- | A harmful total divided among targets, at least 1 each (CR 601.2d): what
-- destroys the creature worth most, or kills a player before any, then the
-- next it stretches to, the rest to a player or else to the first of them.
-- The targets favoured come first, and no other gets more than its 1.
dividedHarm :: Natural.Type.Natural -> NonEmpty.NonEmpty Recipient.Recipient -> [Recipient.Recipient] -> GameState.GameState -> Map.Map Recipient.Recipient Natural.Type.Natural
dividedHarm total targets favoured gs =
  let aimed = Maybe.fromMaybe targets (NonEmpty.nonEmpty favoured)
      -- What more than its 1 finishes a target, beside what that is worth.
      finishing recipient = case recipient of
        Recipient.ToCreature oid -> Just (worthOf gs oid, Natural.minusSaturating (Damage.lethalRemaining gs oid) 1)
        Recipient.ToPlayer pid -> Just (1000, Integer.toNaturalSaturating (lifeOf pid gs - 1))
        _ -> Nothing
      ranked = List.sortOn (Ord.Down . fst . snd) (Maybe.mapMaybe (\recipient -> fmap ((,) recipient) (finishing recipient)) (NonEmpty.toList aimed))
      spend (left, given) (recipient, (_, owed)) = if owed <= left then (left - owed, Map.insertWith (+) recipient owed given) else (left, given)
      (over, finished) = Foldable.foldl' spend (Natural.minusSaturating total (Natural.length targets), Map.fromList (fmap (\recipient -> (recipient, 1)) (NonEmpty.toList targets))) ranked
      rest = Foldable.asum [Foldable.find (Maybe.isJust . Recipient.playerOf) aimed, fmap fst (Maybe.listToMaybe ranked)]
   in Map.insertWith (+) (Maybe.fromMaybe (NonEmpty.head aimed) rest) over finished

-- | What a permanent is worth, from its characteristics: its mana value, with
-- a creature's power, toughness and combat keywords, a land's place in its
-- controller's mana and a planeswalker's standing abilities.
worth :: PC.ProjectedCharacteristics -> Integer
worth pc =
  let is cardType = Set.member cardType (PC.cardTypes pc)
      stat x = max 0 (Maybe.fromMaybe 0 x)
      keywords = Natural.length (filter (\keyword -> Map.member keyword (PC.keywords pc)) [Keyword.Flying, Keyword.FirstStrike, Keyword.DoubleStrike, Keyword.TripleStrike, Keyword.Deathtouch, Keyword.Lifelink, Keyword.Trample, Keyword.Vigilance, Keyword.Indestructible, Keyword.Hexproof Nothing])
   in Maybe.fromMaybe 0 (PC.manaValue pc)
        + (if is CardType.Creature then 2 * stat (PC.power pc) + stat (PC.toughness pc) + 2 * toInteger keywords else 0)
        + (if is CardType.Land then 6 else 0)
        + (if is CardType.Planeswalker then 6 else 0)

-- | An object's 'worth' as it stands.
worthOf :: GameState.GameState -> ObjectId.ObjectId -> Integer
worthOf gs oid = worth (Projection.project oid gs)

-- | So many of the permanents, those worth least.
cheapest :: Natural.Type.Natural -> [ObjectId.ObjectId] -> GameState.GameState -> Set.Set ObjectId.ObjectId
cheapest count candidates gs = Set.fromList (List.genericTake count (List.sortOn (worthOf gs) candidates))

-- | The permanent worth most.
dearest :: NonEmpty.NonEmpty ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId
dearest candidates gs = Foldable.maximumBy (Ord.comparing (worthOf gs)) candidates

-- | The objects of those offered that `copier` would copy: once it is a copy,
-- none whose own copy ability would ask again (CR 707.5), since two that offer
-- each other (Mirror Image and Mocking Doppelganger) would never end.
ending :: ObjectId.ObjectId -> [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
ending copier candidates gs =
  let asks = Foldable.any (Replacement.copiesSubject . PrintedReplacement.effect) . PC.replacementEffects . flip Projection.View.copiableCharacteristics gs
      copied = Maybe.isJust (Game.lookupLayerOne copier gs >>= Game.copyStampOf)
   in if copied then filter (not . asks) candidates else candidates

-- | The permanent worth least, of those worth alike a tapped one before an
-- untapped one and `source`, whose own effect asks, last.
spared :: ObjectId.ObjectId -> NonEmpty.NonEmpty ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId
spared source candidates gs =
  let untapped oid = fmap Object.tapped (Game.lookupObject oid gs) == Just TapState.Untapped
   in Foldable.minimumBy (Ord.comparing (\oid -> (worthOf gs oid, oid == source, untapped oid))) candidates

-- | The object `pid` would rather take: their own card by 'leastWanted', any
-- other object by 'worth', no land among cards.
prized :: PlayerId.PlayerId -> NonEmpty.NonEmpty ObjectId.ObjectId -> GameState.GameState -> ObjectId.ObjectId
prized pid candidates gs =
  let carded oid = maybe False (\object -> Object.owner object == pid && Object.zone object /= Zone.Battlefield) (Game.lookupObject oid gs)
   in if Foldable.all carded candidates
        then NonEmpty.last (NonEmpty.head candidates :| leastWanted pid (NonEmpty.toList candidates) gs)
        else dearest candidates gs

-- | How many lands `pid` controls, and how many are in their hand.
landsOf :: PlayerId.PlayerId -> GameState.GameState -> (Integer, Integer)
landsOf pid gs =
  let count = toInteger . Foldable.length . filter (\oid -> isLand (Projection.project oid gs))
      controlled = filter (\oid -> Projection.View.controllerOf oid gs == Just pid) (Set.toList (GameState.battlefield gs))
   in (count controlled, count (Foldable.toList (Map.findWithDefault mempty pid (GameState.hand gs))))

-- | Whether a card is a land (CR 205.2a).
isLand :: PC.ProjectedCharacteristics -> Bool
isLand = Set.member CardType.Land . PC.cardTypes

-- | The cards in the order `pid` would give them up: a land beyond the sixth
-- first, a spell the lands in play and hand are far from casting early, and
-- the first three lands last.
leastWanted :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> [ObjectId.ObjectId]
leastWanted pid cards gs =
  let (out, held) = landsOf pid gs
      projected = fmap (\oid -> (oid, Projection.project oid gs)) cards
      (lands, spells) = List.partition (isLand . snd) projected
      -- Of the lands offered, each counts one more in play than the last.
      landed = zipWith (\n (oid, _) -> (land n, oid)) [out ..] lands
      land n
        | n < 3 = 100
        | n < 5 = 27
        | n < 6 = 15
        | otherwise = 1
      spell value
        | value <= out + held + 1 = 20 + 2 * value
        | otherwise = max 2 (20 - 4 * (value - out - held))
   in fmap snd (List.sortOn fst (landed <> fmap (\(oid, pc) -> (spell (Maybe.fromMaybe 0 (PC.manaValue pc)), oid)) spells))

-- | Whether `pid` would rather draw the card than the next one: a land until
-- five are in play and hand, a spell once three are and it is within two of
-- being cast.
wants :: PlayerId.PlayerId -> GameState.GameState -> ObjectId.ObjectId -> Bool
wants pid gs oid =
  let (out, held) = landsOf pid gs
      pc = Projection.project oid gs
   in if isLand pc
        then out + held < 5
        else out + held >= 3 && Maybe.fromMaybe 0 (PC.manaValue pc) <= out + held + 2

-- | The cards looked at parted (CR 701.22a, 701.25a): those not 'wants', then
-- the rest, the one wanted most on top.
sifted :: PlayerId.PlayerId -> [ObjectId.ObjectId] -> GameState.GameState -> ([ObjectId.ObjectId], [ObjectId.ObjectId])
sifted pid cards gs = let (kept, unwanted) = List.partition (wants pid gs) cards in (unwanted, reverse (leastWanted pid kept gs))
