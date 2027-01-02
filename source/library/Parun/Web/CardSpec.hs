{-# LANGUAGE Safe #-}

module Parun.Web.CardSpec where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ObjectViewSpec as ObjectViewSpec
import qualified Parun.Codec.PlayerViewSpec as PlayerViewSpec
import qualified Parun.Codec.ProjectedCharacteristicsSpec as ProjectedCharacteristicsSpec
import qualified Parun.Codec.SeatViewSpec as SeatViewSpec
import qualified Parun.Codec.TriggeredAbilitySourceSpec as TriggeredAbilitySourceSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.AffectedBy as AffectedBy
import qualified Parun.Types.AfterObjectTurn as AfterObjectTurn
import qualified Parun.Types.AfterTurn as AfterTurn
import qualified Parun.Types.AimedAt as AimedAt
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.DurationEvent as DurationEvent
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventExpiry as EventExpiry
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.Held as Held
import qualified Parun.Types.Layer as Layer
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.PaidExpiry as PaidExpiry
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseDirection as PhaseDirection
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.PlayerView as PlayerView
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacedEvent as ReplacedEvent
import qualified Parun.Types.RuleChange as RuleChange
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.StackedAbility as StackedAbility
import qualified Parun.Types.StepOfControllerOf as StepOfControllerOf
import qualified Parun.Types.StepOfSeats as StepOfSeats
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.UntapScope as UntapScope
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChange as ZoneChange
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Html as Html

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Web.Card" $ do
  let cast = ObjectId.MkObjectId 3
      spell = ObjectId.MkObjectId 4
      permanent = ObjectId.MkObjectId 5
      move departed object from to = LoggedEvent.logged EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed object from to) ProjectedCharacteristicsSpec.testCharacteristics))
      view = PlayerViewSpec.testView
      you = PlayerId.MkPlayerId 0
      them = PlayerId.MkPlayerId 1
      -- A move whose arrival the given seat owns.
      owned owner departed object from to =
        let snapshot = ObjectSnapshot.MkObjectSnapshot object ProjectedCharacteristicsSpec.testCharacteristics Nothing owner to to Set.empty
         in LoggedEvent.logged EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange departed object from to) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.arrived = Just snapshot})

  Spec.describe s "movedFrom" $ do
    Spec.it s "names the object a witnessed move left behind" $ do
      let seen = view {PlayerView.witnessed = [move cast spell Zone.Hand Zone.Stack, move spell permanent Zone.Stack Zone.Battlefield]}
      Spec.assertEqWith s "spell" (Web.Card.movedFrom seen spell) [cast]
      Spec.assertEqWith s "permanent" (Web.Card.movedFrom seen permanent) [spell]
      Spec.assertEqWith s "first" (Web.Card.movedFrom seen cast) []

    Spec.it s "reads last turn's log too" $ do
      let seen = view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = [move cast spell Zone.Hand Zone.Stack]}
      Spec.assertEq s (Web.Card.movedFrom seen spell) [cast]

    Spec.it s "names nothing for a move the seat did not witness" $ do
      Spec.assertEq s (Web.Card.movedFrom view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = []} spell) []

    Spec.it s "CR 701.42a names every card a meld put onto the battlefield as one permanent" $ do
      let melding = LoggedEvent.logged EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange cast permanent Zone.Battlefield Zone.Battlefield) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.otherDepartures = Seq.fromList [spell]})
      Spec.assertEq s (Web.Card.movedFrom view {PlayerView.witnessed = [melding], PlayerView.witnessedLastTurn = []} permanent) [cast, spell]

    Spec.it s "CR 713.8 names the melded permanent behind each card it splits into" $ do
      let split = LoggedEvent.logged EventGroup.first (GameEvent.Moved (Moved.moved (ZoneChange.MkZoneChange permanent cast Zone.Battlefield Zone.Graveyard) ProjectedCharacteristicsSpec.testCharacteristics) {Moved.otherArrivals = Seq.fromList [spell]})
          seen = view {PlayerView.witnessed = [split], PlayerView.witnessedLastTurn = []}
      Spec.assertEqWith s "first" (Web.Card.movedFrom seen cast) [permanent]
      Spec.assertEqWith s "other" (Web.Card.movedFrom seen spell) [permanent]

  Spec.describe s "zoneTraffic" $ do
    let drawn = ObjectId.MkObjectId 6
        died = ObjectId.MkObjectId 7
        seen =
          view
            { PlayerView.witnessed = [owned you cast drawn Zone.Library Zone.Hand, owned you permanent died Zone.Battlefield Zone.Graveyard, owned them spell permanent Zone.Library Zone.Hand],
              PlayerView.witnessedLastTurn = []
            }
    Spec.it s "names what left the seat's zone as what it became" $ do
      Spec.assertEq s (snd (Web.Card.zoneTraffic seen you Zone.Library)) [drawn]

    Spec.it s "names what reached the seat's zone as what it was and what it became" $ do
      Spec.assertEq s (fst (Web.Card.zoneTraffic seen you Zone.Graveyard)) [(permanent, died)]

    Spec.it s "keeps to the seat that owns the card" $ do
      Spec.assertEqWith s "theirs" (Web.Card.zoneTraffic seen them Zone.Library) ([], [permanent])
      Spec.assertEqWith s "nothing else" (Web.Card.zoneTraffic seen you Zone.Exile) ([], [])

  Spec.describe s "objectData" $ do
    let attr name value = Attribute.MkProperty (Text.pack name) (Text.pack value) :: Attribute.Attribute ()
        named oid = ObjectViewSpec.hidden {ObjectView.object = oid}
        attacker = ObjectId.MkObjectId 8
        blocker = ObjectId.MkObjectId 9
        walker = ObjectId.MkObjectId 10
        quiet = view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = []}
    Spec.it s "names what a stack item targets, players by seat" $ do
      let item = (named spell) {ObjectView.targets = [Recipient.ToCreature permanent, Recipient.ToPlayer them]}
      Spec.assertEq s (Web.Card.objectData quiet item) [attr "data-object" "4", attr "data-targets" "5 p1"]

    Spec.it s "names what an attacker attacks and what a blocker blocks" $ do
      let combat = quiet {PlayerView.attackers = Map.fromList [(attacker, AttackTarget.OfPlayer them), (walker, AttackTarget.OfPlaneswalker permanent)], PlayerView.blockers = Map.singleton attacker (Set.singleton blocker)}
      Spec.assertEqWith s "attacker" (Web.Card.objectData combat (named attacker)) [attr "data-object" "8", attr "data-attacks" "p1"]
      Spec.assertEqWith s "planeswalker" (Web.Card.objectData combat (named walker)) [attr "data-object" "10", attr "data-attacks" "5"]
      Spec.assertEqWith s "blocker" (Web.Card.objectData combat (named blocker)) [attr "data-object" "9", attr "data-blocks" "8"]

    Spec.it s "CR 406.3 names a card back and what a witnessed move left behind as it" $ do
      let back = (named permanent) {ObjectView.characteristics = Nothing, ObjectView.face = Nothing}
          exiled = quiet {PlayerView.witnessed = [move spell permanent Zone.Battlefield Zone.Exile]}
          rendered = Html.toText (Web.Card.tile (Naming.MkNaming Map.empty) exiled (Web.Card.MkCue [] () Nothing Nothing []) back)
      Spec.assertBool s (Text.isInfixOf (Text.pack "class=\"card back") rendered) "the tile is a back"
      Spec.assertBool s (Text.isInfixOf (Text.pack "data-object=\"5\"") rendered) "it names its object"
      Spec.assertBool s (Text.isInfixOf (Text.pack "data-from=\"4\"") rendered) "it names what it was"

  -- The view's reader is seat 0, and turn 3 is seat 1's.
  Spec.describe s "affected" $ do
    let entry source layers = AffectedBy.MkAffectedBy source (Just (CardName.MkCardName (Text.pack "Giant Growth"))) (Set.fromList layers) Set.empty Set.empty
        seated = view {PlayerView.seats = fmap (\pid -> SeatViewSpec.testSeat {SeatView.player = pid}) [you, them, PlayerId.MkPlayerId 2]}
        lines' entries = Web.Card.affected (Naming.MkNaming Map.empty) seated ObjectViewSpec.hidden {ObjectView.object = permanent, ObjectView.affectedBy = Seq.fromList entries}
        lasts expiry said = Spec.assertEqWith s (show expiry) (lines' [entry (Just spell) [Layer.Copy] (Just expiry)]) [Text.pack ("Affected by Giant Growth: copy (" <> said <> ")")]
        after = AfterTurn.MkAfterTurn
        condition = Condition.All []
        while = Expiry.While . While.MkWhile you condition Nothing
        atUpkeep seats = Expiry.AtStepOf . StepOfSeats.MkStepOfSeats (Phase.Beginning BeginningStep.Upkeep) (Set.fromList seats)
    Spec.it s "CR 613.1 names each kind of change once, in layer order" $
      Spec.assertEq
        s
        (lines' [entry (Just spell) [minBound .. maxBound] Nothing])
        [Text.pack "Affected by Giant Growth: intensity, copy, control, text, type, color, abilities, power and toughness, rules"]
    Spec.it s "CR 611.2a says how long an effect lasts, to its reader" $ do
      lasts Expiry.AtCleanup "until end of turn"
      lasts Expiry.Never "for the rest of the game"
      lasts (Expiry.Perpetual EventGroup.first) "perpetually"
      lasts (while WhileLimit.Unlimited) "for as long as its condition holds"
      lasts (while WhileLimit.UntilEndOfTurn) "until end of turn, for as long as its condition holds"
      lasts (Expiry.AtTurnOf you) "until your next turn"
      lasts (Expiry.AtTurnOf them) "until Player 2's next turn"
      lasts (atUpkeep [them] Nothing) "until Player 2's next upkeep"
      lasts (atUpkeep [you, them, PlayerId.MkPlayerId 2] Nothing) "until the next upkeep"
      lasts (atUpkeep [you, them] Nothing) "until the next upkeep of you and Player 2"
      lasts (Expiry.AtStepOfControllerOf (StepOfControllerOf.MkStepOfControllerOf (Phase.Beginning BeginningStep.Untap) permanent)) "until its controller's next untap step"
      lasts (Expiry.AtEndOfTurnOf (after (Just you) 3)) "until the end of your next turn"
      lasts (Expiry.AtEndOfTurnOf (after Nothing 3)) "until the end of the next turn"
      lasts (Expiry.AtEndOfTurnOf (after (Just them) 2)) "until end of turn"
      lasts (Expiry.DuringTurnOf (after (Just them) 3)) "during Player 2's next turn"
      lasts (Expiry.DuringTurnOf (after (Just them) 1)) "until end of turn"
      lasts (Expiry.DuringUntapStepOf them) "during Player 2's next untap step"
      lasts (Expiry.DuringTurnOfControllerOf (AfterObjectTurn.MkAfterObjectTurn permanent 3)) "during its controller's next turn"
      lasts (Expiry.DuringCombatPhaseOfControllerOf permanent) "during its controller's next combat phase"
      lasts (Expiry.DuringAddedCombatPhase 1) "during that extra combat phase"
      lasts (Expiry.AtEndOf PhaseSelector.CombatPhase) "until end of combat"
      lasts (Expiry.AtEndOfCombatOn (after (Just you) 3)) "until end of combat on your next turn"
      lasts (Expiry.WhenPaid (PaidExpiry.MkPaidExpiry you (Just (Cost.MkCost Nothing [])) cast Nothing)) "until you pay to end it"
      lasts (Expiry.WhenPaid (PaidExpiry.MkPaidExpiry them (Just (Cost.MkCost Nothing [])) cast Nothing)) "until Player 2 pays to end it"
      lasts (Expiry.WhenUsed Nothing WhileLimit.UntilEndOfTurn) "until it is used or the turn ends"
      lasts (Expiry.WhenUsed Nothing WhileLimit.Unlimited) "until it is used"
      lasts (Expiry.Held (Held.MkHeld (Set.singleton permanent) True Expiry.AtCleanup)) "for as long as object 5 stays tapped"
      lasts (Expiry.OnEvent (EventExpiry.MkEventExpiry you DurationEvent.SourceExiledCard WhileLimit.Unlimited)) "until its event happens"
    Spec.it s "CR 613.11 says each rule changed, after the layers" $ do
      let ruled changes = (entry (Just spell) [] Nothing) {AffectedBy.rules = Set.fromList changes}
          says changes said = Spec.assertEqWith s (show changes) (lines' [ruled changes]) [Text.pack ("Affected by Giant Growth: " <> said)]
          forbids what = says [RuleChange.Prohibited what]
          aimed whom kinds = RuleChange.CannotAttack . Just . AimedAt.MkAimedAt whom (Set.fromList kinds)
      forbids Prohibition.Activate "its activated abilities can't be activated"
      forbids Prohibition.Block "can't block"
      forbids Prohibition.Counters "can't have counters put on it"
      forbids (Prohibition.EnterFrom Zone.Exile) "can't enter the battlefield from exile"
      forbids (Prohibition.Phase PhaseDirection.In) "can't phase in"
      forbids (Prohibition.Phase PhaseDirection.Out) "can't phase out"
      forbids Prohibition.Regenerate "can't be regenerated"
      forbids Prohibition.Sacrifice "can't be sacrificed"
      forbids Prohibition.TapExceptAttacking "can't become tapped except by attacking"
      forbids Prohibition.TurnFaceUp "can't be turned face up"
      forbids (Prohibition.Untap UntapScope.UntapStep) "doesn't untap in its controller's untap step"
      forbids (Prohibition.Untap UntapScope.WholeUntapStep) "doesn't untap"
      forbids (Prohibition.Untap UntapScope.AnyUntap) "can't become untapped"
      says [RuleChange.CannotAttack Nothing, RuleChange.Prohibited Prohibition.Block] "can't block, can't attack"
      says [aimed (AimedPlayers.BoundPlayer you) [minBound .. maxBound] Nothing] "can't attack you or your planeswalkers or battles you protect"
      says [aimed (AimedPlayers.BoundPlayer them) [AttackTargetKind.OfBattle] Nothing] "can't attack battles Player 2 protects"
      says [aimed (AimedPlayers.Scoped (PlayerScope.Related PlayerRelation.AnyPlayer)) [AttackTargetKind.OfPlaneswalker, AttackTargetKind.OfBattle] (Just Filter.IsSource)] "can't attack certain planeswalkers or certain battles"
      says [RuleChange.MustAttack Nothing] "must attack"
      says [RuleChange.MustBeBlocked Nothing, RuleChange.MustBlock Nothing] "must block, must be blocked"
      says [RuleChange.Replaced ReplacedEvent.Damage] "damage to it is replaced or prevented"
      says [RuleChange.Replaced ReplacedEvent.Destruction] "its destruction is replaced"
      says [RuleChange.Replaced ReplacedEvent.TappedForMana] "the mana it makes is replaced"
      says [RuleChange.Replaced (ReplacedEvent.ZoneChange Nothing)] "its change of zone is replaced"
      says [RuleChange.Replaced (ReplacedEvent.ZoneChange (Just Zone.Graveyard))] "its move to a graveyard is replaced"
      says [RuleChange.Replaced (ReplacedEvent.ZoneChange (Just Zone.Exile))] "its move to exile is replaced"
      Spec.assertEqWith s "after a layer" (lines' [(ruled [RuleChange.MustAttack Nothing]) {AffectedBy.layers = Set.singleton Layer.Control}]) [Text.pack "Affected by Giant Growth: control, must attack"]
      Spec.assertEqWith s "joined" (lines' [ruled [RuleChange.MustAttack Nothing], ruled [RuleChange.MustBlock Nothing]]) [Text.pack "Affected by Giant Growth: must attack, must block"]
    Spec.it s "CR 603.7 says a delayed trigger on a line of its own, and the step it waits for" $ do
      let waiting = (entry (Just spell) [] Nothing) {AffectedBy.triggers = Set.singleton Nothing}
          at seats = waiting {AffectedBy.triggers = Set.singleton (Just (StepOfSeats.MkStepOfSeats (Phase.Ending EndingStep.EndStep) (Set.fromList seats) Nothing))}
      Spec.assertEqWith s "any player's" (lines' [at [you, them, PlayerId.MkPlayerId 2]]) [Text.pack "Delayed trigger from Giant Growth (at the next end step)"]
      Spec.assertEqWith s "the reader's" (lines' [at [you]]) [Text.pack "Delayed trigger from Giant Growth (at your next end step)"]
      Spec.assertEqWith s "another's" (lines' [at [them]]) [Text.pack "Delayed trigger from Giant Growth (at Player 2's next end step)"]
      Spec.assertEqWith s "no step" (lines' [waiting]) [Text.pack "Delayed trigger from Giant Growth"]
      Spec.assertEqWith s "beside a layer" (lines' [waiting {AffectedBy.layers = Set.singleton Layer.Control}]) [Text.pack "Affected by Giant Growth: control", Text.pack "Delayed trigger from Giant Growth"]
      Spec.assertEqWith s "joined" (lines' [waiting, at [you]]) [Text.pack "Delayed trigger from Giant Growth", Text.pack "Delayed trigger from Giant Growth (at your next end step)"]
    Spec.it s "joins one source's effects that last alike, and never two hidden sources'" $ do
      let perpetual = Expiry.Perpetual . EventGroup.MkEventGroup
          hidden layers = AffectedBy.MkAffectedBy Nothing Nothing (Set.fromList layers) Set.empty Set.empty Nothing
      Spec.assertEqWith s "one ability twice" (lines' [entry (Just spell) [Layer.ModifyPT] (Just (perpetual 7)), entry (Just spell) [Layer.Color] (Just (perpetual 9))]) [Text.pack "Affected by Giant Growth: color, power and toughness (perpetually)"]
      Spec.assertEqWith s "two cards of a name" (lines' [entry (Just spell) [Layer.Color] Nothing, entry (Just cast) [Layer.Color] Nothing]) (replicate 2 (Text.pack "Affected by Giant Growth: color"))
      Spec.assertEqWith s "two hidden cards" (lines' [hidden [Layer.Color], hidden [Layer.Color]]) (replicate 2 (Text.pack "Affected by a hidden card: color"))

  -- The page folds the badges a tile's foot has no room for, so what reads the
  -- tile aloud, and the sheet, say each of them.
  Spec.it s "a tile read aloud, and its sheet, say what its badges do" $ do
    let naming = Naming.MkNaming Map.empty
        spoken = Text.splitOn (Text.pack ", ") . Html.spoken . Web.Card.tile naming fought (Web.Card.MkCue [] () Nothing Nothing [])
        says o words' = Spec.assertEqWith s (show words') (filter (\w -> Foldable.notElem (Text.pack w) (spoken o)) words') []
        named oid name = ObjectViewSpec.hidden {ObjectView.object = oid, ObjectView.characteristics = Just ProjectedCharacteristicsSpec.testCharacteristics {ProjectedCharacteristics.names = Set.singleton (CardName.MkCardName (Text.pack name))}}
        attacker =
          (named permanent "Bear")
            { ObjectView.damage = 1,
              ObjectView.counters = Map.fromList [(CounterKind.PlusOnePlusOne, 2), (CounterKind.Stun, 1)],
              ObjectView.designations = Set.singleton Designation.Monstrous
            }
        walker =
          ObjectViewSpec.hidden
            { ObjectView.object = cast,
              ObjectView.characteristics = Just ProjectedCharacteristicsSpec.testCharacteristics {ProjectedCharacteristics.loyalty = Just (Loyalty.Literal 3)},
              ObjectView.counters = Map.fromList [(CounterKind.Loyalty, 5), (CounterKind.Stun, 2)]
            }
        aimed = (named spell "Shock") {ObjectView.targets = [Recipient.ToCreature permanent]}
        fought =
          view
            { PlayerView.battlefield = [attacker, named cast "Jace"],
              PlayerView.stack = [aimed],
              PlayerView.attackers = Map.singleton permanent (AttackTarget.OfPlaneswalker cast)
            }
    says attacker ["attacking Jace", "targeted by Shock", "Monstrous", "1 damage", "2 +1/+1 counters", "1 stun counter"]
    -- The corner's number is its counters (CR 306.5c), so they are said once.
    says walker ["loyalty 5", "2 stun counters"]
    Spec.assertEqWith s "its loyalty once" (filter (Text.isInfixOf (Text.pack "loyalty")) (spoken walker)) [Text.pack "loyalty 5"]
    let sheet = Web.Card.status False naming Map.empty fought attacker
    Spec.assertEqWith s "the sheet" (filter (\w -> Foldable.notElem (Text.pack w) sheet) ["Attacking Jace", "Targeted by Shock", "Monstrous"]) []
  Spec.it s "a tracker is one mark, naming its places in order" $ do
    let tracked = ObjectViewSpec.hidden {ObjectView.tracker = Map.fromList [(TrackerPlace.Worded (Text.pack "instant"), 1), (TrackerPlace.Numbered 7, 1), (TrackerPlace.Numbered 0, 2)]}
    Spec.assertEqWith s "the label, and the sheet's line" (Web.Card.marked (Naming.MkNaming Map.empty) tracked) [("Tracker: 0 \215\&2, 7, instant", "Marked on its printed tracker: 0 \215\&2, 7, instant")]
    let counted = ObjectViewSpec.hidden {ObjectView.tracker = Map.singleton (TrackerPlace.OfPlayer (PlayerId.MkPlayerId 0)) 4}
    Spec.assertEqWith s "a player's place is named by its player" (Web.Card.marked (Naming.MkNaming (Map.singleton (PlayerId.MkPlayerId 0) (Text.pack "Alice"))) counted) [("Tracker: Alice \215\&4", "Marked on its printed tracker: Alice \215\&4")]

  Spec.describe s "artName" $ do
    let quiet = view {PlayerView.witnessed = [], PlayerView.witnessedLastTurn = []}
        card = ObjectViewSpec.hidden {ObjectView.object = permanent, ObjectView.characteristics = Just ProjectedCharacteristicsSpec.testCharacteristics}
        faceDown = card {ObjectView.characteristics = Just ProjectedCharacteristicsSpec.testCharacteristics {ProjectedCharacteristics.names = Set.empty}}
        ability source = ObjectViewSpec.hidden {ObjectView.object = spell, ObjectView.ability = Just (AbilityView.MkAbilityView source Nothing (Just (StackedAbility.Triggered TriggeredAbilitySourceSpec.ability)))}
        drawn o = Text.isInfixOf (Text.pack "<svg class=\"art\"") (Html.toText (Web.Card.tile (Naming.MkNaming Map.empty) quiet (Web.Card.MkCue [] () Nothing Nothing []) o))
    Spec.it s "draws a card by its name" $ do
      Spec.assertEqWith s "name" (Web.Card.artName quiet card) (Just (Text.pack "Test Creature"))
      Spec.assertBool s (drawn card) "the tile draws it"

    Spec.it s "CR 708.2a draws nothing for a card the seat cannot name" $ do
      Spec.assertEqWith s "hidden" (Web.Card.artName quiet ObjectViewSpec.hidden) Nothing
      Spec.assertEqWith s "face down" (Web.Card.artName quiet faceDown) Nothing
      Spec.assertBool s (not (drawn faceDown)) "the tile draws nothing"

    Spec.it s "draws an ability by its source's name" $ do
      Spec.assertEqWith s "on the battlefield" (Web.Card.artName quiet {PlayerView.battlefield = [card]} (ability (Just permanent))) (Just (Text.pack "Test Creature"))
      Spec.assertEqWith s "unknown" (Web.Card.artName quiet (ability (Just permanent))) Nothing
      Spec.assertEqWith s "inherent" (Web.Card.artName quiet (ability Nothing)) Nothing
      Spec.assertEqWith s "hidden, to a seat shown it" (Web.Card.artName quiet (ObjectViewSpec.hidden {ObjectView.ability = Just (AbilityView.MkAbilityView Nothing (Just (CardName.MkCardName (Text.pack "Test Creature"))) Nothing)})) (Just (Text.pack "Test Creature"))
