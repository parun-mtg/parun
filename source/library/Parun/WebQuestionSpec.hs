{-# LANGUAGE GADTs #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Web.Question and Parun.Web.Board: a line protocol request as a
-- page, and the reply its taps build, from requests the engine makes.
module Parun.WebQuestionSpec where

import qualified Control.Concurrent.MVar as MVar
import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Control.Monad.Trans.State.Strict as State
import qualified Data.ByteString as ByteString
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Either as Either
import qualified Data.Foldable as Foldable
import qualified Data.IORef as IORef
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Codec.ManaType as Codec.ManaType
import qualified Parun.Codec.Reply as Codec.Reply
import qualified Parun.CrewSpec as CrewSpec
import qualified Parun.Engine.Action as Engine.Action
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Combat as Engine.Combat
import qualified Parun.Engine.Departure as Departure
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Event.Destruction as Event
import qualified Parun.Engine.Event.Record as Event
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Keyword as Engine.Keyword
import qualified Parun.Engine.Limit as Limit
import qualified Parun.Engine.Mana as Mana
import qualified Parun.Engine.PlayerView as PlayerView
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Common as Resolve.Common
import qualified Parun.Engine.Resolve.Effect as Resolve.Effect
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Engine.Subtype as Engine.Subtype
import qualified Parun.Exceptions.InvalidCorpus as InvalidCorpus
import qualified Parun.Exceptions.PlayedThrough as PlayedThrough
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Interpreter as Interpreter
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.ManaSourceSpec as ManaSourceSpec
import qualified Parun.Play.Offer as Offer
import qualified Parun.Play.Protocol as Protocol
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Wording as Wording
import qualified Parun.Registry as Registry
import qualified Parun.Scenario as Scenario
import qualified Parun.Scenario.Load as Load
import qualified Parun.Scenario.Prompt as Scenario.Prompt
import qualified Parun.Scenario.PromptOffer as PromptOffer
import qualified Parun.ShortcutSpec as ShortcutSpec
import qualified Parun.Slug as Slug
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.AbilityView as AbilityView
import qualified Parun.Types.Action as Action
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.Answerer as Answerer
import qualified Parun.Types.AnyNumberOf as AnyNumberOf
import qualified Parun.Types.Asked as Asked
import qualified Parun.Types.AttackTarget as AttackTarget
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Bookkeeping as Bookkeeping
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastFromZone as CastFromZone
import qualified Parun.Types.CheckAnswer as CheckAnswer
import qualified Parun.Types.CoinFace as CoinFace
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Combat as Combat
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.CommandZoneDecision as CommandZoneDecision
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.CostStep as CostStep
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterKindFor as CounterKindFor
import qualified Parun.Types.CounterSpread as CounterSpread
import qualified Parun.Types.CountersFromPermanents as CountersFromPermanents
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Daytime as Daytime
import qualified Parun.Types.Decider as Decider
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Departure as Departure.Type
import qualified Parun.Types.Dividing as Dividing
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Drew as Drew
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.FaceDownReason as FaceDownReason
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.GraveyardArrangement as GraveyardArrangement
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordInstance as KeywordInstance
import qualified Parun.Types.Limits as Limits
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.Looked as Looked
import qualified Parun.Types.Mana as Mana.Type
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaRestriction as ManaRestriction
import qualified Parun.Types.ManaRetention as ManaRetention
import qualified Parun.Types.ManaSpending as ManaSpending
import qualified Parun.Types.ManaSubstitute as ManaSubstitute
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.MatchScope as MatchScope
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MoveSpread as MoveSpread
import qualified Parun.Types.MulliganOffer as MulliganOffer
import qualified Parun.Types.NameReading as NameReading
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.NewWord as NewWord
import qualified Parun.Types.Object as Object
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectView as ObjectView
import qualified Parun.Types.OpenThrow as OpenThrow
import qualified Parun.Types.OptionalCostSource as OptionalCostSource
import qualified Parun.Types.OutsideCard as OutsideCard
import qualified Parun.Types.PayOffer as PayOffer
import qualified Parun.Types.PaymentDecision as PaymentDecision
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.PermissionPool as PermissionPool
import qualified Parun.Types.PermissionVerb as PermissionVerb
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhasedOut as PhasedOut
import qualified Parun.Types.PlanarDieFace as PlanarDieFace
import qualified Parun.Types.PlanarDieRolled as PlanarDieRolled
import qualified Parun.Types.PlanarRollCause as PlanarRollCause
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerView as PlayerView.Type
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.PromptKind as PromptKind
import qualified Parun.Types.Prototype as Prototype
import qualified Parun.Types.Question as Question
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.Regenerability as Regenerability
import qualified Parun.Types.ReplacementEntry as ReplacementEntry
import qualified Parun.Types.Reply as R
import qualified Parun.Types.Request as Request
import qualified Parun.Types.RerolledDie as RerolledDie
import qualified Parun.Types.Response as Response
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.RevealCause as RevealCause
import qualified Parun.Types.RevealWindow as RevealWindow
import qualified Parun.Types.Revealed as Revealed
import qualified Parun.Types.RollShift as RollShift
import qualified Parun.Types.RoomHalf as RoomHalf
import qualified Parun.Types.RuleAbilities as RuleAbilities
import qualified Parun.Types.ScenarioFailure as Failure
import qualified Parun.Types.Scratch as Scratch
import qualified Parun.Types.SeatSide as SeatSide
import qualified Parun.Types.SeatView as SeatView
import qualified Parun.Types.Settle as Settle
import qualified Parun.Types.ShortcutAnswer as ShortcutAnswer
import qualified Parun.Types.ShortcutPass as ShortcutPass
import qualified Parun.Types.ShortcutPoint as ShortcutPoint
import qualified Parun.Types.ShortcutProposal as ShortcutProposal
import qualified Parun.Types.ShortcutRepeat as ShortcutRepeat
import qualified Parun.Types.ShortcutStep as ShortcutStep
import qualified Parun.Types.Sickness as Sickness
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.Stop as Stop
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.SubtypeFamily as SubtypeFamily
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TeamId as TeamId
import qualified Parun.Types.Teams as Teams
import qualified Parun.Types.TextWord as TextWord
import qualified Parun.Types.ThrowResult as ThrowResult
import qualified Parun.Types.ThrownBeside as ThrownBeside
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Tracker as Tracker
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Viewpoint as Viewpoint
import qualified Parun.Types.WhichCounters as WhichCounters
import qualified Parun.Types.WordFamily as WordFamily
import qualified Parun.Types.Zone as Zone
import qualified Parun.Web.Board as Board
import qualified Parun.Web.Card as Card
import qualified Parun.Web.Catalog as Catalog
import qualified Parun.Web.Change as Change
import qualified Parun.Web.Diff as Diff
import qualified Parun.Web.Ending as Ending
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Log as Log
import qualified Parun.Web.Mana as Web.Mana
import qualified Parun.Web.Patch as Patch
import qualified Parun.Web.Printed as Printed
import qualified Parun.Web.Question as Question.Web
import qualified Parun.Web.Replay as Replay
import qualified Parun.Web.Seat as Seat
import qualified Parun.Web.Side as Side
import qualified Parun.Web.Stops as Stops

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "WebQuestion" $ do
  Spec.it s "a priority offering a land in hand rings it for a double tap or a drag, and its sheet, to play, with no button in the prompt" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, gs) = S.addObjectIn Zone.Hand mountain S.alice (inMain (Setup.emptyGame S.bothPlayers))
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Play land Nothing])
        view = Question.Web.view Wording.unnamed request Question.Web.blank
        page = Html.toText view
        tap label = Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
        played = Html.search isCard view >>= \path -> Html.handler (Text.pack "cast") path view
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button class=\"primary\" type=\"button\" data-pending=\"Passing\x2026\">Pass</button>") page) "pass"
    Spec.assertEqWith s "a double tap" (fmap (\event -> Question.Web.step Wording.unnamed request Set.empty event Text.empty) played) (Just (Question.Web.MkReplied (R.Number 1)))
    Spec.assertEqWith s "no button" (tap "Play Mountain") Nothing
    Spec.assertEqWith s "skip" (fmap (\event -> Question.Web.step Wording.unnamed request Set.empty event Text.empty) (tap "End turn")) (Just (Question.Web.MkReplied (R.Number 0)))
    Spec.assertEqWith s "not automatic" (Question.Web.automatic Stops.standard request) Nothing
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button class=\"turn\" type=\"button\" aria-keyshortcuts=\"E\" data-pending=\"Passing\x2026\">End turn</button>") page) "E ends the turn, a button in the turn's colour"
    -- The hand's Mountain is lit, since the seat may play it, and tapping it reads it.
    Spec.assertBool s (Text.isInfixOf (Text.pack "<section class=\"hand\"") page) "hand"
    Spec.assertBool s (Text.isInfixOf (Text.pack "class=\"card c-land playable reads\"") page) "playable"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"type\">Land</span><span class=\"keywords\"></span>") page) "a land's tile has a spell's lines"
    Spec.assertEqWith s "a card in hand is tapped to read it" (Html.search isCard view >>= \path -> Html.handler (Text.pack "click") path view) (Just (Question.Web.MkRead land))
    -- Reading it opens its sheet, whose button plays it.
    let reading = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.reading = Just (Card.MkReading land (Card.unprinted [Text.pack "({T}: Add {R}.)"]) True Nothing)}
        sheet = Html.search (Text.isPrefixOf (Text.pack "<section class=\"sheet") . Html.toText) reading
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"ms\" title=\"{R}\" role=\"img\" aria-label=\"red\"><svg viewBox=\"0 0 32 32\" aria-hidden=\"true\"><circle class=\"bg-r\" cx=\"16\" cy=\"16\" r=\"16\"></circle><use class=\"fg-r\" href=\"#ms-r\"") (Html.toText reading)) "oracle"
    let action = do
          at <- sheet
          inner <- Html.at at reading
          path <- Html.labelled (Text.pack "button") (Text.pack "Play Mountain") inner
          Html.handler (Text.pack "click") (at <> path) reading
    Spec.assertEqWith s "sheet action" action (Just (Question.Web.MkAnswer (R.Number 1)))
    -- The card tapped or previewed opens its sheet beside the side column.
    let previewed = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.reading = Just (Card.MkReading land [] False Nothing)}
        column html = maybe Text.empty Html.toText (Html.search (Text.isPrefixOf (Text.pack "<aside class=\"side\"") . Html.toText) html >>= \path -> Html.at path html)
        headed = Text.pack "<section class=\"sheet c-land\"><header><h2>Mountain</h2>"
    Spec.assertBool s (Text.isInfixOf headed (Html.toText reading) && not (Text.isInfixOf headed (column reading))) "the card tapped, outside the column"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<div class=\"sheet-backdrop peek\"") (Html.toText previewed)) "the card previewed, shown"
    -- The seat's zones are chips by their icons, named aloud; its turn too.
    Spec.assertBool s (Text.isInfixOf (Text.pack "title=\"Cards in hand\"><span class=\"k\"><svg class=\"icon\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><use href=\"#ui-hand\"></use></svg><span class=\"sr-only\">Hand</span></span>1</span>") page) "Hand 1"
    Spec.assertBool s (Text.isInfixOf (Text.pack "title=\"Cards in library\"><span class=\"k\"><svg class=\"icon\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><use href=\"#ui-library\"></use></svg><span class=\"sr-only\">Library</span></span>0</span>") page) "Library 0"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"count turn\" title=\"Whose turn it is: the active player (CR 102.1)\" role=\"img\" aria-label=\"Your turn\"><span class=\"k\"><svg class=\"icon\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><use href=\"#ui-active\"></use></svg></span></span>") page) "your turn"

  Spec.it s "CR 106.4 a mana pool draws each type once with its count, in the seat's header and in the unspent reminder" $ do
    let page units = Question.Web.view Wording.unnamed (requestFor (Mana.setPool S.alice (Mana.Type.MkMana units) (inMain (Setup.emptyGame S.bothPlayers))) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) Question.Web.blank
        -- The text of the elements of this class, a drawn symbol by its title.
        drawn cls units =
          let shown html = case html of
                Html.MkText t -> t
                Html.MkElement node -> case Html.propertyOf (Text.pack "title") node of
                  Just title | Text.isPrefixOf (Text.pack "{") title -> title
                  _ -> foldMap shown (Html.childList (Html.children node))
           in within cls (page units) shown
        said cls units = within cls (page units) Html.spoken
        within cls html f = do
          tag <- fmap Text.pack ["div", "p"]
          found@(Html.MkElement node) <- Html.elements tag html
          Monad.guard (Html.propertyOf (Text.pack "class") node == Just (Text.pack cls))
          pure (f found)
        reminder pool = [Text.pack ("You have " <> pool <> " unspent. It empties when this phase ends.")]
        of' = ManaUnit.plain . ManaType.Colored
        mixed = [of' Color.Green, of' Color.Blue, of' Color.Green, of' Color.Blue, of' Color.Blue, ManaUnit.plain ManaType.Colorless]
        single = [of' Color.Red]
        restricted = [of' Color.Green, (of' Color.Green) {ManaUnit.restrictions = Set.singleton (ManaRestriction.onlyCasts (Filter.Type.And []))}]
    Spec.assertEqWith s "the header, by type" (drawn "pool" mixed) [Text.pack "Pool{U}\x00d7\&3 {G}\x00d7\&2 {C}"]
    Spec.assertEqWith s "the reminder, by type" (drawn "nudge" mixed) (reminder "{U}\x00d7\&3 {G}\x00d7\&2 {C}")
    Spec.assertEqWith s "the reminder, aloud" (said "nudge" mixed) (reminder "3 blue, 2 green, 1 colorless")
    Spec.assertEqWith s "one mana, no count" (drawn "pool" single, drawn "nudge" single) ([Text.pack "Pool{R}"], reminder "{R}")
    Spec.assertEqWith s "a restricted unit counts with the rest" (drawn "pool" restricted, drawn "nudge" restricted) ([Text.pack "Pool{G}\x00d7\&2"], reminder "{G}\x00d7\&2")

  Spec.it s "CR 702.21a a permanent's sheet lists a keyword too long for its tile" $ do
    dragon <- S.printingOf s registry "Archive Dragon"
    let (oid, gs) = S.addPermanent dragon S.alice (Setup.emptyGame S.bothPlayers)
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        board = Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank)
        reading = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.reading = Just (Card.MkReading oid [] True Nothing)}
        sheet = maybe Text.empty Html.toText (Html.search (Text.isPrefixOf (Text.pack "<section class=\"sheet") . Html.toText) reading >>= (\x -> Html.at x reading))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Keyword abilities: Flying, Ward <span class=\"ms ms-generic\" title=\"{2}\"") sheet) "the sheet lists ward"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "Ward {2}") board)) "the tile leaves it out"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"type\">Dragon Wizard</span><span class=\"keywords\">Flying</span>") board) "the tile's keywords are a line of their own, under its type"

  Spec.it s "CR 601.2d a division starts one to each target and the rest to the first, and reads as the engine's" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (a, g1) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
        (b, g2) = S.addPermanent bears S.bob g1
        (source, gs) = S.addPermanent bears S.alice g2
        prompt = Prompt.ChooseDivision (Decider.MkDecider S.alice) S.alice source (Dividing.Total 3) (NonEmpty.fromList [Recipient.ToCreature a, Recipient.ToCreature b])
        request = requestFor gs prompt
    Spec.assertEqWith s "one each, the rest first" (Question.Web.initial request) (Set.fromList [(0, 1), (1, 0)])
    Spec.assertEqWith s "the reply" (answered prompt request (Question.Web.initial request)) (Right (Map.fromList [(Recipient.ToCreature a, 2), (Recipient.ToCreature b, 1)]))
    Spec.assertBool s (Text.isInfixOf (Text.pack "class=\"amount-row\"") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank))) "a row per target"
    -- A withdrawal, where the question carries one, is a Cancel answering it
    -- (CR 734.1).
    let withdrawal = R.Array []
        withdrawing = request {Request.question = (Request.question request) {Question.withdraw = Just withdrawal}}
        cancel = let view = Question.Web.view Wording.unnamed withdrawing Question.Web.blank in Html.labelled (Text.pack "button") (Text.pack "Cancel") view >>= \path -> Html.handler (Text.pack "click") path view
    Spec.assertEqWith s "Cancel withdraws" cancel (Just (Question.Web.MkAnswer withdrawal))
    Spec.assertBool s (not (Text.isInfixOf (Text.pack ">Cancel</button>") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank)))) "no Cancel without a withdrawal"
    -- The board updating mid-choice, the question asked again, keeps the
    -- split made so far and the card read; a new question, or the same one
    -- once answered, starts afresh, and a card the board no longer shows
    -- closes.
    let (_, updated) = S.addPermanent bears S.bob gs
        again = requestFor updated prompt
        split :: Set.Set (Natural.Type.Natural, Natural.Type.Natural)
        split = Set.fromList [(0, 2), (1, 1)]
        mid = Question.Web.blank {Question.Web.selected = split, Question.Web.reading = Just (Card.MkReading a [] True Nothing)}
        kept = Question.Web.replaced (Just request) again mid
        cleared = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
    Spec.assertEqWith s "the split kept" (Question.Web.selected kept) split
    Spec.assertEqWith s "the card read kept" (Question.Web.reading kept) (Question.Web.reading mid)
    Spec.assertBool s (Text.isInfixOf (Text.pack "<section class=\"sheet c-g\"><header><h2>Grizzly Bears</h2>") (Html.toText (Question.Web.view Wording.unnamed again kept))) "its sheet still open"
    Spec.assertEqWith s "answered, the split starts afresh" (Question.Web.selected (Question.Web.replaced Nothing again mid)) (Question.Web.initial again)
    Spec.assertEqWith s "a new question starts afresh" (Question.Web.selected (Question.Web.replaced (Just request) cleared mid)) Set.empty
    Spec.assertEqWith s "a card gone closes" (Question.Web.reading (Question.Web.replaced (Just request) cleared mid)) Nothing

  Spec.it s "CR 601.2d a division of up to a total starts at all of it, and takes less but not more" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (a, g1) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
        (b, g2) = S.addPermanent bears S.bob g1
        (source, gs) = S.addPermanent bears S.alice g2
        prompt = Prompt.ChooseDivision (Decider.MkDecider S.alice) S.alice source (Dividing.UpTo 4) (NonEmpty.fromList [Recipient.ToCreature a, Recipient.ToCreature b])
        request = requestFor gs prompt
        split :: Natural.Type.Natural -> Natural.Type.Natural -> Either Text.Text (Map.Map Recipient.Recipient Natural.Type.Natural)
        split x y = Right (Map.fromList [(Recipient.ToCreature a, x), (Recipient.ToCreature b, y)])
    Spec.assertEqWith s "all of it at first" (answered prompt request (Question.Web.initial request)) (split 3 1)
    Spec.assertEqWith s "less of it" (answered prompt request (Set.fromList [(0, 1), (1, 0)])) (split 2 1)
    Spec.assertEqWith s "no more than it" (Question.Web.step Wording.unnamed request (Set.fromList [(0, 2), (1, 1)]) Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Divide at most Grizzly Bears's 4."))
    Spec.assertBool s (Text.isInfixOf (Text.pack "(up to 4 in all)") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank))) "the title says so"

  Spec.it s "CR 734.1 a choice of cost at CR 601.2b offers a Cancel answering one past the costs" $ do
    mastery <- S.printingOf s registry "Baleful Mastery"
    let (card, g1) = S.addHandCard mastery S.alice (Setup.emptyGame S.bothPlayers)
        announcing = g1 {GameState.scratch = (GameState.scratch g1) {Scratch.keptFaceDown = Just Map.empty}}
        costOf symbols = CandidateCost.plain Nothing (Cost.MkCost (Just (ManaCost.MkManaCost symbols)) [])
        prompt = Prompt.ChooseCost (Decider.MkDecider S.alice) S.alice card [costOf [ManaSymbol.Generic 4], costOf [ManaSymbol.Generic 2]] Seq.empty CostStep.Announcement
        cancel request = let view = Question.Web.view Wording.unnamed request Question.Web.blank in Html.labelled (Text.pack "button") (Text.pack "Cancel") view >>= \path -> Html.handler (Text.pack "click") path view
    Spec.assertEqWith s "Cancel withdraws" (cancel (requestFor announcing prompt)) (Just (Question.Web.MkAnswer (R.Number 2)))
    Spec.assertEqWith s "and reads as the unpayable cost" (Protocol.decodeAnswer prompt (R.Number 2)) (Right CandidateCost.unpayable)
    Spec.assertEqWith s "no Cancel outside an announcement" (cancel (requestFor g1 prompt)) Nothing

  Spec.it s "CR 702.152b two equal blitz instances are told apart by who granted one" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (granter, gs) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        cost = Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []
        blitzed which = (CandidateCost.plain (Just (Keyword.Blitz cost)) cost) {CandidateCost.instanced = Just which}
        prompt = Prompt.ChooseCost (Decider.MkDecider S.alice) S.alice granter [blitzed (KeywordInstance.Own 1), blitzed (KeywordInstance.Granted granter (Timestamp.MkTimestamp 1) 1)] Seq.empty CostStep.Elsewhere
        shown = Html.content (Question.Web.view Wording.unnamed (requestFor gs prompt) Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "(blitz)") shown) "its own names nobody"
    Spec.assertBool s (Text.isInfixOf (Text.pack "(blitz from Grizzly Bears)") shown) "the granted one names its granter"

  Spec.it s "CR 719.3 two equal suspend costs are told apart by which is prototyped" $ do
    let cost = Cost.MkCost (Just (ManaCost.MkManaCost [])) []
        frame = Prototype.MkPrototype {Prototype.cost = ManaCost.MkManaCost [ManaSymbol.Generic 2], Prototype.power = 1, Prototype.toughness = 1}
        suspended = CandidateCost.plain (Just (Keyword.Suspend Nothing)) cost
        prompt = Prompt.ChooseCost (Decider.MkDecider S.alice) S.alice (ObjectId.MkObjectId 7) [suspended, suspended {CandidateCost.prototyped = Just frame}] Seq.empty CostStep.Elsewhere
        shown = Html.content (Question.Web.view Wording.unnamed (requestFor (Setup.emptyGame S.bothPlayers) prompt) Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "(suspend)") shown) "the normal cast"
    Spec.assertBool s (Text.isInfixOf (Text.pack "(suspend, prototyped)") shown) "the prototyped one"

  Spec.it s "CR 609.4b a cost paid with loyalty names the counters it removes, and not the licence to" $ do
    let walkers = Filter.Type.HasCardType CardType.Planeswalker
        licence = CostComponent.InsteadOfMana (ManaSubstitute.SpendLoyalty walkers)
        removal = CostComponent.RemoveCounters (CountersFromPermanents.MkCountersFromPermanents (ObjectCount.Exactly (CostAmount.Fixed 2)) (WhichCounters.OfKind CounterKind.Loyalty) walkers CounterSpread.FromAmong Nothing)
        costOf symbols components = CandidateCost.plain Nothing (Cost.MkCost (Just (ManaCost.MkManaCost symbols)) components)
        prompt = Prompt.ChooseCost (Decider.MkDecider S.alice) S.alice (ObjectId.MkObjectId 7) [costOf [ManaSymbol.Generic 2] [licence], costOf [] [licence, removal]] Seq.empty CostStep.Elsewhere
        shown = Html.content (Question.Web.view Wording.unnamed (requestFor (Setup.emptyGame S.bothPlayers) prompt) Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "loyalty") shown) "the counters"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "instead of mana") shown)) "not the licence"

  Spec.it s "CR 122.1 an amount per permanent within the offer's total, refused outside it" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (a, g1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (b, gs) = S.addPermanent bears S.alice g1
        prompt = Prompt.ChooseCounterRemovalAmong (Decider.MkDecider S.alice) S.alice a 2 (Map.fromList [(a, 3), (b, 1)])
        request = requestFor gs prompt
    Spec.assertEqWith s "none at first" (Question.Web.initial request) (Set.fromList [(0, 0), (1, 0)])
    Spec.assertEqWith s "one from each" (answered prompt request (Set.fromList [(0, 1), (1, 1)])) (Right (Map.fromList [(a, 1), (b, 1)]))
    Spec.assertEqWith s "too few" (Question.Web.step Wording.unnamed request (Set.fromList [(0, 1), (1, 0)]) Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Choose amounts adding up to exactly 2."))

  Spec.it s "CR 107.1c an amount divided whole or not at all" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (a, g1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (b, gs) = S.addPermanent bears S.alice g1
        asking' fewest = Prompt.ChooseDistribution (Decider.MkDecider S.alice) S.alice a fewest 2 (a :| [b])
        submitted request picks = Question.Web.step Wording.unnamed request (Set.fromList picks) Question.Web.MkSubmit Text.empty
    Spec.assertEqWith s "none" (answered (asking' 0) (requestFor gs (asking' 0)) (Set.fromList [(0, 0), (1, 0)])) (Right Map.empty)
    Spec.assertEqWith s "not part" (submitted (requestFor gs (asking' 0)) [(0, 1), (1, 0)]) (Question.Web.MkRefused (Text.pack "Choose amounts adding up to exactly 2, or none."))
    Spec.assertEqWith s "nor none where one must be chosen" (submitted (requestFor gs (asking' 1)) [(0, 0), (1, 0)]) (Question.Web.MkRefused (Text.pack "Choose amounts adding up to exactly 2."))

  Spec.it s "CR 118.12 a cost to pay is a yes or no naming the cost" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (source, gs) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
        prompt = Prompt.ChooseToPay (Decider.MkDecider S.alice) S.alice source PayOffer.InsteadOfDraw (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 2])) []) Seq.empty
        request = requestFor gs prompt
        view = Question.Web.view Wording.unnamed request Question.Web.blank
        tap label = Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
    Spec.assertBool s (Text.isInfixOf (Text.pack "Grizzly Bears: pay ") (Html.content view)) "names the cost"
    Spec.assertEqWith s "pay" (fmap (\event -> Question.Web.step Wording.unnamed request Set.empty event Text.empty) (tap "Pay")) (Just (Question.Web.MkReplied (R.Text (Text.pack "Pays"))))
    Spec.assertEqWith s "reads" (Protocol.decodeAnswer prompt (R.Text (Text.pack "Pays"))) (Right PaymentDecision.Pays)

  Spec.it s "a side of a permanent is asked as left or right, naming both cards" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    volcano <- S.printingOf s registry "Problematic Volcano"
    let (creature, g1) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
        (permanent, gs) = S.addPermanent volcano S.alice g1
        prompt = Prompt.ChooseSide (Decider.MkDecider S.bob) S.bob creature permanent
        request = requestFor gs prompt
        view = Question.Web.view Wording.unnamed request Question.Web.blank
        tapped label = do
          path <- Html.labelled (Text.pack "button") (Text.pack label) view
          event <- Html.handler (Text.pack "click") path view
          case Question.Web.step Wording.unnamed request Set.empty event Text.empty of
            Question.Web.MkReplied reply -> either (const Nothing) Just (Protocol.decodeAnswer prompt reply)
            _ -> Nothing
    Spec.assertBool s (Text.isInfixOf (Text.pack "Put Grizzly Bears to the left or right of Problematic Volcano?") (Html.content view)) "names both"
    Spec.assertEqWith s "left" (tapped "Left") (Just SeatSide.Leftward)
    Spec.assertEqWith s "right" (tapped "Right") (Just SeatSide.Rightward)

  Spec.it s "CR 607.2h an exert's heading says what its paragraph triggers" $ do
    initiate <- S.printingOf s registry "Glory-Bound Initiate"
    let (source, gs) = S.addPermanent initiate S.alice (Setup.emptyGame S.bothPlayers)
        asked linked = Html.content (Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseExert (Decider.MkDecider S.alice) S.alice source linked)) Question.Web.blank)
        effect = Text.pack "Exert Glory-Bound Initiate as it attacks? When you do, it gets +1/+3 and gains lifelink until end of turn."
    Spec.assertBool s (Text.isInfixOf effect (asked (Just (AbilityName.MkAbilityName (Text.pack "when you do"))))) "its paragraph's"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "When you do") (asked Nothing))) "none for a paragraph with none"

  Spec.it s "augment's choice of a host ability numbers each one's text" $ do
    merMan <- S.printingOf s registry "Mer Man"
    let (source, gs) = S.addPermanent merMan S.alice (Setup.emptyGame S.bothPlayers)
        shown = Html.content (Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseHostAbility (Decider.MkDecider S.alice) S.alice source (1 :| [2]))) Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "Choose which ability of Mer Man to replace. 1. When Mer Man enters, you may draw a card.") shown) "its text by its number"

  Spec.it s "CR 118.1 the parts of one instruction are named and ordered together, its mark never" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (source, gs) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        -- VariableAtLeast prints nothing, so the cost is named part by part.
        cost = Cost.MkCost (Just (ManaCost.MkManaCost [])) [CostComponent.OneInstruction 2, CostComponent.ExertThis, CostComponent.SacrificeThis, CostComponent.VariableAtLeast 1]
        shown request = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank)
        paying = shown (requestFor gs (Prompt.ChooseToPay (Decider.MkDecider S.alice) S.alice source PayOffer.InsteadOfDraw cost Seq.empty))
        ordering = shown (requestFor gs (Prompt.OrderCostComponents (Decider.MkDecider S.alice) S.alice [(source, CostComponent.ExertThis :| [CostComponent.SacrificeThis]), (source, pure CostComponent.UntapThis)]))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Exert Grizzly Bears, Sacrifice Grizzly Bears") paying) "the parts are named"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "one instruction") (Text.toLower paying))) "the mark is not"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Exert Grizzly Bears and Sacrifice Grizzly Bears") ordering) "one entry for the instruction"

  Spec.it s "Naturalize 2's targets that are no object are each offered by name" $ do
    natural <- S.printingOf s registry "Naturalize 2"
    let (source, gs) = S.addHandCard natural S.alice (Setup.emptyGame S.bothPlayers)
        trackers = [Tracker.Sole (SoleDesignation.Crown Crown.Monarch), Tracker.Sole SoleDesignation.Initiative, Tracker.CitysBlessing S.bob, Tracker.DayAndNight]
        asked = Html.content (Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseTargets (Decider.MkDecider S.alice) S.alice source (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (1, Set.fromList (fmap Recipient.ToTracker trackers))))) Question.Web.blank)
    Foldable.for_ trackers $ \tracker ->
      Spec.assertBool s (Text.isInfixOf (Wording.trackerName Wording.unnamed tracker) asked) (show tracker <> " is named: " <> Text.unpack asked)

  Spec.it s "CR 508.1j a combat toll's parts are each named beside the permanent that taxed" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    piker <- S.printingOf s registry "Goblin Piker"
    let (one, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (two, gs) = S.addPermanent piker S.alice gs1
        ordering = Html.content (Question.Web.view Wording.unnamed (requestFor gs (Prompt.OrderCostComponents (Decider.MkDecider S.alice) S.alice [(one, pure CostComponent.UntapThis), (two, pure CostComponent.SacrificeThis)])) Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "Sacrifice Goblin Piker (Goblin Piker)") ordering) ("the second part names the Piker: " <> Text.unpack ordering)

  Spec.it s "CR 903.9a / 903.9b a commander's move to the command zone asks in words, the command zone first" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (commander, gs) = S.addObjectIn Zone.Graveyard bears S.alice (Setup.emptyGame S.bothPlayers)
        prompt = Prompt.ReturnCommander (Decider.MkDecider S.alice) S.alice commander Seq.empty
        request = requestFor gs prompt
        view = Question.Web.view Wording.unnamed request Question.Web.blank
        tap label = Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
        decided label = case fmap (\event -> Question.Web.step Wording.unnamed request Set.empty event Text.empty) (tap label) of
          Just (Question.Web.MkReplied r) -> either (const Nothing) Just (Protocol.decodeAnswer prompt r)
          _ -> Nothing
    Spec.assertBool s (Text.isInfixOf (Text.pack "Put Grizzly Bears into the command zone?") (Html.content view)) ("asks: " <> Text.unpack (Html.content view))
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button class=\"primary\" type=\"button\" data-pending=\"Working\x2026\">Command zone</button>") (Html.toText view)) "the command zone is the primary answer"
    Spec.assertEqWith s "returns" (decided "Command zone") (Just CommandZoneDecision.Returns)
    Spec.assertEqWith s "leaves" (decided "Don't") (Just CommandZoneDecision.Leaves)

  Spec.it s "CR 101.4b a state-based action's question tells what the check's earlier ones were answered" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    giant <- S.printingOf s registry "Hill Giant"
    piker <- S.printingOf s registry "Goblin Piker"
    let (a, g1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (b, g2) = S.addPermanent bears S.alice g1
        (kept, g3) = S.addPermanent giant S.bob g2
        (commander, gs) = S.addObjectIn Zone.Graveyard piker S.bob g3
        decider = Decider.MkDecider S.alice
        told request = Text.unpack (Html.content (Question.Web.view Wording.unnamed request Question.Web.blank))
        tells request = fmap (\line -> List.isInfixOf line (told request))
        legend = requestFor gs . Prompt.ChooseLegend decider S.alice Nothing (a :| [b])
        answer = CheckAnswer.KeptLegend kept Set.empty
    Spec.assertEqWith s (told (legend (Seq.singleton (S.bob, answer)))) (tells (legend (Seq.singleton (S.bob, answer))) ["Player 2: keeps Hill Giant"]) [True]
    Spec.assertEqWith s "the legend rule" (tells (legend Seq.empty) ["Legend rule"]) [True]
    Spec.assertEqWith s "a limit on commanders" (tells (requestFor gs (Prompt.ChooseLegend decider S.alice (Just kept) (a :| [b]) Seq.empty)) ["Hill Giant: choose the commander to keep in the command zone.", "Legend rule"]) [True, False]
    Spec.assertEqWith s "nobody asked before" (tells (legend Seq.empty) ["Earlier"]) [False]
    Spec.assertEqWith s "a commander" (tells (requestFor gs (Prompt.ReturnCommander decider S.alice a (Seq.singleton (S.bob, CheckAnswer.AnsweredCommander commander CommandZoneDecision.Returns)))) ["Player 2: Goblin Piker", "to the command zone"]) [True, True]
    Spec.assertEqWith s "a protector" (tells (requestFor gs (Prompt.ChooseProtector decider S.alice a (S.alice :| [S.bob]) (Seq.singleton (S.bob, CheckAnswer.ChoseProtector kept S.bob)))) ["to protect Hill Giant"]) [True]

  Spec.it s "CR 702.75a a card chosen from among those looked at asks for a card for its source" $ do
    bridge <- S.printingOf s registry "Mosswort Bridge"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (source, g1) = S.addPermanent bridge S.alice (Setup.emptyGame S.bothPlayers)
        (a, g2) = S.addObjectIn Zone.Library bears S.alice g1
        (b, gs) = S.addObjectIn Zone.Library bears S.alice g2
        view = Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseCardFromAmong (Decider.MkDecider S.alice) S.alice source (NonEmpty.fromList [a, b]))) Question.Web.blank
    Spec.assertBool s (Text.isInfixOf (Text.pack "Choose a card for Mosswort Bridge.") (Html.content view)) ("asks: " <> Text.unpack (Html.content view))

  Spec.it s "CR 205.3m a creature type, among hundreds, is chosen through a box filtering them" $ do
    horn <- S.printingOf s registry "Herald's Horn"
    let (source, gs) = S.addPermanent horn S.alice (Setup.emptyGame S.bothPlayers)
        prompt = Prompt.ChooseSubtype (Decider.MkDecider S.alice) S.alice source SubtypeFamily.CreatureType
        page among typed = Question.Web.view Wording.unnamed (requestFor gs (prompt among)) Question.Web.blank {Question.Web.query = Text.pack typed}
        found among typed label = Html.labelled (Text.pack "button") (Text.pack label) (page among typed)
        chosen typed label = case found Nothing typed label >>= \path -> Html.handler (Text.pack "click") path (page Nothing typed) of
          Just (Question.Web.MkAnswer reply) -> either (const Nothing) Just (Protocol.decodeAnswer (prompt Nothing) reply)
          _ -> Nothing
        boxed among = Text.isInfixOf (Text.pack "id=\"combo-filter\"") (Html.toText (page among ""))
    Spec.assertBool s (boxed Nothing) "a box"
    Spec.assertBool s (Maybe.isNothing (found Nothing "" "Zombie")) "not a button each"
    Spec.assertEqWith s "typed, then tapped" (chosen "zom" "Zombie") (Just (Subtype.Listed ListedSubtype.Zombie))
    Spec.assertEqWith s "a punctuated one as printed" (chosen "assembly" "Assembly-Worker") (Just (Subtype.Listed ListedSubtype.AssemblyWorker))
    Spec.assertBool s (Maybe.isNothing (found Nothing "zom" "Angel")) "filtered out"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button type=\"button\" id=\"combo-first\">Rat</button>") (Html.toText (page Nothing "RAT"))) "Enter takes the exact match"
    Spec.assertBool s (Maybe.isJust (found Nothing "rat" "Pirate")) "a match within"
    Spec.assertBool s (Text.isInfixOf (Text.pack "data-enter=\"combo-first\"") (Html.toText (page Nothing "rat"))) "Enter presses it"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "data-enter") (Html.toText (page Nothing "qqq")))) "nothing for Enter to press"
    Spec.assertEqWith s "typing picks nothing" (Question.Web.step Wording.unnamed (requestFor gs (prompt Nothing)) Set.empty Question.Web.MkFilter (Text.pack "zom")) (Question.Web.MkPicking Set.empty)
    Spec.assertBool s (not (boxed (Just (Subtype.Listed ListedSubtype.Treefolk :| [Subtype.Listed ListedSubtype.Kithkin]))) && Maybe.isJust (found (Just (Subtype.Listed ListedSubtype.Treefolk :| [Subtype.Listed ListedSubtype.Kithkin])) "" "Kithkin")) "a short list a button each"

  Spec.it s "a word is chosen by itself, an artist's capitals and all" $ do
    horn <- S.printingOf s registry "Herald's Horn"
    let (source, gs) = S.addPermanent horn S.alice (Setup.emptyGame S.bothPlayers)
        prompt = Prompt.ChooseWord (Decider.MkDecider S.alice) S.alice source (fmap Text.pack ("AKAGI" :| ["DiTerlizzi"]))
        view = Question.Web.view Wording.unnamed (requestFor gs prompt) Question.Web.blank
        tap label = Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
    Spec.assertEqWith s "all capitals" (tap "AKAGI") (Just (Question.Web.MkAnswer (R.Text (Text.pack "AKAGI"))))
    Spec.assertEqWith s "one within" (tap "DiTerlizzi") (Just (Question.Web.MkAnswer (R.Text (Text.pack "DiTerlizzi"))))

  Spec.it s "CR 701.20e a card chosen from among those looked at shows them all, alike candidates sharing a button" $ do
    bridge <- S.printingOf s registry "Mosswort Bridge"
    bears <- S.printingOf s registry "Grizzly Bears"
    giant <- S.printingOf s registry "Hill Giant"
    forest <- S.printingOf s registry "Forest"
    let (source, g1) = S.addPermanent bridge S.alice (Setup.emptyGame S.bothPlayers)
        (top, g2) = S.addObjectIn Zone.Library forest S.alice g1
        (a, g3) = S.addObjectIn Zone.Library bears S.alice g2
        (b, g4) = S.addObjectIn Zone.Library bears S.alice g3
        (c, gs) = S.addObjectIn Zone.Library giant S.alice g4
        looked = Foldable.foldl' (\g oid -> Event.recordEvent (GameEvent.Looked (Looked.MkLooked S.alice oid (Projection.project oid gs) (Set.singleton S.alice))) g) gs [top, a, b, c]
        request = requestFor looked (Prompt.ChooseCardFromAmong (Decider.MkDecider S.alice) S.alice source (NonEmpty.fromList [a, b, c]))
        view = Question.Web.view Wording.unnamed request Question.Web.blank
        tap label = Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
        among = amongTiles view
    Spec.assertEqWith s "every card looked at" (Foldable.length among) 4
    Spec.assertEqWith s "the candidates choosable" (Foldable.length (filter (Text.isInfixOf (Text.pack " choosable\"") . Html.toText) among)) 3
    Spec.assertEqWith s "alike, once" (tap "Grizzly Bears \x00d7\&2") (Just (Question.Web.MkAnswer (R.Text (Text.pack ("$" <> show (ObjectId.unwrap a))))))
    Spec.assertEqWith s "alone" (tap "Hill Giant") (Just (Question.Web.MkAnswer (R.Text (Text.pack ("$" <> show (ObjectId.unwrap c))))))
    Spec.assertBool s (Maybe.isNothing (tap "Grizzly Bears")) "no button per copy"

  Spec.it s "CR 601.2b a keyword paid any number of times offers the first few and a field" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (source, gs) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        request = requestFor gs (Prompt.ChooseKicker (Decider.MkDecider S.alice) S.alice source (OptionalCostSource.OfKeyword (Keyword.Replicate (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic 1])) []))) Nothing Nothing)
        view = Question.Web.view Wording.unnamed request Question.Web.blank
        tap label = Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
    Spec.assertEqWith s "nine" (tap "9") (Just (Question.Web.MkAnswer (R.Number 9)))
    Spec.assertBool s (Text.isInfixOf (Text.pack "placeholder=\"Another number\"") (Html.toText view)) "a field"
    Spec.assertBool s (not (Question.Web.answersTyped Wording.unnamed request)) "a form"

  Spec.it s "CR 612.2 a text change picks the word to change and the word it becomes" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (source, gs) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        prompt = Prompt.ChooseWordSwap (Decider.MkDecider S.alice) S.alice source (SlotName.MkSlotName (Text.pack "target")) (Set.singleton WordFamily.Color) (NewWord.Another Set.empty)
        request = requestFor gs prompt
        picks = picking request [Question.Web.MkToggle 0 0, Question.Web.MkToggle 1 1]
    Spec.assertEqWith s "white to blue" (answered prompt request picks) (Right (TextWord.ColorWord Color.White, TextWord.ColorWord Color.Blue))
    Spec.assertEqWith s "two families" (Question.Web.step Wording.unnamed (requestFor gs (Prompt.ChooseWordSwap (Decider.MkDecider S.alice) S.alice source (SlotName.MkSlotName (Text.pack "target")) (Set.fromList [WordFamily.Color, WordFamily.BasicLandType]) (NewWord.Another Set.empty))) (Set.fromList [(0, 1), (1, 6)]) Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Choose two words of the same kind, the new one allowed."))
    Spec.assertEqWith s "the same word twice" (Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 0 0, Question.Web.MkToggle 1 0]) Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Choose two different words."))
    -- New Blood: one new word on offer, itself replaceable.
    let toVampire = Prompt.ChooseWordSwap (Decider.MkDecider S.alice) S.alice source (SlotName.MkSlotName (Text.pack "target")) (Set.singleton WordFamily.CreatureType) (NewWord.Exactly (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Vampire)))
        vampires = requestFor gs toVampire
        creatureTypes = Set.toAscList Engine.Subtype.everyCreatureType
        replacing word = answered toVampire vampires (picking vampires [Question.Web.MkToggle 0 (Natural.length (takeWhile (/= word) creatureTypes)), Question.Web.MkToggle 1 0])
    Spec.assertEqWith s "Goblin to Vampire" (replacing (Subtype.Listed ListedSubtype.Goblin)) (Right (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Goblin), TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Vampire)))
    Spec.assertEqWith s "Vampire to itself" (replacing (Subtype.Listed ListedSubtype.Vampire)) (Right (TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Vampire), TextWord.SubtypeWord (Subtype.Listed ListedSubtype.Vampire)))

  Spec.it s "CR 700.3 creatures divided into piles start in the first" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (a, g1) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
        (b, gs) = S.addPermanent bears S.bob g1
        prompt = Prompt.DividePiles (Decider.MkDecider S.bob) S.bob [a, b] 2
        request = requestFor gs prompt
    Spec.assertEqWith s "all in the first" (answered prompt request (Question.Web.initial request)) (Right [Set.fromList [a, b], Set.empty])
    Spec.assertEqWith s "one moved" (answered prompt request (Set.fromList [(0, 0), (1, 1)])) (Right [Set.singleton a, Set.singleton b])

  Spec.it s "a redistribution of life totals starts with each player keeping their own total" $ do
    let prompt = Prompt.ChooseRedistribution (Decider.MkDecider S.alice) S.alice [(S.alice, 20), (S.bob, 5)]
        request = requestFor (Setup.emptyGame S.bothPlayers) prompt
    Spec.assertEqWith s "kept" (answered prompt request (Question.Web.initial request)) (Right Map.empty)
    Spec.assertEqWith s "swapped" (answered prompt request (Set.fromList [(0, 1), (1, 0)])) (Right (Map.fromList [(S.alice, S.bob), (S.bob, S.alice)]))
    Spec.assertEqWith s "both take one" (Question.Web.step Wording.unnamed request (Set.fromList [(0, 1), (1, 1)]) Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Give each life total to exactly one player."))

  Spec.it s "CR 404.3 cards going to a graveyard together are ordered from the new top" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (a, g1) = S.addObjectIn Zone.Hand bears S.alice (Setup.emptyGame S.bothPlayers)
        (b, gs) = S.addObjectIn Zone.Hand bears S.alice g1
        prompt = Prompt.ArrangeGraveyardCards (Decider.MkDecider S.alice) S.alice [a, b]
        request = requestFor gs prompt
    Spec.assertEqWith s "the second on top" (answered prompt request (picking request [Question.Web.MkToggle 0 1])) (Right (GraveyardArrangement.InOrder [1, 0]))

  Spec.it s "CR 724.1 a choice made for a controlled player says whose it is" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        gs = gs0 {GameState.turn = (GameState.turn gs0) {TurnRegisters.activePlayer = S.bob}, GameState.control = S.turnControl S.alice S.bob}
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.bob [Action.Pass])
        page = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank)
    Spec.assertEqWith s "for" (Question.for (Request.question request)) (Just S.bob)
    Spec.assertBool s (Text.isInfixOf (Text.pack "You're deciding for Player 2, whom you control.") page) "banner"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Player 2's turn, which you control.") page) "the turn is the seat's to play"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Pass the screen to Player 1 to take an action, deciding for Player 2.") (Html.content (Question.Web.handOff Wording.unnamed request))) "the hand-off says so"
    Spec.assertBool s (Text.isPrefixOf (Text.pack "<main class=\"handoff\"><div class=\"handoff-bar\"><button class=\"settings-button\"") (Html.toText (Question.Web.handOff Wording.unnamed request))) "the hand-off's settings head it, as a bar's do"
    -- Odric, Master Tactician's chooser decides blocks for a player it does
    -- not control.
    Spec.assertEqWith s "chosen for, not controlled" (Question.for (Request.question (requestFor gs0 (Prompt.DeclareBlockers (Decider.MkDecider S.alice) S.bob [] [])))) Nothing
    Spec.assertEqWith s "the seat's own" (Question.for (Request.question (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])))) Nothing

  Spec.it s "a hand-off says what the seat is asked, but not a question only a hidden card asks" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.DeclareBlockers (Decider.MkDecider S.bob) S.bob [] [])
    Spec.assertEqWith s "blockers" (Html.content (Question.Web.handOff Wording.unnamed request)) (Text.pack "Pass the screen to Player 2 to declare blockers.Ready")
    Spec.assertEqWith s "hidden" (fmap (Question.Web.asking . Text.pack) ["ChooseCompanion", "OfferedMiracleReveal", "OpeningHandAction", "MulliganAction", "DeckAction"]) (replicate 5 (Text.pack "decide"))

  Spec.it s "a screen that names its seat says it on the turn bar" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.bob) S.bob [Action.Pass])
        bar screen = Text.isInfixOf (Text.pack "<span class=\"seat-chip seat-1\" title=\"The seat this screen shows\">Player 2</span>") (Html.toText (Question.Web.view Wording.unnamed request screen))
    Spec.assertEqWith s "named, not" (bar Question.Web.blank {Question.Web.seatNamed = True}, bar Question.Web.blank) (True, False)

  Spec.it s "a puzzle's goal shows on the turn bar while the seat is asked and while it watches, and no other game's" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        puzzle = Question.Web.blank {Question.Web.goal = Text.pack "Win this turn"}
        asked = Question.Web.view Wording.unnamed request
        watched = Question.Web.watching Wording.unnamed (Just S.alice) [S.bob] False request
        chip = Text.isInfixOf (Text.pack ">Win this turn</span>") . Html.toText
    Spec.assertEqWith s "asked: a puzzle, another" (chip (asked puzzle), chip (asked Question.Web.blank)) (True, False)
    Spec.assertEqWith s "watching: a puzzle, another" (fmap chip (watched puzzle), fmap chip (watched Question.Web.blank)) (Just True, Just False)
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "goal-chip") (Html.toText (asked Question.Web.blank)))) "no empty chip"

  Spec.it s "a match's game and score show on the turn bar, to the seat as You unless the screen is shared, and nothing in a single game" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        match = Question.Web.blank {Question.Web.series = Just (Series.after Nothing (Series.MkWonBy S.alice) (Series.new []))}
        asked = Html.toText . Question.Web.view Wording.unnamed request
        watched = fmap Html.toText . Question.Web.watching Wording.unnamed (Just S.alice) [S.bob] False request
        chip said = Text.isInfixOf (Text.pack (">" <> said <> "</span>"))
    Spec.assertBool s (chip "Game 2, you lead 1-0" (asked match)) "asked"
    Spec.assertEqWith s "watching" (fmap (chip "Game 2, you lead 1-0") (watched match)) (Just True)
    Spec.assertBool s (chip "Game 2, Player 1 leads 1-0" (asked match {Question.Web.seatNamed = True})) "shared"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "series-chip") (asked Question.Web.blank))) "a single game"

  Spec.it s "a seat named in the lobby is called by its name wherever the screen names it" $ do
    let gs0 = Setup.emptyGame S.bothPlayers
        gs = gs0 {GameState.turn = (GameState.turn gs0) {TurnRegisters.activePlayer = S.bob}, GameState.control = S.turnControl S.alice S.bob}
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.bob [Action.Pass])
        named = Naming.MkNaming (Map.fromList [(S.alice, Text.pack "Zoe"), (S.bob, Text.pack "Maya")])
        page = Html.content (Question.Web.view named request Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "You're deciding for Maya, whom you control.") page) "banner"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Maya's turn, which you control.") page) "the turn"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Pass the screen to Zoe to take an action, deciding for Maya.") (Html.content (Question.Web.handOff named request))) "the hand-off"
    Spec.assertBool s (Text.isInfixOf (Text.pack ">Zoe</span>") (Html.toText (Question.Web.view named request Question.Web.blank {Question.Web.seatNamed = True}))) "the seat chip"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "Player ") page)) "no seat by its number"

  Spec.it s "CR 726.1 / 732.1 / 306.5c the table shows the game's designations and player counters, by their icons where they have one, and a walker's loyalty counters" $ do
    liliana <- S.printingOf s registry "Liliana of the Veil"
    let (walker, gs0) = S.addPermanent liliana S.alice (Setup.emptyGame S.bothPlayers)
        gs =
          gs0
            { GameState.crowns = Map.fromList [(Crown.Monarch, S.bob), (Crown.HeadChef, S.alice)],
              GameState.initiative = Just S.alice,
              GameState.daytime = Just Daytime.Night,
              GameState.objects = Map.adjust (\o -> o {Object.counters = Map.singleton CounterKind.Loyalty 5}) walker (GameState.objects gs0),
              GameState.players = Map.adjust (\p -> p {Player.counters = Map.singleton PlayerCounterKind.Poison 3}) S.bob (Map.adjust (\p -> p {Player.counters = Map.singleton PlayerCounterKind.Energy 3, Player.ringTemptations = 2, Player.speed = Just 1, Player.coolness = 40, Player.completedDungeons = 1, Player.gameNotes = Map.singleton (CardName.MkCardName (Text.pack "Champion of the Hareish")) (Seq.fromList [DraftNote.CreatureType (Subtype.Listed ListedSubtype.Rabbit), DraftNote.CreatureType (Subtype.Listed ListedSubtype.Elf)])}) S.alice (GameState.players gs0))
            }
        page = Html.toText (Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) Question.Web.blank)
    let byIcon cls glyph word = Text.isInfixOf (Text.pack ("<span class=\"count " <> cls <> "\"")) page && Text.isInfixOf (Text.pack ("<span class=\"k\"><svg class=\"icon\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><use href=\"#ui-" <> glyph <> "\"></use></svg> " <> word <> "</span>")) page
    Spec.assertBool s (byIcon "monarch" "crown" "Monarch") "the monarch, by its crown"
    Spec.assertBool s (byIcon "head-chef" "head-chef" "Head chef") "the head chef, by its hat"
    Spec.assertBool s (byIcon "initiative" "initiative" "Initiative") "the initiative, by its torch"
    Spec.assertBool s (byIcon "ring" "ring" "The Ring") "the Ring, by a ring"
    Spec.assertBool s (byIcon "speed" "speed" "Speed") "speed, by its gauge"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"k\">Coolness</span>40%") page) "coolness, a percentage"
    Spec.assertBool s (byIcon "dungeons" "dungeon" "Dungeons") "dungeons, by a door"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"k\">Champion of the Hareish</span>2</summary><span class=\"dealt-by\">Rabbit, Elf</span>") page) "a list of notes"
    Spec.assertBool s (Text.isInfixOf (Text.pack "class=\"daytime night\"") page) "night"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"k\">Energy</span>3") page) "energy"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"k\"><svg class=\"icon\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><use href=\"#ui-poison\"></use></svg> Poison</span>3</span>") page) "poison, by its droplet"
    Spec.assertBool s (Text.isInfixOf (Text.pack "title=\"Loyalty\">5</span>") page) "loyalty is its counters"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "5 loyalty") page)) "not a badge too"

  Spec.it s "CR 208.3 an uncrewed Vehicle's tile shows its printed power and toughness muted, a crewed one its own" $ do
    dreadnought <- S.printingOf s registry "Consulate Dreadnought"
    hillGiant <- S.printingOf s registry "Hill Giant"
    blindSpot <- S.printingOf s registry "Blind-Spot Giant"
    let (vehicle, _, board) = CrewSpec.board dreadnought [blindSpot, hillGiant]
        pageOf gs = Html.toText (Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) Question.Web.blank)
        printed = Text.pack "<span class=\"pt printed\" title=\"Printed power and toughness: it has none until it's a creature\">7/11</span>"
        uncrewed = pageOf board
        crewed = pageOf (CrewSpec.crewWith S.identityAnswer vehicle board)
        faceDown = pageOf board {GameState.objects = Map.adjust (\o -> o {Object.facing = Facing.faceDown FaceDownReason.Manifested}) vehicle (GameState.objects board)}
        inHand = pageOf (fst (S.handOne dreadnought (Setup.emptyGame S.bothPlayers)))
    Spec.assertBool s (Text.isInfixOf printed uncrewed) "uncrewed, its printed 7/11 muted"
    Spec.assertBool s (Text.isInfixOf (Text.pack "printed 7/11") uncrewed) "read aloud as printed"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"pt\" title=\"Power and toughness, base 7/11\">7/11</span>") crewed) "crewed, its own 7/11"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "pt printed") crewed)) "crewed, nothing muted"
    -- CR 708.2: a face-down permanent is a 2/2 creature, never the hidden card's numbers.
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "7/11") faceDown)) "face down, not the card's 7/11"
    Spec.assertBool s (Text.isInfixOf (Text.pack "\">2/2</span>") faceDown) "face down, a 2/2"
    -- CR 208.3's second sentence: off the battlefield the card has its numbers.
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"pt\" title=\"Power and toughness, base 7/11\">7/11</span>") inHand) "in a hand, its 7/11"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "pt printed") inHand)) "in a hand, nothing muted"

  Spec.it s "moving counters and choosing any number have forms too, and a companion its name" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    lutri <- S.printingOf s registry "Lutri, the Spellchaser"
    let (a, g1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (b, g2) = S.addPermanent bears S.alice g1
        (companion, gs) = Game.intern lutri g2
        decider = Decider.MkDecider S.alice
        plusOne = CounterKind.PlusOnePlusOne
        typedFor :: Prompt.Prompt r -> Bool
        typedFor prompt = Question.Web.answersTyped Wording.unnamed (requestFor gs prompt)
        companionPage = Html.content (Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseCompanion decider S.alice (pure (OutsideCard.InPool companion)))) Question.Web.blank)
    Spec.assertEqWith
      s
      "typed"
      [ typedFor (Prompt.ChooseCounterKind decider S.alice (CounterKindFor.MovedBetween a b) (pure plusOne)),
        typedFor (Prompt.ChooseCounterOrNone decider S.alice (Just a) b (pure plusOne)),
        typedFor (Prompt.ChooseDistributedMovedCounters decider S.alice a MoveSpread.AnyNumber (Map.singleton plusOne 2) (pure b)),
        typedFor (Prompt.ChooseAnyNumber decider S.alice a AnyNumberOf.ToSacrifice [a, b] Nothing Seq.empty)
      ]
      (replicate 4 False)
    Spec.assertBool s (Text.isInfixOf (Text.pack "Lutri, the Spellchaser") companionPage) ("the companion by name: " <> Text.unpack companionPage)

  Spec.it s "CR 612.7 a creature Spy Kit names shows how many names it has and reads no card by them; Marvin shows his own" $ do
    marvin <- S.printingOf s registry "Marvin, Murderous Mimic"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    kit <- S.printingOf s registry "Spy Kit"
    -- The reference: the three cards in play and nine nonlegendary creatures.
    reference <- Traversable.for ["Air Elemental", "Craw Wurm", "Gray Ogre", "Grizzly Bears", "Hill Giant", "Llanowar Elves", "Savannah Lions", "Serra Angel", "Shivan Dragon"] (fmap Printing.card . S.printingOf s registry)
    let (marvinId, g1) = S.addPermanent marvin S.alice (Setup.emptyGame S.bothPlayers)
        (kitted, g2) = S.addPermanent sorcerer S.alice g1
        (kitId, g3) = S.addPermanent kit S.alice g2
        g4 = S.attach kitId kitted g3
        -- What Parun.Engine.Engine's learnReferenceNames asks the interpreter.
        answer f = Interpreter.referenceNames g4 NameReading.OffStack f (fmap Printing.card [marvin, sorcerer, kit] <> reference)
        learned = Map.fromSet answer (Projection.referenceQueries g4)
        gs = g4 {GameState.bookkeeping = (GameState.bookkeeping g4) {Bookkeeping.referenceNames = Map.map Set.fromList learned}}
        view' = PlayerView.viewFor (Viewpoint.Seat S.alice) gs
        shown oid = Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield view')
        -- Refuses every card, so the sheet's text shows whether it looked any up.
        refused :: CardName.CardName -> Either CardName.CardName (Maybe Card.Type.Card)
        refused = Left
        marvinOnly n = Right (if n == CardName.MkCardName (Text.pack "Marvin, Murderous Mimic") then Just (Printing.card marvin) else Nothing) :: Either () (Maybe Card.Type.Card)
    Spec.assertEqWith s "the kitted creature's name" (fmap Wording.cardName (shown kitted)) (Just (Text.pack "10 names"))
    Spec.assertEqWith s "its art" (shown kitted >>= Card.artName view') (Just (Text.pack "10 names"))
    Spec.assertEqWith s "the names it reads a card by" (fmap Wording.cardNames (shown kitted)) (Just Set.empty)
    Spec.assertEqWith s "its sheet, looking up no card" (fmap (Card.oracle refused) (shown kitted)) (Just (Right [Text.pack "{T}: This object deals 1 damage to any target."]))
    Spec.assertEqWith s "Marvin's name" (fmap Wording.cardName (shown marvinId)) (Just (Text.pack "Marvin, Murderous Mimic"))
    Spec.assertEqWith s "Marvin's sheet" (fmap (Card.oracle marvinOnly) (shown marvinId)) (Just (Right [Text.pack "Marvin has all activated abilities of creatures you control that don't have the same name as this creature."]))

  Spec.it s "a double-faced card's sheet reads its other face too" $ do
    jace <- S.printingOf s registry "Jace, Vryn's Prodigy"
    let (oid, gs) = S.addPermanent jace S.alice (Setup.emptyGame S.bothPlayers)
        lookUp name = Right (if Foldable.any ((== name) . Face.name) (Card.Type.faces (Printing.card jace)) then Just (Printing.card jace) else Nothing) :: Either () (Maybe Card.Type.Card)
        shown = Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
        text = maybe (Right []) (Card.oracle lookUp) shown
    Spec.assertBool s (either (const False) (Foldable.elem (Text.pack "Jace, Telepath Unbound (other face):")) text) ("the back face: " <> show text)
    Spec.assertEqWith s "the face up first" (fmap (take 1) text) (Right [Text.pack "Jace, Vryn's Prodigy:"])

  Spec.it s "a multi-face card's sheet draws each face as a card, with its own cost and type line, the current one marked" $ do
    let -- The sheet of `name` put in `zone`, its object adjusted, opened by a
        -- tap; with its sides (Card.sidesOf).
        sheetOf name zone adjust = do
          printing <- S.printingOf s registry name
          let card = Printing.card printing
              (oid, gs0) = S.addObjectIn zone printing S.alice (Setup.emptyGame S.bothPlayers)
              gs = gs0 {GameState.objects = Map.adjust adjust oid (GameState.objects gs0)}
              view = PlayerView.viewFor (Viewpoint.Seat S.alice) gs
              lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
          o <- maybe (Spec.assertFailure s (name <> ": not in view")) pure (Wording.recalled view oid)
          sides <- either (Spec.assertFailure s . show) pure (Card.sidesOf Printed.MkComing Catalog.MkCatalog {Catalog.cardNamed = lookUp, Catalog.rarityOf = const Nothing} o)
          pure (sides, Html.toText (Card.sheet Wording.unnamed Map.empty view (Just o) (Card.MkReading oid sides True Nothing) [] (const ()) ()))
        count needle haystack = Foldable.length (Text.Extra.breakOnAll needle haystack)
        drawn name zone adjust faces currents typeLines = do
          (sides, sheet) <- sheetOf name zone adjust
          Spec.assertEqWith s (name <> ": a side per face") (Foldable.length sides) faces
          Spec.assertEqWith s (name <> ": a card per face") (count ('<' :| "article class=\"face ") sheet) faces
          Spec.assertEqWith s (name <> ": the current faces marked") (count (' ' :| "current\"><p class=\"face-label\">Current face</p>") sheet) currents
          Spec.assertEqWith s (name <> ": one Close, after the faces") (count ('>' :| "Close</span></button></section>") sheet) 1
          Spec.assertEqWith s (name <> ": each face's type line") (count ('<' :| "div class=\"type-line\">") sheet) faces
          Foldable.for_ typeLines $ \line -> Spec.assertBool s (Text.isInfixOf (Text.pack ("<div class=\"type-line\">" <> line <> "</div>")) sheet) (name <> ": the type line " <> line)
          Foldable.for_ sides $ \side -> Foldable.for_ (Side.face side) $ \f ->
            Foldable.for_ (Face.manaCost f) $ \c -> Spec.assertBool s (Text.isInfixOf (Html.toText (Web.Mana.cost c)) sheet) (name <> ": " <> Text.unpack (CardName.unwrap (Face.name f)) <> "'s mana cost")
    drawn "Garenbrig Carver" Zone.Hand id 2 1 ["Creature \8212 Human Warrior", "Instant \8212 Adventure"]
    drawn "Wear" Zone.Hand id 2 2 ["Instant"]
    drawn "Akki Lavarunner" Zone.Battlefield id 2 1 ["Creature \8212 Goblin Warrior", "Legendary Creature \8212 Goblin Shaman"]
    drawn "Agadeem's Awakening" Zone.Hand id 2 1 ["Sorcery", "Land"]
    drawn "Jace, Vryn's Prodigy" Zone.Battlefield id 2 1 ["Legendary Creature \8212 Human Wizard", "Legendary Planeswalker \8212 Jace"]
    drawn "Bottomless Pool" Zone.Battlefield (\o -> o {Object.unlockedHalves = Set.singleton RoomHalf.LeftHalf}) 2 1 ["Enchantment \8212 Room"]
    (bears, sheet) <- sheetOf "Grizzly Bears" Zone.Battlefield id
    Spec.assertEqWith s "a one-face card: one side" (fmap Side.standing bears) [Side.MkCurrent]
    Spec.assertEqWith s "a one-face card: one card, unlabelled" (count ('f' :| "aced") sheet + count ('<' :| "article") sheet + count ('f' :| "ace-label") sheet) 0

  Spec.it s "CR 207.2a / 305.6 the sheet marks what reminder text explains, and a land's own mana ability as none" $ do
    let sheetOf name = do
          printing <- S.printingOf s registry name
          let (oid, gs) = S.addPermanent printing S.alice (Setup.emptyGame S.bothPlayers)
              card = Printing.card printing
              view = PlayerView.viewFor (Viewpoint.Seat S.alice) gs
              lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
          o <- maybe (Spec.assertFailure s (name <> ": not in view")) pure (Wording.recalled view oid)
          sides <- either (Spec.assertFailure s . show) pure (Card.sidesOf Printed.MkComing Catalog.MkCatalog {Catalog.cardNamed = lookUp, Catalog.rarityOf = const Nothing} o)
          pure (\stale -> Html.toText (Card.sheet Wording.unnamed Map.empty view (Just o) (Card.MkReading oid (fmap (\side -> side {Side.outOfDate = stale}) sides) True (Just Side.MkOracle)) [] (const ()) ()))
        says name sheet wanted = Spec.assertBool s (Text.isInfixOf (Text.pack wanted) sheet) (name <> ": " <> wanted <> " in " <> Text.unpack sheet)
        unmarked name sheet = do
          says name sheet "<p>(<span class=\"ms\""
          Spec.assertBool s (not (Text.isInfixOf (Text.pack "class=\"reminder\"") sheet)) (name <> ": nothing marked")
    angel <- sheetOf "Serra Angel"
    says "Serra Angel" (angel False) "<p>Flying</p><p><span class=\"reminded\" role=\"button\" tabindex=\"0\"><span class=\"term\">Vigilance</span><span class=\"reminder\"> (Attacking doesn't cause this creature to tap.)</span></span></p>"
    forest <- sheetOf "Forest"
    unmarked "Forest" (forest False)
    unmarked "Forest under the out-of-date note" (forest True)
    savannah <- sheetOf "Savannah"
    unmarked "Savannah" (savannah False)
    triome <- sheetOf "Ketria Triome"
    says "Ketria Triome's mana" (triome False) "<p>(<span class=\"ms\""
    says "Ketria Triome's cycling" (triome False) "<span class=\"term\">Cycling <span class=\"ms ms-generic\""
    Spec.assertEqWith s "Ketria Triome: only cycling marked" (Text.count (Text.pack "class=\"reminded\"") (triome False)) 1
    arbor <- sheetOf "Dryad Arbor"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "class=\"reminded\"") (arbor False))) "Dryad Arbor: nothing marked"
    saga <- sheetOf "The Mending of Dominaria"
    says "a Saga" (saga False) "<p><span class=\"reminded\" role=\"button\" tabindex=\"0\"><span class=\"term marker\"><span aria-hidden=\"true\">(\x2026)</span><span class=\"sr-only\">Reminder text</span></span><span class=\"reminder\">(As this Saga enters and after your draw step, add a lore counter. Sacrifice after III.)</span></span></p><p>I, II"
    scientists <- sheetOf "Those Old Scientists"
    says "Those Old Scientists" (scientists False) "<p><span class=\"reminded\" role=\"button\" tabindex=\"0\"><span class=\"term marker\"><span aria-hidden=\"true\">(\x2026)</span><span class=\"sr-only\">Reminder text</span></span><span class=\"reminder\">(As this Saga enters and after your draw</span></span></p><p><span class=\"reminded\" role=\"button\" tabindex=\"0\"><span class=\"term marker\"><span aria-hidden=\"true\">(\x2026)</span><span class=\"sr-only\">Reminder text</span></span><span class=\"reminder\">step, add a lore counter. Sacrifice after III.)</span></span></p><p>I "

  Spec.it s "CR 604.1 an ability a permanent's own static ability grants it reads as printed: a Sliver and Gobhobbler Rats alone"
    . Foldable.for_ ["Gobhobbler Rats", "Sentinel Sliver"]
    $ \name -> do
      printing <- S.printingOf s registry name
      let (oid, gs) = S.addPermanent printing S.alice (Setup.emptyGame S.bothPlayers)
          card = Printing.card printing
          lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
          shown = Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
          printedText = foldMap Text.lines (Face.oracleText (NonEmpty.head (Card.Type.faces card)))
      Spec.assertEqWith s (name <> ": the sheet") (fmap (Card.oracle lookUp) shown) (Just (Right printedText))
      -- With no cards in hand the grant applies, and the view carries it.
      Spec.assertBool s (Maybe.isJust (shown >>= ObjectView.ownEffects)) (name <> ": its own effects apply")

  Spec.it s "CR 113.12 a sheet words the static and rule abilities a resolution's grant gave" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    anthem <- S.printingOf s registry "Glorious Anthem"
    warrior <- S.printingOf s registry "Phantom Warrior"
    let (oid, gs) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        statics = fmap GrantedAbility.Static (Face.staticAbilities (S.combinedFace anthem))
        rules = [GrantedAbility.Rules mempty {RuleAbilities.combatRestrictions = Face.combatRestrictions (S.combinedFace warrior)}]
        granted = Foldable.foldr (S.withEffect oid . Modification.GainAbility) gs (statics <> rules)
        lookUp name = Right (if name == Face.name (S.combinedFace bears) then Just (Printing.card bears) else Nothing) :: Either () (Maybe Card.Type.Card)
        shown = Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) granted))
    Spec.assertEqWith s "the sheet" (fmap (Card.oracle lookUp) shown) (Just (Right [Text.pack "Creatures you control get +1/+1.", Text.pack "Grizzly Bears can't be blocked."]))

  Spec.it s "CR 305.7 / 305.6 a land Blood Moon strips reads as the Mountain's intrinsic mana ability" $ do
    tomb <- S.printingOf s registry "Ancient Tomb"
    moon <- S.printingOf s registry "Blood Moon"
    let (oid, gs) = S.addPermanent tomb S.alice (snd (S.addPermanent moon S.bob (Setup.emptyGame S.bothPlayers)))
        lookUp name = Right (if name == Face.name (NonEmpty.head (Card.Type.faces (Printing.card tomb))) then Just (Printing.card tomb) else Nothing) :: Either () (Maybe Card.Type.Card)
        shown = Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
    Spec.assertEqWith s "the sheet" (fmap (Card.oracle lookUp) shown) (Just (Right [Text.pack "({T}: Add {R}.)"]))

  Spec.it s "CR 305.7 a creature land Blood Moon strips reads as the Mountain's intrinsic mana ability, its static ability gone" $ do
    -- Ashaya makes the Lord a Forest land, and Blood Moon then sets it to
    -- Mountain.
    lord <- S.printingOf s registry "Lord of Atlantis"
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    moon <- S.printingOf s registry "Blood Moon"
    let (oid, gs) = S.addPermanent lord S.alice (snd (S.addPermanent ashaya S.alice (snd (S.addPermanent moon S.bob (Setup.emptyGame S.bothPlayers)))))
        lookUp name = Right (if name == Face.name (NonEmpty.head (Card.Type.faces (Printing.card lord))) then Just (Printing.card lord) else Nothing) :: Either () (Maybe Card.Type.Card)
        shown = Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
    Spec.assertEqWith s "the sheet" (fmap (Card.oracle lookUp) shown) (Just (Right [Text.pack "({T}: Add {R}.)"]))

  Spec.it s "CR 608.2h / 305.7 a creature land Blood Moon stripped reads as stripped once it has died" $ do
    -- The sheet of the departed id is built from its last known information
    -- (Wording.recalled), as a log entry naming it opens.
    lord <- S.printingOf s registry "Lord of Atlantis"
    ashaya <- S.printingOf s registry "Ashaya, Soul of the Wild"
    moon <- S.printingOf s registry "Blood Moon"
    let (oid, gs) = S.addPermanent lord S.alice (snd (S.addPermanent ashaya S.alice (snd (S.addPermanent moon S.bob (Setup.emptyGame S.bothPlayers)))))
        killed = S.runPure S.identityAnswer gs (Event.destroy Settle.none Regenerability.Regenerable [oid])
        lookUp name = Right (if name == Face.name (NonEmpty.head (Card.Type.faces (Printing.card lord))) then Just (Printing.card lord) else Nothing) :: Either () (Maybe Card.Type.Card)
        view = PlayerView.viewFor (Viewpoint.Seat S.alice) killed
    Spec.assertBool s (Foldable.all ((/= oid) . ObjectView.object) (PlayerView.Type.battlefield view)) "the Lord has left"
    Spec.assertEqWith s "the sheet" (fmap (Card.oracle lookUp) (Wording.recalled view oid)) (Just (Right [Text.pack "({T}: Add {R}.)"]))

  Spec.it s "CR 709.4c / 709.5 a Room's sheet checks the abilities of the doors it has, as one" $ do
    -- Opalescence makes the Room a creature for Humility to strip and
    -- Levitation to give flying.
    room <- S.printingOf s registry "Bottomless Pool"
    opalescence <- S.printingOf s registry "Opalescence"
    humility <- S.printingOf s registry "Humility"
    levitation <- S.printingOf s registry "Levitation"
    let card = Printing.card room
        lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
        sheetOf doors gs0 =
          let (oid, gs1) = S.addPermanent room S.alice gs0
              gs = gs1 {GameState.objects = Map.adjust (\o -> o {Object.unlockedHalves = Set.fromList doors}) oid (GameState.objects gs1)}
           in fmap (Card.oracle lookUp) (Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)))
        animated = snd (S.addPermanent opalescence S.bob (Setup.emptyGame S.bothPlayers))
        stripped = snd (S.addPermanent humility S.bob animated)
        flying = snd (S.addPermanent levitation S.alice animated)
        headedAs suffix f = (CardName.unwrap (Face.name f) <> Text.pack suffix) : foldMap Text.lines (Face.oracleText f)
        printedText = foldMap (headedAs ":") (Card.Type.faces card)
        pool = headedAs ":" (NonEmpty.head (Card.Type.faces card))
        locker = foldMap (headedAs " (locked):") (NonEmpty.tail (Card.Type.faces card))
        shut = foldMap (headedAs " (locked):") (Card.Type.faces card)
        both = [RoomHalf.LeftHalf, RoomHalf.RightHalf]
    Spec.assertEqWith s "both doors, as printed" (sheetOf both (Setup.emptyGame S.bothPlayers)) (Just (Right printedText))
    Spec.assertEqWith s "one door, as printed, the other locked" (sheetOf [RoomHalf.LeftHalf] (Setup.emptyGame S.bothPlayers)) (Just (Right (pool <> locker)))
    -- One side for both, which the sheet heads with the object's names.
    Spec.assertEqWith s "both doors, stripped" (sheetOf both stripped) (Just (Right [Text.pack "It has no abilities."]))
    Spec.assertEqWith s "the open door stripped, the locked one printed" (sheetOf [RoomHalf.LeftHalf] stripped) (Just (Right ([Text.pack "Bottomless Pool:", Text.pack "It has no abilities."] <> locker)))
    Spec.assertEqWith s "no door, both locked" (sheetOf [] (Setup.emptyGame S.bothPlayers)) (Just (Right shut))
    Spec.assertEqWith s "no door, given flying" (sheetOf [] flying) (Just (Right (Text.pack "Flying" : shut)))

  Spec.it s "CR 709.4 a split card's sheet checks its halves as one, and can't word the second half's spell" $ do
    wearTear <- S.printingOf s registry "Wear"
    lier <- S.printingOf s registry "Lier, Disciple of the Drowned"
    let card = Printing.card wearTear
        lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
        headed f = (CardName.unwrap (Face.name f) <> Text.pack ":") : foldMap Text.lines (Face.oracleText f)
        printedText = foldMap headed (Card.Type.faces card)
        sheetIn zone gs0 =
          let (oid, gs) = S.addObjectIn zone wearTear S.alice gs0
              seat = Foldable.find ((== S.alice) . SeatView.player) (PlayerView.Type.seats (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
           in fmap (Card.oracle lookUp) (seat >>= Foldable.find ((== oid) . ObjectView.object) . (\v -> SeatView.hand v <> SeatView.graveyard v))
        withLier = snd (S.addPermanent lier S.alice (Setup.emptyGame S.bothPlayers))
    Spec.assertEqWith s "in hand" (sheetIn Zone.Hand withLier) (Just (Right printedText))
    -- The note on the first half's side.
    Spec.assertEqWith s "given flashback" (sheetIn Zone.Graveyard withLier) (Just (Right (take 1 printedText <> [Text.pack "Its abilities have changed; this text may be out of date."] <> drop 1 printedText)))

  Spec.it s "CR 104.3a the question's foot carries the auto-pass level and the turn bar the settings button, whose concession leaves at once" $ do
    let request = requestFor S.threePlayerGame (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        asked = Question.Web.view Wording.unnamed request Question.Web.blank
        watched = Maybe.fromMaybe (Html.text Text.empty) (Question.Web.watching Wording.unnamed (Just S.alice) [] False request Question.Web.blank)
        within prefix = Html.search (Text.isPrefixOf (Text.pack prefix) . Html.toText)
        conceding html = within "<button class=\"settings-button\"" html >>= \path -> Html.handler (Text.pack "concede") path html
        foot html = within "<div class=\"foot\"" html >>= \path -> Html.at path html
        prompt = within "<section class=\"prompt\"" asked >>= \path -> Html.at path asked
        level html = foot html >>= \inner -> Html.labelled (Text.pack "button") (Text.pack "Auto") inner >>= \path -> Html.handler (Text.pack "click") path inner
        stepped pending = fmap (\event -> Question.Web.step Wording.unnamed pending Set.empty event Text.empty) (conceding (Question.Web.view Wording.unnamed pending Question.Web.blank))
    Spec.assertEqWith s "the menu's Concede leaves at once" (stepped request) (Just Question.Web.MkConceded)
    Spec.assertEqWith s "CR 724.6 its own, where the seat decides for another" (stepped request {Request.question = (Request.question request) {Question.for = Just S.bob}}) (Just Question.Web.MkConceded)
    Spec.assertEqWith s "CR 730.1a in a subgame too" (stepped request {Request.depth = 1}) (Just Question.Web.MkConceded)
    Spec.assertEqWith s "and while the engine moves on, the board only watched" (conceding watched) (Just Question.Web.MkConcede)
    Spec.assertEqWith s "the level is chosen in the foot" (level asked) (Just (Question.Web.MkLevel Stops.auto))
    Spec.assertEqWith s "and while watching" (level watched) (Just (Question.Web.MkLevel Stops.auto))
    Spec.assertBool s (maybe False (Text.isInfixOf (Text.pack "aria-pressed=\"false\">Auto</button>") . Html.toText) (foot watched)) "not disabled while watching"
    Spec.assertBool s (maybe False (not . Text.isInfixOf (Text.pack "Concede") . Html.content) prompt) "the prompt does not concede"

  Spec.it s "CR 104.3a / 104.2a the menu concedes at once at any question of a game, which ends one of two" $ do
    let choosing gs = requestFor gs (Prompt.DeclareMulligan (Decider.MkDecider S.alice) S.alice (MulliganOffer.MkMulliganOffer 0 1))
        menu = Html.search (Text.isPrefixOf (Text.pack "<button class=\"settings-button\"") . Html.toText)
        conceding request = let html = Question.Web.view Wording.unnamed request Question.Web.blank in menu html >>= \path -> Html.handler (Text.pack "concede") path html
        stepped request = fmap (\event -> Question.Web.step Wording.unnamed request Set.empty event Text.empty) (conceding request)
    Spec.assertEqWith s "at priority" (stepped (requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass]))) (Just Question.Web.MkConceded)
    Spec.assertEqWith s "at another question" (stepped (choosing (Setup.emptyGame S.bothPlayers))) (Just Question.Web.MkConceded)
    Spec.assertEqWith s "at another question of a game of three" (stepped (choosing S.threePlayerGame)) (Just Question.Web.MkConceded)
    Spec.assertEqWith s "and of a subgame (CR 730.1a)" (stepped (choosing (Setup.emptyGame S.bothPlayers)) {Request.depth = 1}) (Just Question.Web.MkConceded)
    Spec.assertEqWith s "not before the game begins (CR 103.1)" (conceding (choosing S.threePlayerGame) {Request.view = Nothing}) Nothing

  Spec.it s "CR 117.1 the board watched says no one holds priority, not redrawn as it passes" $ do
    let gs = inMain (Setup.emptyGame S.bothPlayers)
        request = requestFor gs {GameState.turn = (GameState.turn gs) {TurnRegisters.priority = Just S.alice}} (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        asked = Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank)
        watched = maybe Text.empty Html.toText (Question.Web.watching Wording.unnamed (Just S.alice) [] False request Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "You have priority") asked) "asked"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "You have priority") watched)) "watching"

  Spec.it s "CR 103.8 a mulligan is before the first turn: no one's turn, no step lit" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.DeclareMulligan (Decider.MkDecider S.alice) S.alice (MulliganOffer.MkMulliganOffer 0 1))
        page = Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank)
        watched = maybe Text.empty Html.toText (Question.Web.watching Wording.unnamed (Just S.alice) [] False request Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "<p class=\"turn-label\"><strong>Before the first turn</strong></p>") page) ("the turn bar: " <> Text.unpack page)
    Spec.assertBool s (Text.isInfixOf (Text.pack "<p class=\"eyebrow moment\">Before the first turn</p>") page) "above the prompt"
    Spec.assertBool s (not (Foldable.any (\x -> Text.isInfixOf x page) [Text.pack "untap step", Text.pack "aria-current=\"step\"", Text.pack "Your turn"])) "no step, no turn"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Waiting for the game to begin") watched) "watching"

  Spec.it s "the turn bar's menu leaves the game while the seat is asked, and while the engine moves on" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        asked = Question.Web.view Wording.unnamed request Question.Web.blank
        watched = Maybe.fromMaybe (Html.text Text.empty) (Question.Web.watching Wording.unnamed (Just S.alice) [] False request Question.Web.blank)
        menu = Html.search (Text.isPrefixOf (Text.pack "<button class=\"settings-button\"") . Html.toText)
        home html = menu html >>= \path -> Html.handler (Text.pack "home") path html
    Spec.assertEqWith s "asked" (home asked) (Just (Question.Web.MkAway Question.Web.MkHome))
    Spec.assertEqWith s "watching" (home watched) (Just (Question.Web.MkAway Question.Web.MkHome))
    Spec.assertBool s (not (Text.isInfixOf (Text.pack ">Home</button>") (Html.toText asked))) "no Home button of its own"

  Spec.it s "the turn bar's menu leads to the table's screen on the host's page alone, whether its seat is asked or watches" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        pages screen = [Question.Web.view Wording.unnamed request screen, Maybe.fromMaybe (Html.text Text.empty) (Question.Web.watching Wording.unnamed (Just S.alice) [S.bob] False request screen)]
        table html = Html.search (Text.isPrefixOf (Text.pack "<button class=\"settings-button\"") . Html.toText) html >>= \path -> Html.handler (Text.pack "table") path html
    Spec.assertEqWith s "the host's" (fmap table (pages Question.Web.blank {Question.Web.hosts = True})) (replicate 2 (Just (Question.Web.MkAway Question.Web.MkTable)))
    Spec.assertEqWith s "a guest's" (fmap table (pages Question.Web.blank)) [Nothing, Nothing]

  Spec.it s "the board kept while another browser's seat decides names it, and a card read there offers no action" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, gs) = S.addObjectIn Zone.Hand mountain S.alice (inMain (Setup.emptyGame S.bothPlayers))
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Play land Nothing])
        waiting deciding = maybe Text.empty Html.toText (Question.Web.watching Wording.unnamed (Just S.alice) deciding False request Question.Web.blank {Question.Web.reading = Just (Card.MkReading land [] True Nothing)})
    Spec.assertBool s (Text.isInfixOf (Text.pack "Waiting for Player 2 to decide") (waiting [S.bob])) "the seat deciding, named"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "Waiting for") (waiting []))) "none named while the engine moves on"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<section class=\"sheet c-land\"><header><h2>Mountain</h2>") (waiting [S.bob])) "the card read"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "Play Mountain") (waiting [S.bob]))) "its sheet offers nothing"

  Spec.it s "CR 104.3a while another browser's seat decides, the menu leaves the game and concedes" $ do
    let request = requestFor S.threePlayerGame (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        waiting conceded = Maybe.fromMaybe (Html.text Text.empty) (Question.Web.watching Wording.unnamed (Just S.alice) [S.bob] conceded request Question.Web.blank)
        menu = Html.search (Text.isPrefixOf (Text.pack "<button class=\"settings-button\"") . Html.toText)
        on name html = menu html >>= \path -> Html.handler (Text.pack name) path html
    Spec.assertEqWith s "leaves" (on "home" (waiting False)) (Just (Question.Web.MkAway Question.Web.MkHome))
    Spec.assertEqWith s "concedes" (on "concede" (waiting False)) (Just Question.Web.MkConcede)
    Spec.assertEqWith s "and once conceded, leaves" (on "home" (waiting True)) (Just (Question.Web.MkAway Question.Web.MkHome))
    Spec.assertEqWith s "but concedes no more" (on "concede" (waiting True)) Nothing

  Spec.it s "CR 402.3 a request the screen's seat was not asked draws no board of the seat asked" $ do
    elves <- S.printingOf s registry "Llanowar Elves"
    let (_, gs) = S.addObjectIn Zone.Hand elves S.bob (Setup.emptyGame S.bothPlayers)
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.bob) S.bob [Action.Pass])
        sees facing = maybe False (Text.isInfixOf (Text.pack "Llanowar Elves") . Html.content) (Question.Web.watching Wording.unnamed facing [] False request Question.Web.blank)
    Spec.assertBool s (sees (Just S.bob)) "the seat faced sees its hand"
    Spec.assertBool s (not (sees (Just S.alice))) "another seat faced sees nothing of it"
    Spec.assertBool s (not (sees Nothing)) "nor does a screen facing no one"

  Spec.it s "a question's answers stay out of what scrolls, Pass last beside the menu of other ways to" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, gs) = S.addObjectIn Zone.Hand mountain S.alice (inMain (Setup.emptyGame S.bothPlayers))
        priority = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Play land Nothing])
        attack = requestFor gs (Prompt.DeclareAttackers (Decider.MkDecider S.alice) S.alice [land])
        mulligan = requestFor gs (Prompt.DeclareMulligan (Decider.MkDecider S.alice) S.alice (MulliganOffer.MkMulliganOffer 0 1))
        part name html = filter (Text.isPrefixOf (Text.pack ("<div class=\"" <> name <> "\"")) . Html.toText) (Html.elements (Text.pack "div") html)
        buttons name = fmap (Text.unpack . Html.spoken) . foldMap (Html.elements (Text.pack "button")) . part name
        shown request = Question.Web.view Wording.unnamed request Question.Web.blank
        waiting = Question.Web.watching Wording.unnamed (Just S.alice) [S.bob] False priority Question.Web.blank
        menus = fmap (Text.unpack . Html.spoken) . foldMap (Html.elements (Text.pack "summary")) . part "foot"
    Spec.assertEqWith s "what scrolls" (buttons "question" (shown priority)) []
    Spec.assertEqWith s "the foot" (take 4 (buttons "foot" (shown priority))) ["End turn", "Pass", "Pass to end step", "Pass until a spell or ability"]
    Spec.assertEqWith s "the menu beside Pass" (menus (shown priority)) ["More ways to pass", "Automatic passing: Standard", "Customize"]
    Spec.assertEqWith s "an attack's answers" (take 2 (buttons "foot" (shown attack))) ["No attack", "Attack with all"]
    Spec.assertEqWith s "a mulligan's" (take 2 (buttons "foot" (shown mulligan))) ["Keep", "Mulligan"]
    Spec.assertEqWith s "the stops by themselves without a Pass" (menus (shown attack)) ["Automatic passing: Standard", "Customize"]
    Spec.assertEqWith s "and while others decide" (fmap menus waiting) (Just ["Automatic passing: Standard", "Customize"])

  Spec.it s "CR 602.1a an activated ability is offered by its Oracle text" $ do
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let (oid, gs) = S.addPermanent sorcerer S.alice (inMain (Setup.emptyGame S.bothPlayers))
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice (Action.Pass : fmap (Action.Activate oid) (Projection.abilitiesOf oid gs)))
        shown reading = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.reading = reading})
        -- The tap symbol is drawn, so the text around it is matched.
        labelled = Text.isInfixOf (Text.pack ": Prodigal Sorcerer deals 1 damage to any target.") . shown
    Spec.assertBool s (labelled (Just (Card.MkReading oid [] True Nothing))) "labelled, on its sheet"
    Spec.assertBool s (not (labelled Nothing)) "not in the prompt"

  Spec.it s "CR 602.1a / 700.7 an ability's button, sheet and stack entry word it alike, \"This creature\" as its card does" $ do
    brigade <- S.printingOf s registry "Goblin Balloon Brigade"
    mountain <- S.printingOf s registry "Mountain"
    let (oid, gs) = S.addPermanent brigade S.alice (inMain (S.landsInPlay mountain 1))
        card = Printing.card brigade
        lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
        printedLine = Text.pack "{R}: This creature gains flying until end of turn."
        abilities = Projection.abilitiesOf oid gs
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice (Action.Pass : fmap (Action.Activate oid) abilities))
        board = PlayerView.viewFor (Viewpoint.Seat S.alice) gs
        texts = Card.written lookUp board
    Spec.assertEqWith s "the sheet" (fmap (Card.oracle lookUp) (Wording.recalled board oid)) (Just (Right [printedLine]))
    Spec.assertEqWith s "the button" (Map.lookup oid (Question.Web.actionsByObject Wording.unnamed texts request)) (Just [(1, Text.pack "Goblin Balloon Brigade: " <> printedLine)])
    case abilities of
      [ability] -> do
        let activated = S.runPure S.identityAnswer gs (Activate.activateAbility S.alice oid ability)
            board' = PlayerView.viewFor (Viewpoint.Seat S.alice) activated
        Spec.assertEqWith s "the stack entry" (fmap (Card.stackDetail Wording.unnamed (Card.written lookUp board') board') (PlayerView.Type.stack board')) [[Text.pack "\"" <> printedLine <> Text.pack "\""]]
      _ -> Spec.assertFailure s ("one activated ability: " <> show (Foldable.length abilities))

  Spec.it s "CR 201.5c an ability's button calls a legendary creature by its first name, as its card does" $ do
    rasputin <- S.printingOf s registry "Rasputin Dreamweaver"
    let (oid, gs) = S.addPermanent rasputin S.alice (inMain (Setup.emptyGame S.bothPlayers))
        card = Printing.card rasputin
        lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice (Action.Pass : fmap (Action.Activate oid) (Projection.abilitiesOf oid gs)))
        texts = Card.written lookUp (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)
    Spec.assertEqWith s "the button" (fmap (take 1) (Map.lookup oid (Question.Web.actionsByObject Wording.unnamed texts request))) (Just [(1, Text.pack "Rasputin Dreamweaver: Remove a dream counter from Rasputin: Add {C}.")])

  Spec.it s "CR 716.3d / 702.34a / 903.8 a cast's button names where the card is cast from, unless its seat's hand" $ do
    tactician <- S.printingOf s registry "Ardenvale Tactician"
    twice <- S.printingOf s registry "Think Twice"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (held, gs1) = S.addObjectIn Zone.Hand tactician S.alice (inMain (Setup.emptyGame S.bothPlayers))
        (exiled, gs2) = S.addObjectIn Zone.Exile tactician S.alice gs1
        (yours, gs3) = S.addObjectIn Zone.Graveyard twice S.alice gs2
        (theirs, gs4) = S.addObjectIn Zone.Graveyard twice S.bob gs3
        (commander, gs) = S.addObjectIn Zone.Command bears S.alice gs4
        cast oid n = Action.Cast oid (CardName.MkCardName (Text.pack n)) Facing.FaceUp
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, cast held "Ardenvale Tactician", cast exiled "Ardenvale Tactician", cast yours "Think Twice", cast theirs "Think Twice", cast commander "Grizzly Bears"])
        named = Naming.MkNaming (Map.singleton S.bob (Text.pack "Maya"))
        button oid = Map.lookup oid (Question.Web.actionsByObject named Map.empty request)
    Spec.assertEqWith s "from hand, as ever" (button held) (Just [(1, Text.pack "Cast Ardenvale Tactician")])
    Spec.assertEqWith s "from exile" (button exiled) (Just [(2, Text.pack "Cast Ardenvale Tactician from exile")])
    Spec.assertEqWith s "from your graveyard" (button yours) (Just [(3, Text.pack "Cast Think Twice from your graveyard")])
    Spec.assertEqWith s "from another's graveyard, by its owner" (button theirs) (Just [(4, Text.pack "Cast Think Twice from Maya's graveyard")])
    Spec.assertEqWith s "from the command zone" (button commander) (Just [(5, Text.pack "Cast Grizzly Bears from the command zone")])
    -- Each button by its accessible name: its title, and the icons it draws.
    let faces = do
          b@(Html.MkElement node) <- foldMap (Html.elements (Text.pack "button")) (Question.Web.form named request Map.empty Set.empty Nothing Text.empty)
          pure (Html.spoken b, (Html.propertyOf (Text.pack "title") node, glyphs b))
        face n = lookup (Text.pack n) faces
        drawn t g = Just (Just (Text.pack t), [Text.pack g])
    Spec.assertEqWith s "from exile, drawn" (face "Cast Ardenvale Tactician from exile") (drawn "from exile" "#ui-exile")
    Spec.assertEqWith s "from your graveyard, drawn" (face "Cast Think Twice from your graveyard") (drawn "from your graveyard" "#ui-graveyard")
    Spec.assertEqWith s "from another's graveyard, in words" (face "Cast Think Twice from Maya's graveyard") (Just (Nothing, []))
    Spec.assertEqWith s "from the command zone, drawn" (face "Cast Grizzly Bears from the command zone") (drawn "from the command zone" "#ui-command")
    Spec.assertEqWith s "from hand, by its card alone" (face "Cast Ardenvale Tactician") Nothing

  Spec.it s "CR 702.37c / 702.168b / 708.4 a face-down cast's button names the keyword it uses, apart from the face-up cast's" $ do
    forest <- S.printingOf s registry "Forest"
    island <- S.printingOf s registry "Island"
    mountain <- S.printingOf s registry "Mountain"
    rider <- S.printingOf s registry "Snowhorn Rider"
    smuggler <- S.printingOf s registry "Bubble Smuggler"
    -- Seven lands pay {3}{G}{U}{R} and {3}, so each card offers both casts.
    let lands = S.landsFor mountain S.alice 4 (S.landsFor island S.alice 2 (S.landsInPlay forest 1))
        (gs1, riderId) = S.handOne rider lands
        (smugglerId, gs) = S.addObjectIn Zone.Hand smuggler S.alice gs1
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice (Engine.Action.legalActions S.alice gs))
        labels oid = fmap (fmap snd) (Map.lookup oid (Question.Web.actionsByObject Wording.unnamed Map.empty request))
    Spec.assertEqWith s "CR 702.37c the morph cast names morph" (labels riderId) (Just (fmap Text.pack ["Cast Snowhorn Rider", "Cast Snowhorn Rider face down (morph)"]))
    Spec.assertEqWith s "CR 702.168b the disguise cast names disguise" (labels smugglerId) (Just (fmap Text.pack ["Cast Bubble Smuggler", "Cast Bubble Smuggler face down (disguise)"]))

  Spec.it s "CR 608.2g / 702.37c a cast offered during a resolution names its facing" $ do
    marauder <- S.printingOf s registry "Skirk Marauder"
    let (oid, gs) = S.addObjectIn Zone.Exile marauder S.alice (inMain (Setup.emptyGame S.bothPlayers))
        name = CardName.MkCardName (Text.pack "Skirk Marauder")
        down = Facing.faceDown FaceDownReason.Morphed
        decider = Decider.MkDecider S.alice
        drawn part request = Text.isInfixOf (Text.pack part) (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank))
        both = requestFor gs $ Prompt.ChooseOfferedCastSpell decider S.alice ((oid, name, Facing.FaceUp) :| [(oid, name, down)])
    Spec.assertBool s (drawn "Skirk Marauder, face down (morph)" both) "the face-down option"
    Spec.assertBool s (drawn "Cast Skirk Marauder face down (morph)?" (requestFor gs (Prompt.OfferedCast decider S.alice oid name down))) "the face-down cast's heading"
    Spec.assertBool s (drawn "Cast Skirk Marauder?" (requestFor gs (Prompt.OfferedCast decider S.alice oid name Facing.FaceUp))) "the face-up cast's heading"

  Spec.it s "a zone's chip draws its icon, its name read aloud" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (_, gs1) = S.addObjectIn Zone.Graveyard bears S.alice (inMain (Setup.emptyGame S.bothPlayers))
        (_, gs) = S.addObjectIn Zone.Ante bears S.alice gs1
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        page = Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)
        chips = fmap (\summary -> (Html.spoken summary, glyphs summary)) (Html.elements (Text.pack "summary") page)
    Spec.assertEqWith s "the graveyard's chip" (filter (Text.isPrefixOf (Text.pack "Graveyard") . fst) chips) [(Text.pack "Graveyard1", [Text.pack "#ui-graveyard"])]
    Spec.assertEqWith s "the ante's chip" (filter (Text.isPrefixOf (Text.pack "Ante") . fst) chips) [(Text.pack "Ante1", [Text.pack "#ui-ante"])]

  Spec.it s "CR 702.26b / 702.26g phased-out permanents are a chip by the seat's counts, opening to each with its attachment after it" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    unholyStrength <- S.printingOf s registry "Unholy Strength"
    let (host, g1) = S.addPermanent piker S.alice (inMain (Setup.emptyGame S.bothPlayers))
        (other, g2) = S.addPermanent piker S.alice g1
        (aura, g3) = S.addPermanent unholyStrength S.alice g2
        g4 = S.attach aura host g3
        gs =
          g4
            { GameState.battlefield = Foldable.foldr Set.delete (GameState.battlefield g4) [host, aura, other],
              GameState.phasedOut = Map.fromList [(other, PhasedOut.Directly S.alice), (host, PhasedOut.Directly S.alice), (aura, PhasedOut.Indirectly S.alice)]
            }
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        page = Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)
        chips = fmap (\summary -> (Html.spoken summary, glyphs summary)) (Html.elements (Text.pack "summary") page)
        token = Text.pack . show . ObjectId.unwrap
        objectsIn html = do
          Html.MkElement node <- Html.elements (Text.pack "button") html
          Maybe.maybeToList (Html.propertyOf (Text.pack "data-object") node)
        piles = filter (Text.isInfixOf (Text.pack "Phased out") . Html.spoken) (Html.elements (Text.pack "details") page)
    Spec.assertEqWith s "the chip" (filter (Text.isPrefixOf (Text.pack "Phased out") . fst) chips) [(Text.pack "Phased out3", [Text.pack "#ui-phased-out"])]
    Spec.assertEqWith s "opening to each, the Aura after its host" (fmap objectsIn piles) [fmap token [host, aura, other]]
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "row phased") (Html.toText page))) "no row of tiles"

  Spec.describe s "CR 402.3 another seat's hand is a chip opening to the cards seen and a back for each of the rest" $ do
    let marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        pageOf gs = Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)
        token = Text.pack . show . ObjectId.unwrap
        -- Bob's hand of a creature, a land and a spell, by id.
        dealt = do
          held <- traverse (S.printingOf s registry) ["Grizzly Bears", "Forest", "Lightning Bolt"]
          let deal (ids, g) printing = let (oid, g') = S.addObjectIn Zone.Hand printing S.bob g in (ids <> [oid], g')
          pure (Foldable.foldl' deal ([], inMain (Setup.emptyGame S.bothPlayers)) held)
        seen oid gs = gs {GameState.objects = Map.adjust (\o -> o {Object.revealed = Set.singleton RevealWindow.UntilPriority}) oid (GameState.objects gs)}
        property name html = case html of
          Html.MkElement node -> Html.propertyOf (Text.pack name) node
          Html.MkText _ -> Nothing
        handsOf page = filter (Foldable.any (Text.isPrefixOf (Text.pack "Hand, ") . Html.spoken) . Html.elements (Text.pack "summary")) (Html.elements (Text.pack "details") page)
        objectsIn = Maybe.mapMaybe (property "data-object") . Html.elements (Text.pack "button")
        backsIn = filter ((== Just (Text.pack "card-back")) . property "class") . Html.elements (Text.pack "span")
        chipsOf hands = fmap Html.spoken (foldMap (Html.elements (Text.pack "summary")) hands)
        heldOpen = Maybe.isJust . property "open"
    Spec.it s "CR 701.20a every card under Telepathy, with no back" $ do
      telepathy <- S.printingOf s registry "Telepathy"
      (ids, g) <- dealt
      let page = pageOf (snd (S.addPermanent telepathy S.alice g))
          hands = handsOf page
      Spec.assertEqWith s "the chip" (chipsOf hands) [Text.pack "Hand, 3 cards, 3 seen"]
      Spec.assertEqWith s "every card a tile" (fmap (Set.fromList . objectsIn) hands) [Set.fromList (fmap token ids)]
      Spec.assertEqWith s "no backs" (Foldable.length (foldMap backsIn hands)) 0
      Spec.assertBool s (not (Text.isInfixOf (Text.pack "Seen in hand") (Html.toText page))) "no strip"
    Spec.it s "CR 400.2 only backs where none is seen, naming no card or object" $ do
      (_, g) <- dealt
      let hands = handsOf (pageOf g)
          source = foldMap Html.toText hands
      Spec.assertEqWith s "the chip" (chipsOf hands) [Text.pack "Hand, 3 cards"]
      Spec.assertEqWith s "a back each" (Foldable.length (foldMap backsIn hands)) 3
      Spec.assertEqWith s "one name for them all" (Maybe.mapMaybe (property "aria-label") (foldMap (Html.elements (Text.pack "div")) hands)) [Text.pack "3 unseen cards"]
      Spec.assertEqWith s "nothing telling" (filter (\x -> Text.isInfixOf (Text.pack x) source) ["data-object", "<button", "Grizzly Bears", "Forest", "Lightning Bolt"]) []
      Spec.assertEqWith s "closed" (fmap heldOpen hands) [False]
    Spec.it s "CR 701.20a a tile for the one card revealed, and backs for the others" $ do
      (ids, g) <- dealt
      let hands = handsOf (pageOf (Foldable.foldl' (flip seen) g (take 1 ids)))
      Spec.assertEqWith s "the chip" (chipsOf hands) [Text.pack "Hand, 3 cards, 1 seen"]
      Spec.assertEqWith s "the tile" (foldMap objectsIn hands) (fmap token (take 1 ids))
      Spec.assertEqWith s "the backs" (Foldable.length (foldMap backsIn hands)) 2
    Spec.it s "CR 400.2 a card seen earlier is a dimmed tile after those seen now, only to be read, in place of a back" $ do
      (ids, g) <- dealt
      let told oid gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.events = TurnRegisters.events (GameState.turn gs) |> LoggedEvent.MkLoggedEvent {LoggedEvent.group = EventGroup.first, LoggedEvent.event = GameEvent.Revealed (Revealed.MkRevealed S.bob oid RevealCause.Ordinary (Projection.project oid gs)), LoggedEvent.audience = Nothing}}}
          -- The Bears revealed and hidden again, the Forest revealed now, the Bolt never.
          (bears, forest) = case ids of
            b : f : _ -> ([b], [f])
            _ -> ([], [])
          view = PlayerView.viewFor (Viewpoint.Seat S.alice) (Foldable.foldl' (flip seen) (Foldable.foldl' (flip told) g bears) forest)
          -- Every tile offered to a pick (Left), and read by a long press.
          offering = Board.MkMarks (\o -> let oid = ObjectView.object o in Card.MkCue ["choosable"] (Left oid) (Just (Left oid, Left oid, Right oid)) Nothing []) (const Nothing) (const Nothing)
          hands = handsOf (Board.view Wording.unnamed offering Map.empty view)
          tiles = foldMap (Html.elements (Text.pack "button")) hands
          classes tile = foldMap Text.words (property "class" tile)
          dimmed = filter (Foldable.elem (Text.pack "remembered") . classes) tiles
      Spec.assertEqWith s "the chip" (chipsOf hands) [Text.pack "Hand, 3 cards, 1 seen, 1 seen earlier"]
      Spec.assertEqWith s "seen now, then seen earlier" (foldMap objectsIn hands) (fmap token (forest <> bears))
      Spec.assertEqWith s "the backs" (Foldable.length (foldMap backsIn hands)) 1
      Spec.assertEqWith s "the one dimmed" (Maybe.mapMaybe (property "data-object") dimmed) (fmap token bears)
      Spec.assertEqWith s "its title" (Maybe.mapMaybe (property "title") tiles) [Text.pack "Seen earlier"]
      Spec.assertEqWith s "its name" (fmap (Text.isSuffixOf (Text.pack ", Seen earlier") . Html.spoken) tiles) [False, True]
      Spec.assertEqWith s "a tap picks the one and reads the other" (fmap (Html.handler (Text.pack "click") Seq.empty) tiles) (fmap (Just . Left) forest <> fmap (Just . Right) bears)
      Spec.assertBool s (not (Foldable.any (Foldable.elem (Text.pack "choosable") . classes) dimmed)) "not marked as a pick"
      Spec.assertEqWith s "its sheet has it to show" (fmap (fmap ObjectView.owner . Wording.recalled view) bears) (fmap (const (Just S.bob)) bears)
    Spec.it s "an empty hand is a plain chip, as the seat's own is" $ do
      bears <- S.printingOf s registry "Grizzly Bears"
      let page = pageOf (snd (S.addObjectIn Zone.Hand bears S.alice (inMain (Setup.emptyGame S.bothPlayers))))
      Spec.assertEqWith s "no pile" (Foldable.length (Html.elements (Text.pack "details") page)) 0
    Spec.it s "a prompt offering a card in it holds it open, whether or not a tap on the table picks one" $ do
      telepathy <- S.printingOf s registry "Telepathy"
      (ids, g) <- dealt
      let (source, gs) = S.addPermanent telepathy S.alice g
          decider = Decider.MkDecider S.alice
          asked request = fmap heldOpen (handsOf (Question.Web.view Wording.unnamed request Question.Web.blank))
      Spec.assertEqWith s "one of its cards, by the prompt's own tiles" (asked (requestFor gs (Prompt.ChooseCardFromAmong decider S.alice source (NonEmpty.fromList ids)))) [True]
      Spec.assertEqWith s "cards picked on the table" (asked (requestFor gs (Prompt.ChooseDiscard decider S.alice ids 1 Seq.empty))) [True]
      Spec.assertEqWith s "none of them" (asked (requestFor gs (Prompt.ChooseAction decider S.alice [Action.Pass]))) [False]
    Spec.it s "a chip coming or going before it leaves its node, and so the player's opening of it" $ do
      (_, g) <- dealt
      let held who = pageOf g {GameState.turn = (GameState.turn g) {TurnRegisters.priority = who}}
          built patch = case patch of
            Patch.MkReplace _ html -> [html]
            Patch.MkAppend _ html -> Foldable.toList html
            Patch.MkArrange _ sources -> foldMap (\source -> case source of Patch.MkCreated html -> [html]; Patch.MkKept _ -> []) sources
            _ -> []
          remade a b = Foldable.length (foldMap (Html.elements (Text.pack "details")) (foldMap built (Diff.diff (held a) (held b))))
      Spec.assertEqWith s "bob taking priority" (remade Nothing (Just S.bob)) 0
      Spec.assertEqWith s "and passing it" (remade (Just S.bob) Nothing) 0

  Spec.it s "CR 509.1h a blocked attacker has its own tile, so the block's arrow finds it, while alike unblocked attackers share one" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (first, b1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (second, b2) = S.addPermanent bears S.alice b1
        (blocker, b3) = S.addPermanent bears S.bob b2
        fought blocks =
          b3
            { GameState.turn =
                (GameState.turn b3)
                  { TurnRegisters.phase = Phase.Combat CombatStep.DeclareBlockers,
                    TurnRegisters.combat = (TurnRegisters.combat (GameState.turn b3)) {Combat.attackers = Map.fromList [(first, AttackTarget.OfPlayer S.bob), (second, AttackTarget.OfPlayer S.bob)], Combat.blockers = blocks}
                  }
            }
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        page gs = Html.toText (Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
        has gs fragment = Text.isInfixOf (Text.pack fragment) (page gs)
        token = show . ObjectId.unwrap
        blocked = fought (Map.singleton second (Set.singleton blocker))
    Spec.assertBool s (has blocked ("data-blocks=\"" <> token second <> "\"")) "the blocker points at the second attacker"
    Spec.assertBool s (has blocked ("data-object=\"" <> token second <> "\"")) "the blocked attacker has a tile of its own"
    Spec.assertBool s (has (fought Map.empty) ">\x00d7\&2<") "the unblocked attackers share one tile"
    Spec.assertBool s (not (has (fought Map.empty) ("data-object=\"" <> token second <> "\""))) "the second has none"

  Spec.it s "CR 508.1b several opponents have a tab each, saying who is attacked and where to choose, and each attacker names whom it attacks" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (first, b1) = S.addPermanent bears S.alice (Setup.emptyGame S.threePlayers)
        (second, b2) = S.addPermanent bears S.alice b1
        (theirs, b3) = S.addPermanent bears S.carol b2
        fought attackers gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.phase = Phase.Combat CombatStep.DeclareBlockers, TurnRegisters.combat = (TurnRegisters.combat (GameState.turn gs)) {Combat.attackers = Map.fromList attackers}}}
        marks picked = Board.MkMarks (\o -> Card.MkCue (Monad.guard (ObjectView.object o == picked) *> ["choosable"]) (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        shown picked gs = Board.view Wording.unnamed (marks picked) Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)
        tabs = filter (Text.isInfixOf (Text.pack "data-seat-tab") . Html.toText) . Html.elements (Text.pack "button")
        said = fmap Html.spoken . tabs
        has html fragment = Text.isInfixOf (Text.pack fragment) (Html.toText html)
        split = shown first (fought [(first, AttackTarget.OfPlayer S.bob), (second, AttackTarget.OfPlayer S.carol)] b3)
        both = shown theirs (fought [(first, AttackTarget.OfPlayer S.carol), (second, AttackTarget.OfPlayer S.carol)] b3)
        attacked = shown first (fought [(theirs, AttackTarget.OfPlayer S.alice)] b3)
        classes = fmap (Text.takeWhile (/= '"') . Text.drop 1 . Text.dropWhile (/= '"') . Html.toText) . tabs
    Spec.assertEqWith s "a tab each, one attacker coming at each" (said split) (fmap Text.pack ["Player 2 20 1 attacking", "Player 3 20 1 attacking"])
    Spec.assertBool s (Foldable.all (has split) [">\x2192 Player 2<", ">\x2192 Player 3<"]) "each attacker names whom it attacks"
    -- Any permanent will do for the planeswalker: only whose it is matters.
    let walker = shown first (fought [(first, AttackTarget.OfPlaneswalker theirs)] b3)
    Spec.assertEqWith s "CR 508.5 a planeswalker's attacker comes at its controller" (said walker) (fmap Text.pack ["Player 2 20", "Player 3 20 1 attacking"])
    Spec.assertBool s (has walker ">\x2192 Grizzly Bears<") "and names the planeswalker"
    Spec.assertEqWith s "the one with a card to choose" (classes both) (fmap Text.pack ["seat-tab", "seat-tab asked"])
    Spec.assertEqWith s "the one attacking" (classes attacked) (fmap Text.pack ["seat-tab", "seat-tab fighting"])
    let duel = shown first (fought [(first, AttackTarget.OfPlayer S.bob)] (snd (S.addPermanent bears S.bob (snd (S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers))))))
    Spec.assertEqWith s "none against one opponent" (said duel) []

  Spec.it s "CR 303.4 alike permanents with alike attachments share one tile, unless an attachment is picked among" $ do
    forest <- S.printingOf s registry "Forest"
    haven <- S.printingOf s registry "Verdant Haven"
    let (first, g1) = S.addPermanent forest S.alice (Setup.emptyGame S.bothPlayers)
        (second, g2) = S.addPermanent forest S.alice g1
        (one, g3) = S.addPermanent haven S.alice g2
        (other, g4) = S.addPermanent haven S.alice g3
        enchanted = S.attach other second (S.attach one first g4)
        -- Both Havens choosable, so their tiles still look alike.
        marks picked = Board.MkMarks (\o -> Card.MkCue (Monad.guard (Foldable.elem (ObjectView.object o) picked) *> ["choosable"]) (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        page picked gs = Html.toText (Board.view Wording.unnamed (marks picked) Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
        has picked gs fragment = Text.isInfixOf (Text.pack fragment) (page picked gs)
        token = show . ObjectId.unwrap
    Spec.assertBool s (has [] enchanted ">\x00d7\&2<") "the enchanted Forests share one tile"
    Spec.assertBool s (not (has [] enchanted ("data-object=\"" <> token second <> "\""))) "the second Forest has none"
    Spec.assertBool s (not (has [] enchanted ("data-object=\"" <> token other <> "\""))) "nor its Verdant Haven"
    Spec.assertBool s (has [one, other] enchanted ("data-object=\"" <> token other <> "\"")) "Verdant Havens picked among keep their Forests apart"
    Spec.assertBool s (has [] (S.attach other first enchanted) ("data-object=\"" <> token second <> "\"")) "a bare Forest stands apart from an enchanted one"

  Spec.it s "CR 509.1b a creature that can't block stands apart from its twin" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    let (stunned, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
        (twin, g2) = S.addPermanent piker S.alice g1
        (timestamp, g3) = Game.freshTimestamp g2
        row = ActiveObjectProhibition.MkActiveObjectProhibition {ActiveObjectProhibition.source = twin, ActiveObjectProhibition.controller = S.bob, ActiveObjectProhibition.timestamp = timestamp, ActiveObjectProhibition.expiry = Expiry.AtCleanup, ActiveObjectProhibition.what = Prohibition.Block, ActiveObjectProhibition.affected = RestrictedCreatures.Named stunned}
        ruled = g3 {GameState.stored = (GameState.stored g3) {StoredEffects.objectProhibitions = [row]}}
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        page gs = Html.toText (Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs))
        shared gs = Text.isInfixOf (Text.pack ">\x00d7\&2<") (page gs)
    Spec.assertBool s (shared g3) "alike, they share one tile"
    Spec.assertBool s (not (shared ruled)) "one that can't block doesn't"

  Spec.it s "CR 702.29a a keyword's ability is offered and stacked by its keyword, Irrigated Farmland's \"Cycling {2}\"" $ do
    farmland <- S.printingOf s registry "Irrigated Farmland"
    mountain <- S.printingOf s registry "Mountain"
    let (oid, gs) = S.addObjectIn Zone.Hand farmland S.alice (inMain (S.landsInPlay mountain 2))
        abilities = Projection.abilitiesOf oid gs
        request = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice (Action.Pass : fmap (Action.Activate oid) abilities))
        card = Printing.card farmland
        lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
        texts = Card.written lookUp (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)
    Spec.assertEqWith s "the button" (Map.lookup oid (Question.Web.actionsByObject Wording.unnamed texts request)) (Just [(1, Text.pack "Irrigated Farmland: Cycling {2}")])
    case abilities of
      [ability] -> do
        let board = PlayerView.viewFor (Viewpoint.Seat S.bob) (S.runPure S.identityAnswer gs (Activate.activateAbility S.alice oid ability))
        Spec.assertEqWith s "the stack entry" (fmap (Card.stackDetail Wording.unnamed (Card.written lookUp board) board) (PlayerView.Type.stack board)) [[Text.pack "\"Cycling {2}\""]]
      _ -> Spec.assertFailure s ("one activated ability: " <> show (Foldable.length abilities))

  Spec.it s "a card in hand with two ways to play it, or none, has no play of its own to double tap or drag" $ do
    farmland <- S.printingOf s registry "Irrigated Farmland"
    shock <- S.printingOf s registry "Shock"
    let (land, g1) = S.addObjectIn Zone.Hand farmland S.alice (inMain (Setup.emptyGame S.bothPlayers))
        (bolt, g2) = S.addObjectIn Zone.Hand shock S.alice g1
        (buried, gs) = S.addObjectIn Zone.Graveyard shock S.alice g2
        named = CardName.MkCardName (Text.pack "Shock")
        cycling = fmap (Action.Activate land) (Projection.abilitiesOf land gs)
        plays options' = Question.Web.playsInHand (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice (Action.Pass : options'))) (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)
    Spec.assertEqWith s "cycled besides" (plays (Action.Play land Nothing : cycling)) (Map.singleton land 1)
    Spec.assertEqWith s "only cycled" (plays cycling) Map.empty
    Spec.assertEqWith s "two ways" (plays [Action.Cast bolt named Facing.FaceUp, Action.Cast bolt named (Facing.faceDown FaceDownReason.Morphed)]) Map.empty
    Spec.assertEqWith s "from a graveyard" (plays [Action.Cast buried named Facing.FaceUp]) Map.empty

  Spec.it s "CR 117.4 what the step's end gives up comes first" $ do
    analysis <- S.printingOf s registry "Deep Analysis"
    twice <- S.printingOf s registry "Think Twice"
    island <- S.printingOf s registry "Island"
    let (instant, g1) = S.addObjectIn Zone.Graveyard twice S.alice (inMain (S.landsInPlay island 3))
        (sorcery, gs) = S.addObjectIn Zone.Graveyard analysis S.alice g1
        cast oid name = Action.Cast oid (CardName.MkCardName (Text.pack name)) Facing.FaceUp
        offered menu = fmap Html.spoken . foldMap (Html.elements (Text.pack "button")) . filter (Text.isPrefixOf (Text.pack "<div class=\"actions\"") . Html.toText) . Html.elements (Text.pack "div") $ Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice (Action.Pass : menu))) Question.Web.blank
    Spec.assertEqWith s "CR 307.1: the sorcery lapses, the instant after it" (offered [cast instant "Think Twice", cast sorcery "Deep Analysis"]) (fmap Text.pack ["Cast Deep Analysis from your graveyard", "Cast Think Twice from your graveyard"])

  Spec.it s "CR 106.4 / 500.5 the unspent mana reminder names only the mana that empties" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    omnath <- S.printingOf s registry "Omnath, Locus of Mana"
    upwelling <- S.printingOf s registry "Upwelling"
    kruphix <- S.printingOf s registry "Kruphix, God of Horizons"
    let green = ManaUnit.plain (ManaType.Colored Color.Green)
        blue = ManaUnit.plain (ManaType.Colored Color.Blue)
        said phase units printing =
          let (_, gs) = S.addPermanent printing S.alice (Setup.emptyGame S.bothPlayers)
              floated = gs {GameState.manaPool = Map.singleton S.alice (Mana.Type.MkMana units), GameState.turn = (GameState.turn gs) {TurnRegisters.phase = phase}}
              view = Question.Web.view Wording.unnamed (requestFor floated (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) Question.Web.blank
           in filter (Text.isInfixOf (Text.pack "unspent")) (fmap Html.spoken (Html.elements (Text.pack "p") view))
        reminder mana window = [Text.pack ("You have " <> mana <> " unspent. It empties when this " <> window <> " ends.")]
        inMainPhase = said Phase.PrecombatMain [green, green, blue]
        combatLong step = said (Phase.Combat step) [green {ManaUnit.retention = ManaRetention.UntilEndOfCombat}, blue] bears
    Spec.assertEqWith s "Grizzly Bears: all of it" (inMainPhase bears) (reminder "1 blue, 2 green" "phase")
    Spec.assertEqWith s "Omnath: only the blue" (inMainPhase omnath) (reminder "1 blue" "phase")
    Spec.assertEqWith s "Upwelling: none of it" (inMainPhase upwelling) []
    Spec.assertEqWith s "CR 614.1a Kruphix: none, it becomes colorless" (inMainPhase kruphix) []
    Spec.assertEqWith s "mana kept until end of combat outlasts the declare attackers step" (combatLong CombatStep.DeclareAttackers) (reminder "1 blue" "step")
    Spec.assertEqWith s "CR 500.5a and empties with the end of combat step" (combatLong CombatStep.EndOfCombat) (reminder "1 blue, 1 green" "step")

  Spec.it s "an answering button says what it does while the engine works: Casting, Activating, Passing" $ do
    shock <- S.printingOf s registry "Shock"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    let (bolt, g1) = S.addObjectIn Zone.Hand shock S.alice (inMain (Setup.emptyGame S.bothPlayers))
        (pinger, gs) = S.addPermanent sorcerer S.alice g1
        cast = Action.Cast bolt (CardName.MkCardName (Text.pack "Shock")) Facing.FaceUp
        asked = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice (Action.Pass : cast : fmap (Action.Activate pinger) (Projection.abilitiesOf pinger gs)))
        -- The first button whose text opens so, the tap symbol being drawn.
        pendingOf reading label = do
          let view = Question.Web.view Wording.unnamed asked Question.Web.blank {Question.Web.reading = fmap (\oid -> Card.MkReading oid [] True Nothing) reading}
          path <- Html.search (\html -> case html of Html.MkElement node -> Html.tag node == Text.pack "button" && Text.isPrefixOf (Text.pack label) (Html.content html); Html.MkText _ -> False) view
          Html.at path view >>= \html -> case html of Html.MkElement node -> Html.propertyOf (Text.pack "data-pending") node; Html.MkText _ -> Nothing
    Spec.assertEqWith s "a cast" (pendingOf (Just bolt) "Cast Shock") (Just (Text.pack "Casting\x2026"))
    Spec.assertEqWith s "an activation" (pendingOf (Just pinger) "Prodigal Sorcerer: ") (Just (Text.pack "Activating\x2026"))
    Spec.assertEqWith s "a pass" (pendingOf Nothing "Pass") (Just (Text.pack "Passing\x2026"))

  Spec.it s "an action without a label of its own opens upper-case, like Cast" $ do
    shock <- S.printingOf s registry "Shock"
    let (card, gs) = S.addObjectIn Zone.Hand shock S.alice (inMain (Setup.emptyGame S.bothPlayers))
        page = Html.toText (Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Suspend card])) Question.Web.blank {Question.Web.reading = Just (Card.MkReading card [] True Nothing)})
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button class=\"primary\" type=\"button\" data-pending=\"Working\x2026\">Suspend Shock</button>") page) "the fallthrough label capitalises its first word"

  -- CR 601.3: The Holodeck's and Wish's permissions both reach a card outside
  -- the game, and each option says where its permission opens.
  Spec.it s "CR 400.11 a permission to play from outside the game is labelled by where it opens" $ do
    holodeck <- S.printingOf s registry "The Holodeck"
    wish <- S.printingOf s registry "Wish"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (holodeckId, g1) = S.addPermanent holodeck S.alice (Setup.emptyGame S.bothPlayers)
        (wishId, g2) = S.addGraveyardCard wish S.alice g1
        (bearsId, gs) = S.addHandCard bears S.alice g2
        grant from = CastFromZone.MkCastFromZone from (Filter.Type.And []) PermissionLimit.OncePerEffect PermissionVerb.Play PermissionPool.EveryCard [] 0 ManaSpending.AsProduced Nothing Nothing TapState.Untapped Nothing Nothing Set.empty True False Nothing False
        graveyard = Just (InZone.MkInZone Zone.Graveyard (PlayerRef.Relative PlayerRelation.You))
        request = requestFor gs (Prompt.ChoosePlayPermission (Decider.MkDecider S.alice) S.alice bearsId (Just (holodeckId, grant graveyard) :| [Just (wishId, grant Nothing)]))
        content = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank)
    Spec.assertBool s (Text.isInfixOf (Text.pack "The Holodeck, from outside the game or the graveyard") content) "The Holodeck's, by both places"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Your Wish, in a graveyard, from outside the game") content) "Wish's, by outside the game"

  -- Narod, the Beige Flower beside Doran, the Siege Tower.
  Spec.it s "CR 510.1a a creature's measures are labelled by the damage each comes to" $ do
    guard' <- S.printingOf s registry "Palace Guard"
    let (oid, gs) = S.addPermanent guard' S.alice (Setup.emptyGame S.bothPlayers)
        shown = Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseCombatDamageMeasure (Decider.MkDecider S.alice) S.alice oid ((Measure.Toughness, 4) :| [(Measure.ManaValue, 3)]))) Question.Web.blank
        button label = Maybe.isJust (Html.labelled (Text.pack "button") (Text.pack label) shown)
    Spec.assertBool s (button "toughness (4)") "its toughness"
    Spec.assertBool s (button "mana value (3)") "its mana value"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Palace Guard: choose what its combat damage is equal to.") (Html.content shown)) "the heading"

  -- Grave Endeavor's d10s under two Walls of Fortune: each offer names the die
  -- it reaches, and each result what tells it apart.
  Spec.it s "CR 706.2b / 706.4 a roll's prompts name each die by its place and each result by what it carries" $ do
    wall <- S.printingOf s registry "Wall of Fortune"
    let (w1, g1) = S.addPermanent wall S.alice (Setup.emptyGame S.bothPlayers)
        (w2, gs) = S.addPermanent wall S.alice g1
        alice = Decider.MkDecider S.alice
        shown :: Prompt.Prompt r -> Html.Html Question.Web.Event
        shown prompt = Question.Web.view Wording.unnamed (requestFor gs prompt) Question.Web.blank
        button label = Maybe.isJust . Html.labelled (Text.pack "button") (Text.pack label)
        modifiers = shown (Prompt.ChooseRollModifier alice S.alice ((Just w1, Just (0, ThrowResult.DieCameUp 2)) :| [(Just w2, Just (1, ThrowResult.DieCameUp 2)), (Nothing, Nothing)]))
    Spec.assertBool s (button "Your Wall of Fortune 0/4: die 1, showing 2" modifiers) "the first die"
    Spec.assertBool s (button "Your Wall of Fortune 0/4: die 2, showing 2" modifiers) "the second die, showing the same number"
    Spec.assertBool s (button "A rule: the whole roll" modifiers) "the whole roll"
    let rethrow = shown (Prompt.Rethrow alice S.alice (fmap ((,) Nothing) (ThrowResult.DieCameUp 2 :| [ThrowResult.DieCameUp 3])) 1 Nothing)
    Spec.assertBool s (Text.isInfixOf (Text.pack "Reroll die 2 of 2, showing 3? The roll: 2, 3.") (Html.content rethrow)) "a reroll names its die and the roll"
    Spec.assertBool s (button "Reroll" rethrow && button "Keep it" rethrow) "a reroll is a yes or no"
    let chaos = ThrowResult.PlanarDieCameUp PlanarDieFace.Chaos
        blank = ThrowResult.PlanarDieCameUp PlanarDieFace.Blank
        drawn = Html.spoken . Html.element (Text.pack "p") [] . Web.Mana.rich . Text.pack
        planarReroll landed = Prompt.Rethrow alice S.alice ((Nothing, landed) :| []) 0 Nothing
        named :: Prompt.Prompt r -> String -> Bool
        named prompt label = Maybe.isJust (Html.search (\node -> Html.spoken node == drawn label) (shown prompt))
    Spec.assertBool s (named (planarReroll chaos) "Reroll the die showing {CHAOS}?") "CR 901.3a a reroll names the planar die's face"
    Spec.assertBool s (drawn "{CHAOS}" /= drawn "{PW}" && not (Text.null (drawn "{CHAOS}"))) "each symbol is read by its own name"
    Spec.assertBool s (named (planarReroll blank) "Reroll the die showing a blank?") "CR 901.3a and a blank one"
    Spec.assertBool s (named (Prompt.ChooseRollModifier alice S.alice ((Just w1, Just (0, chaos)) :| [(Nothing, Nothing)])) "Your Wall of Fortune 0/4: die 1, showing {CHAOS}") "CR 901.3a a modifier names the planar die's face"
    Spec.assertBool s (named (Prompt.RerollDice alice S.alice (chaos :| []) Nothing) "The die showing {CHAOS}") "CR 901.3a a reroll of several names the planar die's face"
    Spec.assertBool s (named (Prompt.RerollDice alice S.alice (ThrowResult.DieCameUp 5 :| [ThrowResult.DieCameUp 2]) Nothing) "The die showing 5") "CR 706.2b a reroll of several names each die by its result"
    Spec.assertBool s (named (Prompt.AdjustDieRoll alice S.alice (Left PlanarDieFace.Chaos :| []) 1 RollShift.eitherWay Nothing) "Decrease the die showing {CHAOS} by 1") "CR 901.3a an adjustment names the planar die's face"
    let swapped = Prompt.SwapDieRoll alice S.alice w1 (3 :| []) ((Just Measure.BaseToughness, 5) :| [(Nothing, 6)])
    Spec.assertBool s (named swapped "Exchange the die showing 3 with base toughness 5") "CR 701.12g an exchange names its die and the characteristic"
    Spec.assertBool s (named swapped "Use the stored 6 for the die showing 3") "CR 706.8a a stored result names its die"
    let reflip = shown (Prompt.Rethrow alice S.alice (fmap ((,) Nothing) (ThrowResult.CoinCameUp CoinFace.Tails :| [ThrowResult.CoinCameUp CoinFace.Heads])) 1 Nothing)
    Spec.assertBool s (Text.isInfixOf (Text.pack "Reflip coin 2 of 2, showing heads? The coins: tails, heads.") (Html.content reflip)) "a reflip names its coin and every coin of its unit"
    Spec.assertBool s (button "Reflip" reflip && button "Keep it" reflip) "a reflip is a yes or no"
    let kept = shown (Prompt.ChooseCoinResult alice S.alice (CoinFace.Heads :| [CoinFace.Tails]) (fmap ((,) Nothing) [[CoinFace.Heads, CoinFace.Tails], [CoinFace.Tails, CoinFace.Tails]]) 0)
    Spec.assertBool s (Text.isInfixOf (Text.pack "Choose the coin to keep. Flip 1 of 2. The flips: heads and tails, tails and tails.") (Html.content kept)) "CR 608.2f a kept coin is chosen beside every flip made at once"
    let forWall = Just (Recipient.ToObject w1)
        forBob = Just (Recipient.ToPlayer S.bob)
        owned = shown (Prompt.ChooseCoinResult alice S.alice (CoinFace.Heads :| [CoinFace.Tails]) [(forWall, [CoinFace.Heads, CoinFace.Tails]), (forBob, [CoinFace.Tails, CoinFace.Tails])] 0)
    Spec.assertBool s (Text.isInfixOf (Text.pack "The flips: heads and tails (your Wall of Fortune 0/4), tails and tails (Player 2).") (Html.content owned)) "CR 608.2d each flip beside the object or player it is for"
    Spec.assertBool s (Text.isInfixOf (Text.pack "For your Wall of Fortune 0/4.") (Html.content owned)) "CR 608.2d whom the flip being decided is for"
    let reflipFor = shown (Prompt.Rethrow alice S.alice ((forWall, ThrowResult.CoinCameUp CoinFace.Tails) :| [(forBob, ThrowResult.CoinCameUp CoinFace.Heads)]) 1 Nothing)
    Spec.assertBool s (Text.isInfixOf (Text.pack "The coins: tails (your Wall of Fortune 0/4), heads (Player 2).") (Html.content reflipFor)) "CR 608.2d a reflip's coins beside whom each is for"
    Spec.assertBool s (Text.isInfixOf (Text.pack "For Player 2.") (Html.content reflipFor)) "CR 608.2d whom the coin offered is for"
    let thrownBeside = gs {GameState.scratch = (GameState.scratch gs) {Scratch.thrownBeside = Seq.singleton (ThrownBeside.MkThrownBeside S.bob [(Nothing, ThrowResult.DieCameUp 10)])}}
        shift = Question.Web.view Wording.unnamed (requestFor thrownBeside (Prompt.AdjustDieRoll alice S.alice (Right 10 :| []) 1 RollShift.eitherWay Nothing)) Question.Web.blank
    Spec.assertBool s (Text.isInfixOf (Text.pack "Thrown at the same time by Player 2: 10.") (Html.content shift)) "CR 608.2f a result is adjusted beside another player's"
    Spec.assertBool s (button "Increase the die showing 10 by 1" shift && button "None" shift) "CR 706.2b an adjustment names its die, or none"
    let open place results = OpenThrow.MkOpenThrow {OpenThrow.die = Nothing, OpenThrow.place = place, OpenThrow.showing = ThrownBeside.MkThrownBeside S.bob (fmap ((,) Nothing) results), OpenThrow.askedBy = []}
        nested = gs {GameState.scratch = (GameState.scratch gs) {Scratch.throwing = [open 0 [ThrowResult.DieCameUp 4], open 1 [ThrowResult.DieCameUp 6, ThrowResult.DieCameUp 2], open 0 [ThrowResult.CoinCameUp CoinFace.Tails]]}}
        rethrown = Question.Web.view Wording.unnamed (requestFor nested (Prompt.ChooseRerolledDie alice S.alice w1 (RerolledDie.Shown w1 :| [RerolledDie.FurtherOut 0 0, RerolledDie.FurtherOut 0 1, RerolledDie.FurtherOut 1 0]))) Question.Web.blank
    Spec.assertBool s (button "An earlier throw by Player 2 (1 of 2), showing 6" rethrown && button "An earlier throw by Player 2 (2 of 2), showing 2" rethrown) "CR 608.2d each die of a throw further out"
    Spec.assertBool s (button "An earlier throw by Player 2, showing tails" rethrown) "CR 608.2d a coin further out still"
    Spec.assertBool s (button "The one just thrown" rethrown) "CR 706.2b the throw under way"
    let results = shown (Prompt.ChooseDieResult alice S.alice Nothing False ((5, S.bob, [], []) :| [(5, S.alice, [Resolve.Common.naturalResult 6 S.alice 3], [])]))
    Spec.assertBool s (button "5 (thrown by Player 2)" results) "a result another player threw"
    Spec.assertBool s (button "5 (you rolled 3)" results) "a result carrying a natural result"
    let rerolled = shown (Prompt.ChooseDieResult alice S.alice Nothing False ((2, S.alice, [Resolve.Common.naturalResult 6 S.alice 2], [1]) :| [(2, S.alice, [Resolve.Common.naturalResult 6 S.alice 2], [2])]))
    Spec.assertBool s (button "2 (you rolled 2; from the roll's reroll 1)" rerolled && button "2 (you rolled 2; from the roll's reroll 2)" rerolled) "CR 706.6 results alike but for the reroll each carries"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Choose the result to use.") (Html.content rerolled)) "CR 706.4 a result used"
    let face number symbol = (number, S.alice, [GameEvent.PlanarDieRolled (PlanarDieRolled.MkPlanarDieRolled S.alice (Just symbol) PlanarRollCause.Instruction Nothing)], [])
        planar = shown (Prompt.ChooseDieResult alice S.alice Nothing True (face 5 PlanarDieFace.Chaos :| [face 1 PlanarDieFace.Blank]))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Choose the result to ignore.") (Html.content planar)) "CR 706.6 a result ignored"
    Spec.assertBool s (Text.isInfixOf (Text.pack "a blank on the planar die") (Html.content planar)) "CR 901.3a a planar die by its face"

  Spec.it s "options the seat can't tell apart share a stepper, whose plus picks the next and whose minus reaches none" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (one, g1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (two, g2) = S.addPermanent bears S.alice g1
        (three, gs) = S.addPermanent bears S.alice g2
        request = (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) {Request.question = Question.MkQuestion S.alice (Text.pack "DeclareAttackers") (R.Object [(Text.pack "attackers", R.Array (fmap (PromptOffer.object Protocol.namer) [one, two, three]))]) Nothing Nothing}
        page picked = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked}
        named = "Your Grizzly Bears 2/2 \x00d7\&3"
        click said picked = Html.search (\node -> Html.spoken node == Text.pack (said <> named)) (page picked) >>= \path -> Html.handler (Text.pack "click") path (page picked)
        down picked =
          click "One fewer " picked >>= \event -> case Question.Web.step Wording.unnamed request picked event Text.empty of
            Question.Web.MkPicking now -> Just now
            _ -> Nothing
        counted picked = fmap Html.content (Html.elements (Text.pack "output") (page picked))
        every :: Set.Set (Natural.Type.Natural, Natural.Type.Natural)
        every = Set.fromList [(0, 0), (0, 1), (0, 2)]
    Spec.assertEqWith s "plus, the first" (click "One more " Set.empty) (Just (Question.Web.MkToggle 0 0))
    Spec.assertEqWith s "then the next" (click "One more " (Set.singleton (0, 0))) (Just (Question.Web.MkToggle 0 1))
    Spec.assertEqWith s "the count between" (counted (Set.fromList [(0, 0), (0, 2)])) [Text.pack "2"]
    Spec.assertBool s (Maybe.isJust (Html.search (\node -> Html.spoken node == Text.pack named) (page (Set.singleton (0, 0))))) "the row named alike whatever is picked"
    let ticks picked = do
          row@(Html.MkElement node) <- Html.elements (Text.pack "div") (page picked)
          Monad.guard (Html.propertyOf (Text.pack "aria-label") node == Just (Text.pack named))
          mark@(Html.MkElement span') <- Html.elements (Text.pack "span") row
          Just hidden <- [Html.propertyOf (Text.pack "aria-hidden") span']
          pure (Html.content mark, hidden)
    Spec.assertEqWith s "unticked with none picked" (ticks Set.empty) []
    Spec.assertEqWith s "ticked with one picked" (ticks (Set.singleton (0, 1))) [(Text.pack "\x2713 ", Text.pack "true")]
    Spec.assertEqWith s "ticked once with every one picked" (ticks every) [(Text.pack "\x2713 ", Text.pack "true")]
    Spec.assertEqWith s "minus, the last picked" (click "One fewer " (Set.fromList [(0, 0), (0, 2)])) (Just (Question.Web.MkToggle 0 2))
    Spec.assertEqWith s "no minus before a pick" (click "One fewer " Set.empty) Nothing
    Spec.assertEqWith s "from three, two, one, then none" (down every >>= down >>= down) (Just Set.empty)
    Spec.assertEqWith s "no plus once every attacker is picked" (click "One more " every) Nothing
    Spec.assertBool s (Text.isInfixOf (Text.pack "aria-keyshortcuts=\"A\" data-pending=\"Attacking\x2026\">Attack with all</button>") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank))) "A attacks with all"
    let alone = request {Request.question = (Request.question request) {Question.offer = R.Object [(Text.pack "attackers", R.Array [PromptOffer.object Protocol.namer one])]}}
        attackAll = Html.labelled (Text.pack "button") (Text.pack "Attack with all") (Question.Web.view Wording.unnamed alone Question.Web.blank)
    Spec.assertBool s (Maybe.isJust attackAll) "offered for a lone attacker too"
    Spec.assertBool s (Maybe.isNothing (Html.labelled (Text.pack "button") (Text.pack "Attack with all") (Question.Web.view Wording.unnamed alone Question.Web.blank {Question.Web.selected = Set.singleton (0, 0)}))) "but not once every attacker is picked"
    Spec.assertBool s (Maybe.isJust (Html.labelled (Text.pack "button") (Text.pack "Attack with all") (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = Set.singleton (0, 0)}))) "and still while one is left"

  Spec.it s "CR 508.1d the attack declaration asked again after a rewind names the creature it left home" $ do
    berserkers <- S.printingOf s registry "Berserkers of Blood Ridge"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = S.combatBoardOf [berserkers, piker] []
        -- No attack the first time; the second ask is kept and answered with every candidate.
        answer :: Asked.Asked GameState.GameState r -> State.State [Request.Request] r
        answer asked = case Asked.prompt asked of
          Prompt.DeclareAttackers _ _ candidates -> do
            seen <- State.get
            State.put (seen <> Maybe.maybeToList (Protocol.requestFor asked))
            pure (if Foldable.null seen then [] else candidates)
          prompt -> pure (S.identityAnswer prompt)
        requests = snd (State.runState (Engine.runGameAsked answer gs (Engine.Combat.declareAttackers S.manaPerformer S.alice)) [])
        said request = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank)
        reason = Text.pack "Your last combat declaration was reversed: it broke a restriction or requirement. Your Berserkers of Blood Ridge 4/4 must attack if able."
    case fmap said requests of
      [first, again] -> do
        Spec.assertBool s (not (Text.isInfixOf (Text.pack "was reversed") first)) "the first ask gives no reason"
        Spec.assertBool s (Text.isInfixOf reason again) ("the second names the Berserkers: " <> Text.unpack again)
      _ -> Spec.assertFailure s "the declaration should be asked twice"

  Spec.it s "CR 509.1c the block declaration asked again after a rewind names the creature it left home" $ do
    screen <- S.printingOf s registry "Razorgrass Screen"
    piker <- S.printingOf s registry "Goblin Piker"
    let (board, _, _) = S.combatBoardOf [piker] [screen, piker]
        gs = snd (Engine.runGamePure S.aggressiveAnswer board (Engine.Combat.declareAttackers S.manaPerformer S.alice))
        -- No block the first time; the second ask is kept and answered with every candidate on the first attacker.
        answer :: Asked.Asked GameState.GameState r -> State.State [Request.Request] r
        answer asked = case Asked.prompt asked of
          Prompt.DeclareBlockers _ _ candidates attackers -> do
            seen <- State.get
            State.put (seen <> Maybe.maybeToList (Protocol.requestFor asked))
            pure (if Foldable.null seen then Map.empty else Map.fromList (Foldable.concatMap (\(b, _) -> fmap (\a -> (b, Set.singleton a)) (take 1 attackers)) candidates))
          prompt -> pure (S.identityAnswer prompt)
        requests = snd (State.runState (Engine.runGameAsked answer gs (Engine.Combat.declareBlockers S.manaPerformer)) [])
        said request = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank)
        reason = Text.pack "Your last combat declaration was reversed: it broke a restriction or requirement. Your Razorgrass Screen 2/1 must block if able."
    case fmap said requests of
      [first, again] -> do
        Spec.assertBool s (not (Text.isInfixOf (Text.pack "was reversed") first)) "the first ask gives no reason"
        Spec.assertBool s (Text.isInfixOf reason again) ("the second names the Screen: " <> Text.unpack again)
      _ -> Spec.assertFailure s "the declaration should be asked twice"

  Spec.it s "CR 508.1d an attack declaration leaving home a creature that must attack is warned of before it is sent" $ do
    berserkers <- S.printingOf s registry "Berserkers of Blood Ridge"
    piker <- S.printingOf s registry "Goblin Piker"
    let (gs, _, _) = S.combatBoardOf [berserkers, piker] []
        -- The first ask is kept and answered legally.
        answer :: Asked.Asked GameState.GameState r -> State.State [Request.Request] r
        answer asked = case Asked.prompt asked of
          Prompt.DeclareAttackers _ _ candidates -> do
            State.modify' (<> Maybe.maybeToList (Protocol.requestFor asked))
            pure candidates
          prompt -> pure (S.identityAnswer prompt)
        requests = snd (State.runState (Engine.runGameAsked answer gs (Engine.Combat.declareAttackers S.manaPerformer S.alice)) [])
        warning = Text.pack "Your Berserkers of Blood Ridge 4/4 must attack if able."
    case requests of
      [request] -> do
        let said picked = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked})
        Spec.assertBool s (Text.isInfixOf warning (said Set.empty)) ("no attackers picked warns of the Berserkers: " <> Text.unpack (said Set.empty))
        Spec.assertBool s (Text.isInfixOf warning (said (Set.singleton (0, 1)))) "the Piker alone warns of them too"
        Spec.assertBool s (not (Text.isInfixOf (Text.pack "must attack") (said (Set.singleton (0, 0))))) "the Berserkers alone warns of nothing"
      _ -> Spec.assertFailure s "the declaration should be asked once"

  Spec.it s "CR 509.1c a block declaration leaving out a creature that must block is warned of before it is sent" $ do
    screen <- S.printingOf s registry "Razorgrass Screen"
    piker <- S.printingOf s registry "Goblin Piker"
    let (board, _, theirs) = S.combatBoardOf [piker] [screen, piker]
        gs = snd (Engine.runGamePure S.aggressiveAnswer board (Engine.Combat.declareAttackers S.manaPerformer S.alice))
        -- The first ask is kept and answered with every candidate on the first attacker.
        answer :: Asked.Asked GameState.GameState r -> State.State [Request.Request] r
        answer asked = case Asked.prompt asked of
          Prompt.DeclareBlockers _ _ candidates attackers -> do
            State.modify' (<> Maybe.maybeToList (Protocol.requestFor asked))
            pure (Map.fromList (Foldable.concatMap (\(b, _) -> fmap (\a -> (b, Set.singleton a)) (take 1 attackers)) candidates))
          prompt -> pure (S.identityAnswer prompt)
        requests = snd (State.runState (Engine.runGameAsked answer gs (Engine.Combat.declareBlockers S.manaPerformer)) [])
        warning = Text.pack "Your Razorgrass Screen 2/1 must block if able."
    case requests of
      [request] -> do
        let said picked = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked})
            screenAt = do
              (g, (blocker, _)) <- zip [0 ..] (foldMap fst (Question.Web.blocks request))
              Monad.guard (Foldable.elem blocker (take 1 theirs))
              pure (g, 0)
        Spec.assertEqWith s "the Screen is offered" (Foldable.length screenAt) 1
        Spec.assertBool s (Text.isInfixOf warning (said Set.empty)) ("no blocks picked warns of the Screen: " <> Text.unpack (said Set.empty))
        Spec.assertBool s (not (Text.isInfixOf (Text.pack "must block") (said (Set.fromList screenAt)))) "the Screen blocking warns of nothing"
      _ -> Spec.assertFailure s "the declaration should be asked once"

  Spec.it s "CR 509.1c a creature that must block is not warned of where another can block in its place" $ do
    screen <- S.printingOf s registry "Razorgrass Screen"
    arbiter <- S.printingOf s registry "Silent Arbiter"
    piker <- S.printingOf s registry "Goblin Piker"
    -- Under the Arbiter one block is the maximum, and either Screen attains it.
    let (board, _, _) = S.combatBoardOf [piker] [screen, screen, arbiter]
        gs = snd (Engine.runGamePure S.aggressiveAnswer board (Engine.Combat.declareAttackers S.manaPerformer S.alice))
        answer :: Asked.Asked GameState.GameState r -> State.State [Request.Request] r
        answer asked = case Asked.prompt asked of
          Prompt.DeclareBlockers _ _ candidates attackers -> do
            State.modify' (<> Maybe.maybeToList (Protocol.requestFor asked))
            pure (Map.fromList (take 1 (Foldable.concatMap (\(b, _) -> fmap (\a -> (b, Set.singleton a)) (take 1 attackers)) candidates)))
          prompt -> pure (S.identityAnswer prompt)
        requests = snd (State.runState (Engine.runGameAsked answer gs (Engine.Combat.declareBlockers S.manaPerformer)) [])
    case requests of
      [request] -> Spec.assertBool s (not (Text.isInfixOf (Text.pack "must block") (Html.content (Question.Web.view Wording.unnamed request Question.Web.blank)))) "no blocks picked warns of neither Screen"
      _ -> Spec.assertFailure s "the declaration should be asked once"

  Spec.it s "CR 508.1d / 509.1c no creature is warned of that a legal declaration leaves home beside a taxed one" $ do
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    flunkies <- S.printingOf s registry "Mogg Flunkies"
    bears <- S.printingOf s registry "Grizzly Bears"
    brainwash <- S.printingOf s registry "Brainwash"
    unicorn <- S.printingOf s registry "Prized Unicorn"
    rays <- S.printingOf s registry "Oppressive Rays"
    forest <- S.printingOf s registry "Forest"
    let forestsOf pid gs = Foldable.foldl' (\g _ -> snd (S.addPermanent forest pid g)) gs [1 :: Int .. 3]
    case (S.combatBoardOf [flunkies, bears] [], S.combatBoardOf [unicorn] [flunkies, bears]) of
      ((home, [flunkiesId, bearsId], _), (away, _, [theirFlunkies, theirBears])) -> do
        let (curseId, cursed) = S.addPermanent curse S.alice (forestsOf S.alice home)
            required = S.attachTo curseId (Recipient.ToPlayer S.alice) cursed
            (washId, washed) = S.addPermanent brainwash S.bob required
            attacking = snd (Engine.runGamePure S.aggressiveAnswer (forestsOf S.bob away) (Engine.Combat.declareAttackers S.manaPerformer S.alice))
            (raysId, rayed) = S.addPermanent rays S.alice attacking
        Spec.assertEqWith s "neither attacker, declining being legal" (Engine.Combat.attackersRequired S.alice (S.attach washId bearsId washed)) Set.empty
        Spec.assertEqWith s "both attack where neither is taxed" (Engine.Combat.attackersRequired S.alice required) (Set.fromList [flunkiesId, bearsId])
        Spec.assertEqWith s "neither blocker" (Engine.Combat.blockersRequired S.bob (S.attach raysId theirBears rayed)) Set.empty
        Spec.assertEqWith s "both block where neither is taxed" (Engine.Combat.blockersRequired S.bob attacking) (Set.fromList [theirFlunkies, theirBears])
      _ -> Spec.assertFailure s "fixture should give alice two creatures and bob two"

  Spec.it s "CR 508.1d / 509.1c / 118.3 a creature whose mana or tapping pays for another is not warned of, and one paying for none is" $ do
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    piker <- S.printingOf s registry "Goblin Piker"
    warrior <- S.printingOf s registry "Hollow Warrior"
    bears <- S.printingOf s registry "Grizzly Bears"
    brainwash <- S.printingOf s registry "Brainwash"
    marauder <- S.printingOf s registry "Phyrexian Marauder"
    elves <- S.printingOf s registry "Llanowar Elves"
    forest <- S.printingOf s registry "Forest"
    unicorn <- S.printingOf s registry "Prized Unicorn"
    let cursing gs = let (oid, g) = S.addPermanent curse S.alice gs in S.attachTo oid (Recipient.ToPlayer S.alice) g
        forestsOf gs = Foldable.foldl' (\g _ -> snd (S.addPermanent forest S.alice g)) gs [1 :: Int .. 3]
        (away, _, _) = S.combatBoardOf [unicorn] [warrior, bears]
        attacked = snd (Engine.runGamePure S.aggressiveAnswer away (Engine.Combat.declareAttackers S.manaPerformer S.alice))
    case (S.combatBoardOf [warrior, bears] [], S.combatBoardOf [marauder, elves] [], S.combatBoardOf [bears, piker] []) of
      ((tapped, _, _), (fed, [marauderId, _], _), (taxed, [bearsId, pikerId], _)) -> do
        let (washId, washed) = S.addPermanent brainwash S.bob (cursing (forestsOf taxed))
        Spec.assertEqWith s "the Hollow Warrior may tap the Bears" (Engine.Combat.attackersRequired S.alice (cursing tapped)) Set.empty
        Spec.assertEqWith s "a blocking Hollow Warrior may tap them too" (Engine.Combat.blockersRequired S.bob attacked) Set.empty
        Spec.assertEqWith s "the Elves may pay for the Marauder" (Engine.Combat.attackersRequired S.alice (cursing (S.addCounter CounterKind.PlusOnePlusOne 1 marauderId fed))) Set.empty
        Spec.assertEqWith s "the Piker attacks whether or not Brainwash is paid" (Engine.Combat.attackersRequired S.alice (S.attach washId bearsId washed)) (Set.singleton pikerId)
      _ -> Spec.assertFailure s "fixture should give alice two creatures"

  Spec.it s "CR 508.1d / 509.1c the warning names the untaxed creatures of ten without a search of every way to pay for the rest" $ do
    curse <- S.printingOf s registry "Curse of the Nightly Hunt"
    bears <- S.printingOf s registry "Grizzly Bears"
    brainwash <- S.printingOf s registry "Brainwash"
    unicorn <- S.printingOf s registry "Prized Unicorn"
    rays <- S.printingOf s registry "Oppressive Rays"
    forest <- S.printingOf s registry "Forest"
    let (home, mine, _) = S.combatBoardOf (replicate 10 bears) []
        (away, _, theirs) = S.combatBoardOf [unicorn] (replicate 10 bears)
        forestsOf pid gs = Foldable.foldl' (\g _ -> snd (S.addPermanent forest pid g)) gs [1 :: Int .. 9]
        taxing aura pid gs oid = let (auraId, g) = S.addPermanent aura pid gs in S.attach auraId oid g
        (curseId, cursed) = S.addPermanent curse S.alice (forestsOf S.alice home)
        attacking = Foldable.foldl' (taxing brainwash S.bob) (S.attachTo curseId (Recipient.ToPlayer S.alice) cursed) (take 6 mine)
        declared = snd (Engine.runGamePure S.aggressiveAnswer (forestsOf S.bob away) (Engine.Combat.declareAttackers S.manaPerformer S.alice))
        blocking = Foldable.foldl' (taxing rays S.alice) declared (take 6 theirs)
    Spec.assertEqWith s "the four attackers without a Brainwash" (Engine.Combat.attackersRequired S.alice attacking) (Set.fromList (drop 6 mine))
    Spec.assertEqWith s "the four blockers without an Oppressive Rays" (Engine.Combat.blockersRequired S.bob blocking) (Set.fromList (drop 6 theirs))

  Spec.it s "a tile a tap picks is read by a long press, which leaves it unpicked" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (one, gs) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        request = (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) {Request.question = Question.MkQuestion S.alice (Text.pack "DeclareAttackers") (R.Object [(Text.pack "attackers", R.Array [PromptOffer.object Protocol.namer one])]) Nothing Nothing}
        view = Question.Web.view Wording.unnamed request Question.Web.blank
        on name = Html.search isCard view >>= \path -> Html.handler (Text.pack name) path view
    Spec.assertEqWith s "a tap picks it" (on "click") (Just (Question.Web.MkToggle 0 0))
    Spec.assertEqWith s "a long press reads it" (on "read") (Just (Question.Web.MkRead one))
    Spec.assertEqWith s "and picks nothing" (fmap (\event -> Question.Web.step Wording.unnamed request Set.empty event Text.empty) (on "read")) (Just (Question.Web.MkPicking Set.empty))
    Spec.assertBool s (Text.isInfixOf (Text.pack "data-read=\"\"") (Html.toText view)) "the tile is marked for page.js"

  Spec.describe s "an option standing for a card the seat sees is read from a button beside it" $ do
    let named = PromptOffer.object Protocol.namer
        question gs kind offer = (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) {Request.question = Question.MkQuestion S.alice (Text.pack kind) (R.Object offer) Nothing Nothing}
        pageOf request = Question.Web.view Wording.unnamed request Question.Web.blank
        sends event page label = Html.search (\node -> isButton node && Html.spoken node == Text.pack label) page >>= \path -> Html.handler (Text.pack event) path page
        readers page = filter (Text.isPrefixOf (Text.pack "Read ")) (fmap Html.spoken (Html.elements (Text.pack "button") page))
        isButton html = case html of
          Html.MkElement node -> Html.tag node == Text.pack "button"
          Html.MkText _ -> False
        entry oid = R.Object [(Text.pack "source", named oid), (Text.pack "text", R.Text (Text.pack "Dredge"))]
    Spec.it s "CR 701.9a a discard, each card its own, and reading picks nothing" $ do
      imp <- S.printingOf s registry "Stinkweed Imp"
      troll <- S.printingOf s registry "Golgari Grave-Troll"
      let (one, g1) = S.addObjectIn Zone.Hand imp S.alice (Setup.emptyGame S.bothPlayers)
          (two, gs) = S.addObjectIn Zone.Hand troll S.alice g1
          request = requestFor gs (Prompt.ChooseDiscard (Decider.MkDecider S.alice) S.alice [one, two] 1 Seq.empty)
          page = pageOf request
      Spec.assertEqWith s "each its own" (fmap (sends "click" page) ["Read Golgari Grave-Troll", "Read Stinkweed Imp"]) (fmap (Just . Question.Web.MkRead) [two, one])
      Spec.assertEqWith s "the options pick as before" (fmap (sends "click" page) ["Golgari Grave-Troll", "Stinkweed Imp"]) (fmap (Just . Question.Web.MkToggle 0) [0, 1])
      Spec.assertEqWith s "a long press on one reads it" (sends "read" page "Stinkweed Imp") (Just (Question.Web.MkRead one))
      Spec.assertEqWith s "a resting pointer previews it" (sends "peek" page "Stinkweed Imp") (Just (Question.Web.MkPeek one))
      Spec.assertEqWith s "the picks stay" (fmap (\event -> Question.Web.step Wording.unnamed request (Set.singleton (0, 0)) event Text.empty) [Question.Web.MkRead one, Question.Web.MkClose]) (replicate 2 (Question.Web.MkPicking (Set.singleton (0, 0))))
    Spec.it s "CR 616.1 / 702.52a replacement effects of cards in a graveyard, each by its source" $ do
      imp <- S.printingOf s registry "Stinkweed Imp"
      troll <- S.printingOf s registry "Golgari Grave-Troll"
      let (one, g1) = S.addObjectIn Zone.Graveyard imp S.alice (Setup.emptyGame S.bothPlayers)
          (two, gs) = S.addObjectIn Zone.Graveyard troll S.alice g1
          page = pageOf (question gs "ChooseReplacement" [(Text.pack "options", R.Array [R.Number 0, R.Number 1]), (Text.pack "entries", R.Array [entry one, entry two])])
      Spec.assertEqWith s "each its own" (fmap (sends "click" page) ["Read Stinkweed Imp", "Read Golgari Grave-Troll"]) (fmap (Just . Question.Web.MkRead) [one, two])
      Spec.assertEqWith s "the options answer as before" (fmap (sends "click" page) ["Stinkweed Imp: Dredge", "Golgari Grave-Troll: Dredge"]) (fmap (Just . Question.Web.MkAnswer . R.Number) [0, 1])
    Spec.it s "CR 603.3b triggered abilities to order, each by its source" $ do
      bears <- S.printingOf s registry "Grizzly Bears"
      let (one, gs) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
          request = question gs "OrderTriggers" []
          page = pageOf request {Request.question = (Request.question request) {Question.offer = R.Array [entry one, R.Object [(Text.pack "source", R.Null)]]}}
      Spec.assertEqWith s "the one with a source" (readers page) [Text.pack "Read Grizzly Bears"]
      Spec.assertEqWith s "its own" (sends "click" page "Read Grizzly Bears") (Just (Question.Web.MkRead one))
    Spec.it s "a row alike cards share reads the first of them" $ do
      forest <- S.printingOf s registry "Forest"
      let (one, g1) = S.addObjectIn Zone.Hand forest S.alice (Setup.emptyGame S.bothPlayers)
          (two, gs) = S.addObjectIn Zone.Hand forest S.alice g1
          page = pageOf (requestFor gs (Prompt.ChooseDiscard (Decider.MkDecider S.alice) S.alice [one, two] 1 Seq.empty))
      Spec.assertEqWith s "one button" (readers page) [Text.pack "Read Forest"]
      Spec.assertEqWith s "the first" (sends "click" page "Read Forest") (Just (Question.Web.MkRead one))
    Spec.it s "CR 115.1 a target that is an object, and not one that is a player" $ do
      bears <- S.printingOf s registry "Grizzly Bears"
      let (one, gs) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
          recipient tag x = R.Array [R.Text (Text.pack tag), x]
          page = pageOf (question gs "ChooseTargets" [(Text.pack "source", named one), (Text.pack "slots", R.Array [R.Array [R.Text (Text.pack "target"), R.Array [R.Number 1, R.Array [recipient "Creature" (named one), recipient "Player" (R.Text (Text.pack "1"))]]]])])
      Spec.assertEqWith s "the creature alone" (readers page) [Text.pack "Read Grizzly Bears"]
      Spec.assertEqWith s "it" (sends "click" page "Read Grizzly Bears") (Just (Question.Web.MkRead one))
    Spec.it s "CR 401.2 / 406.3a none for a card the seat can't see" $ do
      bears <- S.printingOf s registry "Grizzly Bears"
      giant <- S.printingOf s registry "Hill Giant"
      let (seen, g1) = S.addObjectIn Zone.Exile giant S.bob (Setup.emptyGame S.bothPlayers)
          (down, g2) = S.addObjectIn Zone.Exile bears S.bob g1
          (library, g3) = S.addObjectIn Zone.Library bears S.bob g2
          gs = g3 {GameState.objects = Map.adjust (\o -> o {Object.exiledFaceDown = True}) down (GameState.objects g3)}
          page = pageOf (question gs "ChooseCardFromAmong" [(Text.pack "options", R.Array (fmap named [seen, down, library]))])
      Spec.assertEqWith s "the one it sees alone" (readers page) [Text.pack "Read Hill Giant"]
      Spec.assertEqWith s "nor by a long press" (Text.count (Text.pack "data-read") (Html.toText (Html.element (Text.pack "div") [] (filter (Text.isPrefixOf (Text.pack "<div class=\"readable\">") . Html.toText) (Html.elements (Text.pack "div") page))))) 1
    Spec.it s "CR 702.52a a draw's dredge cards, each its own, and not the draw" $ do
      imp <- S.printingOf s registry "Stinkweed Imp"
      troll <- S.printingOf s registry "Golgari Grave-Troll"
      let (one, g1) = S.addObjectIn Zone.Graveyard imp S.alice (Setup.emptyGame S.bothPlayers)
          (two, gs) = S.addObjectIn Zone.Graveyard troll S.alice g1
          page = pageOf (requestFor gs (Prompt.ChooseDredge (Decider.MkDecider S.alice) S.alice ((one, 5) :| [(two, 6)])))
      Spec.assertEqWith s "one each" (readers page) (fmap Text.pack ["Read Stinkweed Imp", "Read Golgari Grave-Troll"])
      Spec.assertEqWith s "each its own" (fmap (sends "click" page) ["Read Stinkweed Imp", "Read Golgari Grave-Troll"]) (fmap (Just . Question.Web.MkRead) [one, two])
      Spec.assertEqWith s "a long press on one reads it" (sends "read" page "Dredge Golgari Grave-Troll (mill 6)") (Just (Question.Web.MkRead two))
    Spec.it s "CR 701.43a a yes or no about a card has the button beside its heading" $ do
      imp <- S.printingOf s registry "Stinkweed Imp"
      let (one, gs) = S.addObjectIn Zone.Graveyard imp S.alice (Setup.emptyGame S.bothPlayers)
          decider = Decider.MkDecider S.alice
          asks = [requestFor gs (Prompt.ChooseExert decider S.alice one Nothing), requestFor gs (Prompt.ReturnCommander decider S.alice one Seq.empty), question gs "ChooseOptional" [(Text.pack "source", named one)]]
      Spec.assertEqWith s "one each" (fmap (readers . pageOf) asks) (replicate 3 [Text.pack "Read Stinkweed Imp"])
      Spec.assertEqWith s "it" (fmap (\request -> sends "click" (pageOf request) "Read Stinkweed Imp") asks) (replicate 3 (Just (Question.Web.MkRead one)))

  Spec.it s "a shared stepper's plus stops at the group's most, its minus reaching none, and Start over drops them all" $ do
    forest <- S.printingOf s registry "Forest"
    let (one, g1) = S.addObjectIn Zone.Library forest S.alice (Setup.emptyGame S.bothPlayers)
        (two, g2) = S.addObjectIn Zone.Library forest S.alice g1
        (three, gs) = S.addObjectIn Zone.Library forest S.alice g2
        request = requestFor gs (Prompt.Search (Decider.MkDecider S.alice) S.alice [one, two, three] 1)
        page picked = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked}
        click said picked = Html.search (\node -> Html.spoken node == Text.pack said) (page picked) >>= \path -> Html.handler (Text.pack "click") path (page picked)
    Spec.assertEqWith s "plus, the first" (click "One more Forest \x00d7\&3" Set.empty) (Just (Question.Web.MkToggle 0 0))
    Spec.assertEqWith s "no plus at the most" (click "One more Forest \x00d7\&3" (Set.singleton (0, 0))) Nothing
    Spec.assertEqWith s "minus, it" (click "One fewer Forest \x00d7\&3" (Set.singleton (0, 0))) (Just (Question.Web.MkToggle 0 0))
    Spec.assertEqWith s "over the most, minus drops the last" (click "One fewer Forest \x00d7\&3" (Set.fromList [(0, 0), (0, 1)])) (Just (Question.Web.MkToggle 0 1))
    Spec.assertEqWith s "start over" (click "Start over" (Set.singleton (0, 0))) (Just Question.Web.MkClear)

  Spec.it s "CR 701.23b a search over a long library picks through a box filtering the cards, those picked kept in view" $ do
    let names = ["Shock", "Llanowar Elves", "Giant Growth", "Counterspell", "Dark Ritual", "Serra Angel", "Shivan Dragon", "Air Elemental", "Craw Wurm", "Demonic Tutor", "Wrath of God", "Disenchant", "Healing Salve", "Ancestral Recall", "Sol Ring", "Giant Spider", "Hill Giant", "Grizzly Bears", "Plains", "Island", "Mountain", "Forest", "Black Knight", "White Knight", "Pacifism", "Terror", "Unsummon"] <> replicate 4 "Swamp"
    printings <- traverse (S.printingOf s registry) names
    let (library, gs) = Foldable.foldr (\printing (ids, g) -> let (oid, g') = S.addObjectIn Zone.Library printing S.alice g in (oid : ids, g')) ([], Setup.emptyGame S.bothPlayers) printings
        request = requestFor gs (Prompt.Search (Decider.MkDecider S.alice) S.alice library 2)
        page picked typed = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked, Question.Web.query = Text.pack typed}
        tap picked typed label = Html.labelled (Text.pack "button") (Text.pack label) (page picked typed) >>= \path -> Html.handler (Text.pack "click") path (page picked typed)
        -- The options sorted by name (Question.Web.arranged).
        sorted = List.sortOn (Text.toCaseFold . Text.pack) names
        shock = Maybe.fromMaybe 0 (List.elemIndex "Shock" sorted)
        tutor = Maybe.fromMaybe 0 (List.elemIndex "Demonic Tutor" sorted)
    Spec.assertBool s (Text.isInfixOf (Text.pack "id=\"combo-filter\"") (Html.toText (page Set.empty ""))) "a box"
    Spec.assertBool s (Text.isInfixOf (Text.pack "4 more match.") (Html.content (page Set.empty ""))) "a button for at most comboPast"
    Spec.assertEqWith s "typed, then tapped" (tap Set.empty "tutor" "Demonic Tutor") (Just (Question.Web.MkToggle 0 (Int.toNaturalSaturating tutor)))
    Spec.assertBool s (Text.isInfixOf (Text.pack "data-enter=\"combo-first\"") (Html.toText (page Set.empty "tutor")) && Text.isInfixOf (Text.pack "id=\"combo-first\"") (Html.toText (page Set.empty "tutor"))) "Enter takes the match"
    Spec.assertEqWith s "filtered out" (tap Set.empty "tutor" "Shock") Nothing
    Spec.assertEqWith s "picked, kept in view" (tap (Set.singleton (0, Int.toNaturalSaturating shock)) "tutor" "\x2713 Shock") (Just (Question.Web.MkToggle 0 (Int.toNaturalSaturating shock)))
    Spec.assertEqWith s "alike cards share a stepper" (Html.search (\node -> Html.spoken node == Text.pack "One more Swamp \x00d7\&4") (page Set.empty "swa") >>= \path -> Html.handler (Text.pack "click") path (page Set.empty "swa")) (Just (Question.Web.MkToggle 0 (Int.toNaturalSaturating (Maybe.fromMaybe 0 (List.elemIndex "Swamp" sorted)))))
    Spec.assertBool s (Text.isInfixOf (Text.pack "aria-label=\"One more Swamp \x00d7\&4\" id=\"combo-first\"") (Html.toText (page Set.empty "swa"))) "Enter takes a shared match's plus"

  Spec.it s "CR 701.20e cards to choose from are listed by name, or as looked at where they were, and the list says which" $ do
    printings <- traverse (S.printingOf s registry) ["Shock", "Air Elemental", "Mountain"]
    bridge <- S.printingOf s registry "Mosswort Bridge"
    let into zone g0 = Foldable.foldl' (\(ids, g) printing -> let (oid, g') = S.addObjectIn zone printing S.alice g in (ids <> [oid], g')) ([], g0) printings
        (library, g1) = into Zone.Library (Setup.emptyGame S.bothPlayers)
        (hand, g2) = into Zone.Hand g1
        (source, gs) = S.addPermanent bridge S.alice g2
        card n = List.genericIndex library (n :: Natural.Type.Natural)
        labels request = fmap Html.content (filter (\b -> Foldable.elem (Html.content b) (fmap Text.pack ["Shock", "Air Elemental", "Mountain"])) (Html.elements (Text.pack "button") (Question.Web.view Wording.unnamed request Question.Web.blank)))
        says request note = Text.isInfixOf (Text.pack note) (Html.content (Question.Web.view Wording.unnamed request Question.Web.blank))
        search = requestFor gs (Prompt.Search (Decider.MkDecider S.alice) S.alice library 1)
        discard = requestFor gs (Prompt.ChooseDiscard (Decider.MkDecider S.alice) S.alice hand 1 Seq.empty)
        -- Looked at Shock, then Mountain, the choice offered by name.
        look oid = Event.recordEvent (GameEvent.Looked (Looked.MkLooked S.alice oid (Projection.project oid gs) (Set.singleton S.alice)))
        among = requestFor (look (card 2) (look (card 0) gs)) (Prompt.ChooseCardFromAmong (Decider.MkDecider S.alice) S.alice source (NonEmpty.fromList [card 2, card 0]))
    Spec.assertEqWith s "a search by name" (labels search) (fmap Text.pack ["Air Elemental", "Mountain", "Shock"])
    Spec.assertBool s (says search "Sorted by name.") "a search says so"
    Spec.assertEqWith s "the first by name finds its card" (Question.Web.step Wording.unnamed search (picking search [Question.Web.MkToggle 0 0]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Text (Text.pack ("$" <> show (ObjectId.unwrap (card 1))))]))
    Spec.assertEqWith s "a hand by name" (labels discard) (fmap Text.pack ["Air Elemental", "Mountain", "Shock"])
    Spec.assertBool s (says discard "Sorted by name.") "a hand says so"
    Spec.assertEqWith s "a hand, which the table shows, and cards never seen as no tiles" (fmap (\request -> Html.search (Text.isPrefixOf (Text.pack "<div class=\"seen among\">") . Html.toText) (Question.Web.view Wording.unnamed request Question.Web.blank)) [discard, search]) [Nothing, Nothing]
    Spec.assertEqWith s "cards looked at as looked at" (labels among) (fmap Text.pack ["Shock", "Mountain"])
    Spec.assertBool s (says among "In the order you looked at them." && not (says among "Sorted by name.")) "a look says so"

  Spec.it s "the log heads each turn the seat reads into, once" $ do
    let view = PlayerView.viewFor (Viewpoint.Seat S.alice) (Setup.emptyGame S.bothPlayers)
        (marks, first) = Log.unseen Wording.unnamed Map.empty view
    -- An empty game has yet to begin its first turn (CR 103.8).
    Spec.assertEqWith s "heading" (take 1 first) [Log.MkPregame]
    Spec.assertEqWith s "read" (snd (Log.unseen Wording.unnamed marks view)) []
    let event = Log.MkEvent Log.MkMajor . Text.pack
        turn n = Log.MkTurn n S.alice
    let busy = Question.Web.blank {Question.Web.logged = Seq.fromList (fmap (event . show) [1 :: Int .. 6]), Question.Web.fresh = 6}
        asked = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
    -- Read out, each turn under its own heading, newest first.
    let turns = Question.Web.blank {Question.Web.logged = Seq.fromList [turn 1, event "a", event "b", Log.MkTurn 2 S.bob, event "c", turn 3], Question.Web.fresh = 2}
        within cls html = Html.search (Text.isPrefixOf (Text.pack ("<" <> cls)) . Html.toText) html >>= \path -> Html.at path html
        recent = within "div class=\"log-news" (Question.Web.view Wording.unnamed asked turns)
    Spec.assertEqWith
      s
      "grouped by turn"
      (fmap (Text.Extra.splitOn ('<' :| "section class=\"log-turn\">") . Html.toText) recent)
      ( Just
          [ Text.pack "<div class=\"log-news sr-only\" aria-live=\"polite\"><div class=\"log-turns\">",
            Text.pack "<h3 class=\"log-turn-heading\">Turn 2 \x00b7 Player 2</h3><ul class=\"log-list\"><li class=\"fresh\">c</li></ul></section>",
            Text.pack "<h3 class=\"log-turn-heading\">Turn 1 \x00b7 You</h3><ul class=\"log-list\"><li>b</li><li>a</li></ul></section></div></div>"
          ]
      )
    -- Turn 1's heading is the twelfth newest entry, its event cut.
    let cut = Question.Web.blank {Question.Web.logged = Seq.fromList ([turn 1, event "old", turn 2] <> fmap (event . show) [1 :: Int .. 10])}
    Spec.assertBool s (maybe False (not . Text.isInfixOf (Text.pack "Turn 1") . Html.toText) (within "div class=\"log-news" (Question.Web.view Wording.unnamed asked cut))) "no heading whose events the cut left out"
    let screen = Question.Web.view Wording.unnamed asked busy
        opens html = within "details class=\"log\"" html >>= within "summary" >>= within "strong"
        panel html = within "details class=\"log\"" html >>= within "div class=\"log-panel\""
        bar = within "div class=\"turn-bar" screen
    Spec.assertBool s (Maybe.isJust (bar >>= opens)) "the turn opens the log"
    Spec.assertBool s (maybe False (Text.isPrefixOf (Text.pack "<div class=\"log-panel\" role=\"region\" aria-labelledby=\"log-panel-heading\"><h2 class=\"log-panel-heading\" id=\"log-panel-heading\">Log</h2>") . Html.toText) (bar >>= panel)) "under its own heading"
    Spec.assertEqWith s "nowhere else on the screen" (Text.count (Text.pack "log-panel\"") (Html.toText screen)) (maybe 0 (Text.count (Text.pack "log-panel\"") . Html.toText) bar)
    Spec.assertBool s (maybe True (Maybe.isNothing . opens) (within "div class=\"turn-bar" (Question.Web.view Wording.unnamed asked Question.Web.blank))) "nothing to open while nothing is logged"
    let shock = ObjectId.MkObjectId 5
        linked = Log.item Wording.unnamed (Just S.alice) (Just (Map.fromList [(Text.pack "Shock", shock), (Text.pack "Shocking Grasp", ObjectId.MkObjectId 6)], Question.Web.MkRead)) True False (event "You cast Shocking Grasp, then Shock.")
        tapped label = Html.labelled (Text.pack "button") (Text.pack label) linked >>= \path -> Html.handler (Text.pack "click") path linked
    Spec.assertEqWith s "a named card opens its sheet" (tapped "Shock") (Just (Question.Web.MkRead shock))
    Spec.assertEqWith s "the longest name wins" (tapped "Shocking Grasp") (Just (Question.Web.MkRead (ObjectId.MkObjectId 6)))
    Spec.assertEqWith s "newest turn first, its heading on top" (fmap snd (Foldable.toList (Log.newestFirst (Seq.fromList (zip [0 :: Int ..] [event "a", turn 1, event "b", event "c", turn 2, event "d"]))))) [turn 2, event "d", turn 1, event "c", event "b", event "a"]

  Spec.it s "a deed is folded in the log, listed where it is only read out, and one entry however it is read" $ do
    let deed heading = Log.MkDeed (Log.MkResolution (ObjectId.MkObjectId 5)) (Text.pack heading) . fmap (Log.MkEvent Log.MkMajor . Text.pack)
        shown = Text.unpack . Html.toText . (\folding -> Log.item Wording.unnamed (Just S.alice) Nothing folding False (deed "Your Shock" ["It hits."]))
        noted = Log.MkChanged (Text.pack "Zoe now plays Player 2's seat.")
        turn = Log.MkTurn 2 S.bob
    Spec.assertEqWith s "folded" (shown True) "<li><details class=\"log-deed\"><summary>Your Shock</summary><ul class=\"log-list\"><li>It hits.</li></ul></details></li>"
    Spec.assertEqWith s "read out" (shown False) "<li>Your Shock<ul class=\"log-list\"><li>It hits.</li></ul></li>"
    Spec.assertEqWith s "read on past a change of seat" (Foldable.toList (Log.appended (Seq.fromList [deed "Your Shock" ["a"], noted]) [deed "Your Shock: no legal target" ["b"]])) [deed "Your Shock: no legal target" ["a", "b"], noted]
    Spec.assertEqWith s "another turn's is another's" (Foldable.toList (Log.appended (Seq.fromList [deed "Your Shock" ["a"], turn]) [deed "Your Shock" ["b"]])) [deed "Your Shock" ["a"], turn, deed "Your Shock" ["b"]]
    let screen = Question.Web.view Wording.unnamed (requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) Question.Web.blank {Question.Web.logged = Seq.fromList [Log.MkTurn 1 S.alice, deed "Your Shock" ["It hits."]]}
    Spec.assertEqWith s "folded in the panel alone" (Text.count (Text.pack "class=\"log-deed\"") (Html.toText screen), Text.count (Text.pack "It hits.") (Html.toText screen)) (1, 2)

  Spec.it s "a priority offering only a pass, the hotseat's concession, and play or draw are answered unasked" $ do
    let gs = Setup.emptyGame S.bothPlayers
    Spec.assertEqWith s "pass" (Question.Web.automatic Stops.standard (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass]))) (Just (R.Number 0))
    Spec.assertEqWith s "concede" (Question.Web.automatic Stops.standard (bare (Text.pack "Concede") R.Null)) (Just (R.Text (Text.pack "Continues")))
    Spec.assertEqWith s "play first" (Question.Web.automatic Stops.standard (bare (Text.pack "PlayOrDraw") (R.Array [R.Text (Text.pack "Play"), R.Text (Text.pack "Draw")]))) (Just (R.Text (Text.pack "Play")))
    Spec.assertEqWith s "CR 103.1 among three seats, its own seat first" (Question.Web.automatic Stops.standard (bare (Text.pack "ChooseStarter") starters)) (Just (R.Text (Text.pack "0")))

  Spec.it s "CR 509 standard stops at the declare blockers step to show a block on the seat's side" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (attacker, b1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (blocker, b2) = S.addPermanent bears S.bob b1
        fought phase blocks =
          b2
            { GameState.turn =
                (GameState.turn b2)
                  { TurnRegisters.phase = phase,
                    TurnRegisters.combat = (TurnRegisters.combat (GameState.turn b2)) {Combat.attackers = Map.singleton attacker (AttackTarget.OfPlayer S.bob), Combat.blockers = blocks}
                  }
            }
        blocked = Map.singleton attacker (Set.singleton blocker)
        priority seat gs = requestFor gs (Prompt.ChooseAction (Decider.MkDecider seat) seat [Action.Pass])
        blocking = fought (Phase.Combat CombatStep.DeclareBlockers) blocked
    Spec.assertEqWith s "the attacker sees its block" (Question.Web.automatic Stops.standard (priority S.alice blocking)) Nothing
    Spec.assertEqWith s "the blocker's controller sees it too" (Question.Web.automatic Stops.standard (priority S.bob blocking)) Nothing
    Spec.assertEqWith s "no block passes" (Question.Web.automatic Stops.standard (priority S.alice (fought (Phase.Combat CombatStep.DeclareBlockers) Map.empty))) (Just (R.Number 0))
    Spec.assertEqWith s "nor any other step" (Question.Web.automatic Stops.standard (priority S.alice (fought (Phase.Combat CombatStep.CombatDamage) blocked))) (Just (R.Number 0))
    Spec.assertEqWith s "auto passes it" (Question.Web.automatic Stops.auto (priority S.alice blocking)) (Just (R.Number 0))

  Spec.it s "CR 508.2 / 509.2 auto stops once attackers or blockers are declared in a combat the seat is in, when it can act" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    embercleave <- S.printingOf s registry "Embercleave"
    viper <- S.printingOf s registry "Ambush Viper"
    mountain <- S.printingOf s registry "Mountain"
    forest <- S.printingOf s registry "Forest"
    jace <- S.printingOf s registry "Jace Beleren"
    siege <- S.printingOf s registry "Invasion of Zendikar"
    -- Each seat but carol's with a flash card and the mana for it.
    let (attacker, b1) = S.addPermanent bears S.alice (Setup.emptyGame S.threePlayers)
        (blocker, b2) = S.addPermanent bears S.bob b1
        (_, b3) = S.addHandCard embercleave S.alice (S.landsFor mountain S.alice 6 b2)
        (_, b4) = S.addHandCard viper S.bob (S.landsFor forest S.bob 2 b3)
        (_, b5) = S.addHandCard viper S.carol (S.landsFor forest S.carol 2 b4)
        (walker, b6) = S.addPermanent jace S.bob b5
        (battle, b7) = S.addPermanent siege S.alice b6
        board = b7 {GameState.objects = Map.adjust (\o -> o {Object.protector = Just S.bob}) battle (GameState.objects b7)}
        fought step targets blocks =
          board
            { GameState.turn =
                (GameState.turn board)
                  { TurnRegisters.phase = Phase.Combat step,
                    TurnRegisters.combat = (TurnRegisters.combat (GameState.turn board)) {Combat.attackers = targets, Combat.blockers = blocks}
                  }
            }
        at = Map.singleton attacker
        atBob = at (AttackTarget.OfPlayer S.bob)
        blocked = Map.singleton attacker (Set.singleton blocker)
        request decider seat gs = requestFor gs (Prompt.ChooseAction (Decider.MkDecider decider) seat (Engine.Action.legalActions seat gs))
        auto seat = Question.Web.automatic Stops.auto . request seat seat
        -- A pass the seat could do something besides.
        passed seat gs = (Offer.onlyPass (Question.offer (Request.question (request seat seat gs))), auto seat gs)
        passes = (Nothing, Just (R.Number 0))
        asks = (Nothing, Nothing)
    Spec.assertEqWith s "Embercleave on an unblocked attacker" (passed S.alice (fought CombatStep.DeclareBlockers atBob Map.empty)) asks
    Spec.assertEqWith s "and on a blocked one" (passed S.alice (fought CombatStep.DeclareBlockers atBob blocked)) asks
    Spec.assertEqWith s "a flash blocker for the player attacked" (passed S.bob (fought CombatStep.DeclareAttackers atBob Map.empty)) asks
    Spec.assertEqWith s "whose planeswalker is" (passed S.bob (fought CombatStep.DeclareAttackers (at (AttackTarget.OfPlaneswalker walker)) Map.empty)) asks
    Spec.assertEqWith s "CR 310.9b or who protects the battle that is" (passed S.bob (fought CombatStep.DeclareAttackers (at (AttackTarget.OfBattle battle)) Map.empty)) asks
    Spec.assertEqWith s "the blocking player, another attacked" (passed S.bob (fought CombatStep.DeclareBlockers (at (AttackTarget.OfPlayer S.carol)) blocked)) asks
    Spec.assertEqWith s "CR 724.1 the seat choosing for the player attacked" (Question.Web.automatic Stops.auto (request S.carol S.bob (fought CombatStep.DeclareAttackers atBob Map.empty) {GameState.control = S.turnControl S.carol S.bob})) Nothing
    Spec.assertEqWith s "combat damage passes" (passed S.alice (fought CombatStep.CombatDamage atBob Map.empty)) passes
    Spec.assertEqWith s "no attackers passes" (passed S.alice (fought CombatStep.DeclareAttackers Map.empty Map.empty)) passes
    Spec.assertEqWith s "a seat out of the combat passes" (passed S.carol (fought CombatStep.DeclareAttackers atBob Map.empty)) passes
    Spec.assertEqWith s "a lone pass passes" (Question.Web.automatic Stops.auto (requestFor (fought CombatStep.DeclareBlockers atBob Map.empty) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass]))) (Just (R.Number 0))

  Spec.it s "CR 733.2a a pass is repeated as often as its player says, from a button beside Pass" $ do
    loop <- ShortcutSpec.gond s registry S.bothPlayers
    let short = loop {ShortcutSpec.board = Limit.under Limits.standard {Limits.objects = 4 + Int.toNaturalSaturating (Map.size (GameState.objects (ShortcutSpec.board loop)))} (ShortcutSpec.board loop)}
        at combo hand counts = ShortcutSpec.playing combo Map.empty (ShortcutSpec.planned hand counts) >>= standingRequest
        proposes n times = Just (Question.Web.MkReplied (R.Array [R.Number n, R.Number times]))
        stepped picks request = Foldable.foldl' (\picked (event, typed) -> case Question.Web.step Wording.unnamed request picked event (Text.pack typed) of Question.Web.MkPicking now -> now; _ -> picked) (Question.Web.initial request) picks
        says picked piece request = Text.isInfixOf (Text.pack piece) (pageText request picked)
        menu = at loop 1 []
        asked = at loop 1 [0]
        cut = at short 1 [9, 0]
        two = at loop 2 [0]
    Spec.assertEqWith s "Repeat\x2026, beside Pass" (fmap (\request -> tapOn request Set.empty "Repeat\x2026") menu) (fmap (fmap (Question.Web.MkReplied . R.Number . toInteger) . repeatIndex) menu)
    Spec.assertBool s (maybe False (Maybe.isJust . repeatIndex) menu) "which the menu offers"
    let only actions = Offer.onlyPass . Question.offer . Request.question $ requestFor (ShortcutSpec.board loop) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice actions)
    Spec.assertEqWith s "a seat that can repeat can do more than pass" (Maybe.isJust (only [Action.Pass]), only [Action.Pass, Action.RepeatPass]) (True, Nothing)
    Spec.assertEqWith s "no level answers the proposal" (fmap (\request -> fmap (\level -> Question.Web.automatic level request) [Stops.auto, Stops.standard, Stops.full]) asked) (Just [Nothing, Nothing, Nothing])
    Spec.assertEqWith s "nor does a stop passing on" (fmap (\request -> fmap (\stop -> fst (Question.Web.passesFor stop request)) [Question.Web.MkStacked, Question.Web.MkTurns Question.Web.MkOwnTurn]) asked) (Just [Nothing, Nothing])
    Spec.assertEqWith s "its steps" (fmap (says Set.empty "You activate Grizzly BearsYou passPlayer 2 passesYou passPlayer 2 passes") asked) (Just True)
    Spec.assertEqWith s "once, until told otherwise" (asked >>= \request -> tapOn request (stepped [] request) "Propose") (proposes 0 1)
    Spec.assertEqWith s "one more" (asked >>= \request -> tapOn request (stepped [] request) "One more times") (Just (Question.Web.MkPicking (Set.fromList [(0, 0), (1, 2)])))
    Spec.assertEqWith s "a count typed" (asked >>= \request -> tapOn request (stepped [(Question.Web.MkTyped, "50")] request) "Propose") (proposes 0 50)
    Spec.assertEqWith s "past the most" (fmap (\request -> Question.Web.step Wording.unnamed request Set.empty Question.Web.MkTyped (Text.pack "101")) asked) (Just (Question.Web.MkRefused (Text.pack "Type a number from 1 to 100.")))
    Spec.assertEqWith s "or none" (asked >>= \request -> tapOn request Set.empty "Never mind") (Just (Question.Web.MkReplied R.Null))
    Spec.assertEqWith s "a lower most is explained, and taken" (fmap (\request -> (says (stepped [] request) "This can only be repeated 3 times." request, tapOn request (stepped [] request) "Propose")) cut) (Just (True, proposes 0 3))
    Spec.assertEqWith s "and not before" (fmap (says Set.empty "can only be repeated") asked) (Just False)
    Spec.assertEqWith s "the newest pass first, each by its first step and length" (fmap (says Set.empty "Activate Grizzly Bears (5 steps)Activate Grizzly Bears (10 steps)") two) (Just True)
    Spec.assertEqWith s "another picked" (two >>= \request -> tapOn request (stepped [(Question.Web.MkToggle 0 1, "")] request) "Propose") (proposes 1 1)

  Spec.it s "CR 733.2b / 733.2c a shortcut is accepted, or stopped in a repeat with something on the stack, and stopping it leaves no Pass" $ do
    loop <- ShortcutSpec.gond s registry S.bothPlayers >>= ShortcutSpec.lightning s registry S.bob
    unarmed <- ShortcutSpec.gond s registry S.bothPlayers
    let reviewOf combo = do
          ended <- ShortcutSpec.playing combo Map.empty (ShortcutSpec.planned 1 [2])
          (pid, proposal, points) <- Maybe.listToMaybe (ShortcutSpec.reviews (ShortcutSpec.planOf ended))
          pure (requestFor (ShortcutSpec.board combo) (Prompt.ReviewShortcut (Decider.MkDecider pid) pid proposal points))
        reviewed = reviewOf loop
        stop :: Set.Set (Natural.Type.Natural, Natural.Type.Natural)
        stop = Set.singleton (0, 0)
        replies n = Just (Question.Web.MkReplied (R.Number n))
        tap picked label = reviewed >>= \request -> tapOn request picked label
        stopped = ShortcutSpec.playing loop (Map.singleton S.bob (ShortcutPoint.MkShortcutPoint 1 2)) (ShortcutSpec.planned 1 [1]) >>= standingRequest
        levels request = fmap (\level -> Question.Web.automatic level request) [Stops.auto, Stops.standard, Stops.full]
        skips request = fmap (\until' -> fst (Question.Web.passesFor until' request)) [Question.Web.MkStacked, Question.Web.MkTurns Question.Web.MkOwnTurn]
    Spec.assertEqWith s "who proposes what" (fmap (Text.isInfixOf (Text.pack "Player 1 wants to repeat this 2 times.Player 1 activates Grizzly BearsPlayer 1 passesYou pass") . flip pageText Set.empty) reviewed) (Just True)
    Spec.assertEqWith s "accepting" (tap Set.empty "Accept") (replies 0)
    Spec.assertEqWith s "stopping" (tap Set.empty "Stop it\x2026") (Just (Question.Web.MkPicking stop))
    Spec.assertEqWith s "at each chance of the first repeat" (fmap (tap stop) ["With Grizzly Bears's ability on the stack", "With Intruder Alarm's ability on the stack"]) [replies 1, replies 2]
    Spec.assertEqWith s "then the next repeat" (tap stop "One more repeat") (Just (Question.Web.MkPicking (Set.insert (1, 2) stop)))
    Spec.assertEqWith s "and its chances" (fmap (tap (Set.insert (1, 2) stop)) ["With Grizzly Bears's ability on the stack", "With Intruder Alarm's ability on the stack"]) [replies 3, replies 4]
    Spec.assertEqWith s "or back" (tap stop "Back") (Just (Question.Web.MkPicking Set.empty))
    Spec.assertEqWith s "no chance, so only Accept" (reviewOf unarmed >>= \request -> pure (fmap (tapOn request Set.empty) ["Accept", "Stop it\x2026"])) (Just [replies 0, Nothing])
    Spec.assertEqWith s "neither a level nor a stop passing on answers the review" (fmap (\request -> levels request <> skips request) reviewed) (Just (replicate 5 Nothing))
    Spec.assertEqWith s "nor the priority after stopping it" (fmap (\request -> levels request <> skips request) stopped) (Just (replicate 5 Nothing))
    Spec.assertEqWith s "which has no Pass" (stopped >>= \request -> tapOn request Set.empty "Let it resolve") Nothing
    Spec.assertEqWith s "and says why" (fmap (Text.isInfixOf (Text.pack "You stopped the shortcut, so do something other than pass.") . flip pageText Set.empty) stopped) (Just True)
    three <- ShortcutSpec.gond s registry S.threePlayers >>= ShortcutSpec.lightning s registry S.bob
    let conceding = do
          request <- ShortcutSpec.playing three (Map.singleton S.bob (ShortcutPoint.MkShortcutPoint 1 2)) (ShortcutSpec.planned 1 [1]) >>= standingRequest
          let page = Question.Web.view Wording.unnamed request Question.Web.blank
          path <- Html.search (\html -> case html of Html.MkElement node -> Maybe.isJust (Html.propertyOf (Text.pack "data-concede") node); Html.MkText _ -> False) page
          event <- Html.handler (Text.pack "concede") path page
          pure (event, Question.Web.step Wording.unnamed request Set.empty event Text.empty)
    Spec.assertEqWith s "CR 104.3a and still concedes, where that ends no game" conceding (Just (Question.Web.MkConcede, Question.Web.MkConceded))

  Spec.it s "CR 733.2a a shortcut's steps say what each player chose, but not what another player can't see" $ do
    loop <- ShortcutSpec.gond s registry S.bothPlayers >>= ShortcutSpec.champion s registry
    three <- ShortcutSpec.gond s registry S.threePlayers >>= ShortcutSpec.champion s registry
    trader <- ShortcutSpec.soultrader s registry False
    bolt <- S.printingOf s registry "Lightning Bolt"
    let proposing combo hand = ShortcutSpec.playing combo Map.empty (ShortcutSpec.planned hand [0])
        reviewed = do
          ended <- ShortcutSpec.playing loop Map.empty (ShortcutSpec.planned 1 [2])
          (pid, proposal, points) <- Maybe.listToMaybe (ShortcutSpec.reviews (ShortcutSpec.planOf ended))
          pure (requestFor (ShortcutSpec.board loop) (Prompt.ReviewShortcut (Decider.MkDecider pid) pid proposal points))
        says piece = fmap (Text.isInfixOf (Text.pack piece) . flip pageText Set.empty)
        logged standing = do
          ShortcutSpec.MkStanding _ asked <- standing
          change <- case Asked.prompt asked of
            Prompt.ProposeShortcut {} -> Change.repeating asked (Just (ShortcutRepeat.MkShortcutRepeat 0 3)) Nothing
            _ -> Nothing
          pure (Change.sentence Wording.unnamed change)
        -- The proposal as if Alice had chosen this object in its first step.
        choosing gs oid = do
          ShortcutSpec.MkStanding _ asked <- proposing loop 1
          case Asked.prompt asked of
            Prompt.ProposeShortcut decider pid (pass NonEmpty.:| _) ->
              let step = (NonEmpty.head (ShortcutPass.steps pass)) {ShortcutStep.choices = [ShortcutAnswer.MkShortcutAnswer S.alice PromptKind.ChoosePermanent (Response.ChosePermanent oid) Nothing]}
               in pure (requestFor gs (Prompt.ProposeShortcut decider pid (NonEmpty.singleton pass {ShortcutPass.steps = NonEmpty.singleton step})))
            _ -> Nothing
        chose offer = Protocol.field "passes" offer >>= Protocol.arrayOf >>= Maybe.listToMaybe >>= Protocol.field "steps" >>= Protocol.arrayOf >>= Maybe.listToMaybe >>= Protocol.field "choices"
        told gs = fmap (chose . Question.offer . Request.question) . choosing gs
        chosen oid = Protocol.encodeAnswer (Prompt.ChoosePermanent (Decider.MkDecider S.alice) S.alice oid (NonEmpty.singleton oid) Seq.empty Nothing) oid
        entry more = Just (Just (R.Array [R.Object ([(Text.pack "player", R.Text (Text.pack "0")), (Text.pack "kind", R.Text (Text.pack "ChoosePermanent"))] <> more)]))
        -- The Grizzly Bears the first pass sacrifices, and the game once it has.
        sacrificed = (,) <$> fmap ShortcutSpec.gameOf (proposing trader 1) <*> Maybe.listToMaybe (drop 2 (Map.keys (GameState.objects (ShortcutSpec.board trader))))
        (held, holding) = S.addHandCard bolt S.alice (ShortcutSpec.board loop)
        (shown, standing') = S.addPermanent bolt S.alice (ShortcutSpec.board loop)
    Spec.assertEqWith s "to who reviews it" (says "You pass, then use Auriok Champion's optional effect" reviewed) (Just True)
    Spec.assertEqWith s "to who proposes it" (says "Player 2 passes, then uses Auriok Champion's optional effect" (proposing loop 1 >>= standingRequest)) (Just True)
    Spec.assertEqWith s "whoever passed last" (says "Player 3 passes, then Player 2 uses Auriok Champion's optional effect" (proposing three 1 >>= standingRequest)) (Just True)
    Spec.assertEqWith s "an object by name" (says "You activate Warren Soultrader, then choose sacrifices: Squirrel" (proposing trader 2 >>= standingRequest)) (Just True)
    Spec.assertEqWith s "in the log" (logged (proposing loop 1)) (Just (Text.pack "Player 1 repeated this 3 times: activate Grizzly Bears, Player 2 uses Auriok Champion's optional effect."))
    Spec.assertEqWith s "CR 400.2 a card in hand only by the choice's kind" (told holding held) (entry [])
    Spec.assertEqWith s "a permanent gone since, by the name it had" (sacrificed >>= uncurry told) (sacrificed >>= \(_, oid) -> entry [(Text.pack "answer", R.Object [(Text.pack "object", chosen oid), (Text.pack "name", R.Text (Text.pack "Grizzly Bears"))])])
    Spec.assertEqWith s "a permanent by itself" (told standing' shown) (entry [(Text.pack "answer", chosen shown)])

  Spec.it s "CR 733.2a / 733.2b a pass that goes through a combat says each step it comes to, and who attacks, bands and blocks in it" $ do
    loop <- ShortcutSpec.ventmaw s registry ["Benalish Hero"] ["Fog Bank"]
    let visited times = ShortcutSpec.visiting [Phase.PostcombatMain] loop Map.empty (ShortcutSpec.planned 1 [times])
        proposed = visited 0 >>= standingRequest >>= \request -> pure (pageText request Set.empty)
        reviewed = do
          (pid, proposal, points) <- visited 1 >>= Maybe.listToMaybe . ShortcutSpec.reviews . ShortcutSpec.planOf
          pure (requestFor (ShortcutSpec.board loop) (Prompt.ReviewShortcut (Decider.MkDecider pid) pid proposal points))
        says piece = fmap (Text.isInfixOf (Text.pack piece))
    Spec.assertEqWith s "the attack" (says "In your beginning of combat: You passPlayer 2 passes, then you declare attackers: Savage Ventmaw, Benalish Hero, then you declare bands: Savage Ventmaw (Benalish Hero)In your declare attackers step: You pass" proposed) (Just True)
    Spec.assertEqWith s "the block" (says "Player 2 passes, then declares blockers: Fog Bank (Savage Ventmaw)In your declare blockers step: You pass" proposed) (Just True)
    Spec.assertEqWith s "where Bob may stop it" (reviewed >>= \request -> tapOn request (Set.singleton (0, 0)) "In Player 1's declare attackers step") (Just (Question.Web.MkReplied (R.Number 1)))

  Spec.it s "CR 733.2a / 733.2b everyone passing until the stack is empty is proposed beside Pass, and stopped by what is on the stack" $ do
    found <- ShortcutSpec.wardens s registry Limits.standard
    let steps = ShortcutPass.steps <$> foldMap (fst . ShortcutSpec.passed 0 Action.PassAhead) found
        requested :: PlayerId.PlayerId -> (Decider.Decider -> PlayerId.PlayerId -> Prompt.Prompt r) -> Maybe Request.Request
        requested seat prompt = fmap (\(ShortcutSpec.MkPassing gs _ _) -> requestFor gs (prompt (Decider.MkDecider seat) seat)) found
        menu = requested S.alice (\decider pid -> Prompt.ChooseAction decider pid [Action.Pass, Action.PassAhead])
        proposing short = do
          along <- Maybe.listToMaybe steps
          requested S.alice (\decider pid -> Prompt.ProposeShortcut decider pid (NonEmpty.singleton (ShortcutPass.MkShortcutPass along Nothing 1 short)))
        review = do
          along <- Maybe.listToMaybe steps
          requested S.bob (\decider pid -> Prompt.ReviewShortcut decider pid (ShortcutProposal.MkShortcutProposal S.alice along Nothing 1 Nothing) [ShortcutPoint.MkShortcutPoint 1 1, ShortcutPoint.MkShortcutPoint 1 3])
        says text = fmap (Text.isInfixOf (Text.pack text) . flip pageText Set.empty)
        stop :: Set.Set (Natural.Type.Natural, Natural.Type.Natural)
        stop = Set.singleton (0, 0)
        changed short answer = do
          ShortcutSpec.MkPassing gs _ _ <- found
          along <- Maybe.listToMaybe steps
          let decider = Decider.MkDecider
              held = Change.repeating (Asked.MkAsked [] gs (Prompt.ProposeShortcut (decider S.alice) S.alice (NonEmpty.singleton (ShortcutPass.MkShortcutPass along Nothing 1 short)))) (Just (ShortcutRepeat.MkShortcutRepeat 0 1)) Nothing
          fmap (Change.sentence Wording.unnamed) (Change.repeating (Asked.MkAsked [] gs (Prompt.ReviewShortcut (decider S.bob) S.bob (ShortcutProposal.MkShortcutProposal S.alice along Nothing 1 Nothing) [])) answer held)
    Spec.assertEqWith s "the button" (menu >>= \request -> tapOn request Set.empty "Everyone passes\x2026") (Just (Question.Web.MkReplied (R.Number 1)))
    Spec.assertEqWith s "no more to do than pass" (menu >>= Offer.onlyPass . Question.offer . Request.question) (Just 0)
    Spec.assertEqWith s "what is proposed" (says "Propose that everyone passes?You pass with" (proposing False)) (Just True)
    Spec.assertEqWith s "with no count" (says "Times" (proposing False)) (Just False)
    Spec.assertEqWith s "proposing it" (proposing False >>= \request -> tapOn request Set.empty "Propose") (Just (Question.Web.MkReplied (R.Array [R.Number 0, R.Number 1])))
    Spec.assertEqWith s "whether it stops short" (fmap (says "This stops before the stack is empty." . proposing) [False, True]) [Just False, Just True]
    Spec.assertEqWith s "the review" (says "Player 1 wants everyone to pass.Player 1 passes with" review) (Just True)
    Spec.assertEqWith s "stopped at either trigger" (fmap (\label -> review >>= \request -> tapOn request stop label) ["With Essence Warden's ability on the stack", "With Soul Warden's ability on the stack"]) (fmap (Just . Question.Web.MkReplied . R.Number) [1, 2])
    Spec.assertEqWith s "in no repeat" (review >>= \request -> tapOn request stop "One more repeat") Nothing
    Spec.assertEqWith s "the log, accepted and stopped" (fmap (changed False) [Nothing, Just (ShortcutPoint.MkShortcutPoint 1 3)]) (fmap (Just . Text.pack) ["Player 1 had everyone pass.", "Player 1 set out to have everyone pass. Player 2 stopped it."])

  Spec.it s "CR 733.2a a shortcut's steps say what a choice by number picked, and how a cost was paid" $ do
    ordered <- ShortcutSpec.gond s registry S.bothPlayers >>= ShortcutSpec.ordering s registry "Soul Warden"
    modal <- ShortcutSpec.kiki s registry "Deceiver Exarch"
    paying <- ShortcutSpec.soultrader s registry True
    bears <- S.printingOf s registry "Grizzly Bears"
    -- With a permanent of Bob's, so that both modes have a target.
    let opposed = modal {ShortcutSpec.board = snd (S.addPermanent bears S.bob (ShortcutSpec.board modal))}
        steps combo = do
          request <- ShortcutSpec.playing combo Map.empty (ShortcutSpec.planned 2 [0]) >>= standingRequest
          shown <- Request.view request
          pass <- Protocol.field "passes" (Question.offer (Request.question request)) >>= Protocol.arrayOf >>= Maybe.listToMaybe
          pure (filter (Text.isInfixOf (Text.pack ", then ")) (Question.Web.shortcutSteps Wording.unnamed shown pass))
        said :: [String] -> Maybe [Text.Text]
        said = Just . fmap Text.pack
        logged = do
          ShortcutSpec.MkStanding _ asked <- ShortcutSpec.playing opposed Map.empty (ShortcutSpec.planned 2 [0])
          change <- case Asked.prompt asked of
            Prompt.ProposeShortcut {} -> Change.repeating asked (Just (ShortcutRepeat.MkShortcutRepeat 0 1)) Nothing
            _ -> Nothing
          pure (Change.sentence Wording.unnamed change)
        -- Two abilities of one source, then one of another's.
        entry source text = R.Object [(Text.pack "source", R.Object [(Text.pack "object", R.Null), (Text.pack "name", R.Text (Text.pack source))]), (Text.pack "text", R.Text (Text.pack text))]
        alike = R.Array [entry "Hero" "One.", entry "Hero" "Two.", entry "Alarm" "Three."]
        view = PlayerView.viewFor Viewpoint.Public (ShortcutSpec.board opposed)
    Spec.assertEqWith s "CR 603.3b the triggers, the first put on the stack first" (steps ordered) (said ["Player 2 passes, then you order triggers: Soul Warden, Intruder Alarm"])
    Spec.assertEqWith s "CR 700.2 the mode" (steps opposed) (said ["You activate Kiki-Jiki, Mirror Breaker, then choose targets: Deceiver Exarch", "Player 2 passes, then you choose modes: Untap target permanent you control, then you choose targets: Kiki-Jiki, Mirror Breaker"])
    Spec.assertEqWith s "the mana made, and what is ordered" (steps paying) (said ["You activate a mana ability of Treasure Token, then choose mana yield: {W}", "You activate Warren Soultrader, then choose sacrifices: Squirrel Token", "Player 2 passes, then you order timestamps: Treasure Token, Squirrel Token"])
    Spec.assertEqWith s "in the log" logged (Just (Text.pack "Player 1 repeated this once: activate Kiki-Jiki, Mirror Breaker, choose targets: Deceiver Exarch, choose modes: Untap target permanent you control, choose targets: Kiki-Jiki, Mirror Breaker."))
    Spec.assertEqWith s "one source's abilities by their text" (Offer.chosenName Nothing view alike) (Text.pack "Hero \x201cOne.\x201d, Hero \x201cTwo.\x201d, Alarm")

  Spec.it s "CR 733.2a / 733.2b everyone passing to a later step names where it ends, and is stopped by step" $ do
    found <- ShortcutSpec.ahead Engine.playGame <$> ShortcutSpec.turns s registry []
    let says text = fmap (Text.isInfixOf (Text.pack text))
        proposing picks = fmap (\(gs, offered) -> pageText (requestFor gs (Prompt.ProposeShortcut (Decider.MkDecider S.alice) S.alice offered)) picks) found
        review = do
          (gs, offered) <- found
          pass <- Maybe.listToMaybe (drop 4 (NonEmpty.toList offered))
          pure (requestFor gs (Prompt.ReviewShortcut (Decider.MkDecider S.bob) S.bob (ShortcutProposal.MkShortcutProposal S.alice (ShortcutPass.steps pass) (ShortcutPass.upTo pass) 1 Nothing) [ShortcutPoint.MkShortcutPoint 1 1, ShortcutPoint.MkShortcutPoint 1 7]))
        sent = do
          (gs, offered) <- found
          tapOn (requestFor gs (Prompt.ProposeShortcut (Decider.MkDecider S.alice) S.alice offered)) (Set.singleton (0, 4)) "Propose"
    Spec.assertEqWith s "the nearest first" (says "Propose that everyone passes to your beginning of combat?" (proposing Set.empty)) (Just True)
    Spec.assertEqWith s "each place" (says "To your end stepTo Player 2's upkeepAs far as possible, to Player 2's upkeep" (proposing Set.empty)) (Just True)
    Spec.assertEqWith s "another picked, its passes by step" (says "Propose that everyone passes to your end step?" (proposing (Set.singleton (0, 4)))) (Just True)
    Spec.assertEqWith s "each step's passes together" (says "In your postcombat main phase, you pass, then Player 2 passes" (proposing (Set.singleton (0, 4)))) (Just True)
    Spec.assertEqWith s "that the last can go no further" (fmap (says "This is as far as one proposal can go." . proposing . Set.singleton . (,) 0) [5, 6]) [Just False, Just True]
    Spec.assertEqWith s "the one picked sent" sent (Just (Question.Web.MkReplied (R.Array [R.Number 4, R.Number 1])))
    Spec.assertEqWith s "the review" (says "Player 1 wants everyone to pass to Player 1's end step." (fmap (\request -> pageText request Set.empty) review)) (Just True)
    Spec.assertEqWith s "stopped by step" (fmap (\label -> review >>= \request -> tapOn request (Set.singleton (0, 0)) label) ["In Player 1's precombat main phase", "In Player 1's end of combat"]) (fmap (Just . Question.Web.MkReplied . R.Number) [1, 2])

  Spec.it s "CR 733.2 the log tells a shortcut in one line, in place of all it did" $ do
    loop <- ShortcutSpec.gond s registry S.bothPlayers >>= ShortcutSpec.lightning s registry S.bob
    let proposedAt = ShortcutSpec.playing loop Map.empty (ShortcutSpec.planned 1 [0])
        after' = ShortcutSpec.playing loop Map.empty (ShortcutSpec.planned 1 [3])
        proposal = case proposedAt of
          Just (ShortcutSpec.MkStanding _ asked) | Prompt.ProposeShortcut {} <- Asked.prompt asked -> Change.repeating asked (Just (ShortcutRepeat.MkShortcutRepeat 0 3)) Nothing
          _ -> Nothing
        review = do
          ended <- after'
          (pid, shown, points) <- Maybe.listToMaybe (ShortcutSpec.reviews (ShortcutSpec.planOf ended))
          pure (Asked.MkAsked [] (ShortcutSpec.board loop) (Prompt.ReviewShortcut (Decider.MkDecider pid) pid shown points))
        reviewedAs answer = review >>= \asked -> Change.repeating asked answer proposal
        viewed pid standing = PlayerView.viewFor (Viewpoint.Seat pid) (ShortcutSpec.gameOf standing)
        fresh = Seat.newSeat Wording.unnamed (Just S.bob) Ending.unseen Stops.standard
        -- Bob's log from the proposal on: the line, then what the next view adds.
        told change = do
          before <- proposedAt
          ended <- after'
          let read' = Seat.stand S.bob (viewed S.bob before) 0 fresh
              -- A guest's page draws the game as it stood once more before
              -- it hears how it stands.
              noted = Seat.stand S.bob (viewed S.bob ended) 0 (Seat.witness (viewed S.bob before) (Seat.note change S.bob read'))
              -- All he had to read before it is there still.
              had = Seat.loggedFor S.bob (Seat.witness (viewed S.bob before) fresh)
          pure (Seq.length had > 0, Seq.take (Seq.length had) (Seat.loggedFor S.bob noted) == had, Foldable.toList (Seq.drop (Seq.length had) (Seat.loggedFor S.bob noted)), filter (not . Log.isTurn) (Foldable.toList (Seq.drop (Seq.length (Seat.loggedFor S.bob noted)) (Seat.loggedFor S.bob (Seat.witness (viewed S.bob ended) noted)))))
        line = Log.MkChanged . Text.pack
        -- What the game does past the view the line sums up.
        onward change = do
          before <- proposedAt
          ended <- after'
          next <- ShortcutSpec.playing loop Map.empty (ShortcutSpec.planned 5 [])
          let noted = Seat.stand S.bob (viewed S.bob ended) 0 (Seat.note change S.bob (Seat.stand S.bob (viewed S.bob before) 0 fresh))
          pure (Seq.length (Seat.loggedFor S.bob (Seat.witness (viewed S.bob next) noted)) > Seq.length (Seat.loggedFor S.bob noted) + 1)
    Spec.assertEqWith s "accepted" (reviewedAs Nothing >>= told) (Just (True, True, [line "Player 1 repeated this 3 times: activate Grizzly Bears."], []))
    Spec.assertEqWith s "and logs on from there" (reviewedAs Nothing >>= onward) (Just True)
    Spec.assertEqWith s "stopped" (reviewedAs (Just (ShortcutPoint.MkShortcutPoint 2 2)) >>= told) (Just (True, True, [line "Player 1 set out to repeat this 3 times: activate Grizzly Bears. Player 2 stopped it in repeat 2."], []))
    both <- ShortcutSpec.gond s registry S.bothPlayers
    let alices = ShortcutSpec.playing both Map.empty (ShortcutSpec.planned 1 [0])
        -- The proposal as if Bob had taken its first step too.
        shared = do
          ShortcutSpec.MkStanding _ asked <- alices
          case Asked.prompt asked of
            Prompt.ProposeShortcut decider pid (pass NonEmpty.:| _) ->
              let steps = ShortcutPass.steps pass
                  did = (NonEmpty.head steps) {ShortcutStep.player = S.bob}
               in Change.repeating asked {Asked.prompt = Prompt.ProposeShortcut decider pid (NonEmpty.singleton pass {ShortcutPass.steps = steps <> NonEmpty.singleton did})} (Just (ShortcutRepeat.MkShortcutRepeat 0 3)) Nothing
            _ -> Nothing
    Spec.assertEqWith s "another player's part named as theirs" (fmap (Change.sentence Wording.unnamed) shared) (Just (Text.pack "Player 1 repeated this 3 times: activate Grizzly Bears, Player 2 activates Grizzly Bears."))

  Spec.it s "CR 115.1 standard stops at something on the stack aimed at the seat, and auto passes it" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    bolt <- S.printingOf s registry "Lightning Bolt"
    counterspell <- S.printingOf s registry "Counterspell"
    growth <- S.printingOf s registry "Giant Growth"
    mountain <- S.printingOf s registry "Mountain"
    island <- S.printingOf s registry "Island"
    forest <- S.printingOf s registry "Forest"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    sorcerersCard <- S.cardOf s registry "Prodigal Sorcerer"
    ping <- maybe (Spec.assertFailure s "Prodigal Sorcerer has no activated ability") pure (Maybe.listToMaybe (foldMap Face.activatedAbilities (Card.Type.faces sorcerersCard)))
    let (hers, b1) = S.addPermanent bears S.alice (Setup.emptyGame S.threePlayers)
        (his, b2) = S.addPermanent bears S.bob b1
        (pinger, b3) = S.addPermanent sorcerer S.bob b2
        board = Foldable.foldl' (\gs (land, pid) -> S.landsFor land pid 3 gs) b3 ((,) <$> [mountain, island, forest] <*> [S.alice, S.bob])
        aiming wanted p = case p of
          Prompt.ChooseTargets _ _ _ offer -> fmap (Set.filter wanted . snd) offer
          _ -> S.identityAnswer p
        casting pid printing wanted gs =
          let (card, held) = S.addHandCard printing pid gs
           in S.runPure (aiming wanted) held (S.cast pid card)
        atPlayer pid = (== Just pid) . Recipient.playerOf
        atObject oid = (== Just oid) . Recipient.objectOf
        top gs = Maybe.listToMaybe (TurnRegisters.stack (GameState.turn gs))
        atTop gs = (== top gs) . Recipient.objectOf
        lonePass decider pid gs = requestFor gs (Prompt.ChooseAction (Decider.MkDecider decider) pid [Action.Pass])
        asked level gs = Question.Web.automatic level (lonePass S.alice S.alice gs)
        standard = asked Stops.standard
        passed = Just (R.Number 0)
        aimedTargets gs = fmap ObjectView.targets (foldMap PlayerView.Type.stack (Request.view (lonePass S.alice S.alice gs)))
        atAlice = casting S.bob bolt (atPlayer S.alice) board
        atBob = casting S.alice bolt (atPlayer S.bob) board
        hisSpell = casting S.bob bolt (atPlayer S.bob) board
    Spec.assertEqWith s "the Bolt targets alice" (aimedTargets atAlice) [[Recipient.ToPlayer S.alice]]
    Spec.assertEqWith s "a Bolt at her" (standard atAlice) Nothing
    Spec.assertEqWith s "a Bolt at her creature" (standard (casting S.bob bolt (atObject hers) board)) Nothing
    Spec.assertEqWith s "a Counterspell at her spell" (standard (casting S.bob counterspell (atTop atBob) atBob)) Nothing
    Spec.assertEqWith s "an ability at her" (standard (S.runPure (aiming (atPlayer S.alice)) board (Activate.activateAbility S.bob pinger ping))) Nothing
    Spec.assertEqWith s "a Bolt at her under her own spell, holding priority" (asked Stops.standard {Stops.holds = True} (casting S.alice growth (atObject hers) atAlice)) Nothing
    Spec.assertEqWith s "but her own spell on top resolves first" (standard (casting S.alice growth (atObject hers) atAlice)) passed
    Spec.assertEqWith s "CR 724.1 a Bolt at bob, whose choices carol makes" (Question.Web.automatic Stops.standard (lonePass S.carol S.bob atBob {GameState.control = S.turnControl S.carol S.bob})) Nothing
    Spec.assertEqWith s "auto passes a Bolt at her" (asked Stops.auto atAlice) passed
    Spec.assertEqWith s "her own spell at bob passes" (standard atBob) passed
    Spec.assertEqWith s "her own spell at her creature passes" (standard (casting S.alice growth (atObject hers) board)) passed
    Spec.assertEqWith s "bob's spell at his own creature passes" (standard (casting S.bob growth (atObject his) board)) passed
    Spec.assertEqWith s "bob's Counterspell at his own spell passes" (standard (casting S.bob counterspell (atTop hisSpell) hisSpell)) passed
    Spec.assertEqWith s "an empty stack passes" (standard board) passed

  Spec.it s "CR 509.2 standard stops for a block on the seat's side with another's spell not aimed at the seat on the stack" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    growth <- S.printingOf s registry "Giant Growth"
    forest <- S.printingOf s registry "Forest"
    let (attacker, b1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (blocker, b2) = S.addPermanent bears S.bob b1
        board = S.landsFor forest S.bob 1 (S.landsFor forest S.alice 1 b2)
        fought blocks = board {GameState.turn = (GameState.turn board) {TurnRegisters.phase = Phase.Combat CombatStep.DeclareBlockers, TurnRegisters.combat = (TurnRegisters.combat (GameState.turn board)) {Combat.attackers = Map.singleton attacker (AttackTarget.OfPlayer S.bob), Combat.blockers = blocks}}}
        blocked = fought (Map.singleton attacker (Set.singleton blocker))
        choosing target p = case p of
          Prompt.ChooseTargets _ _ _ offer -> fmap (Set.filter ((== Just target) . Recipient.objectOf) . snd) offer
          _ -> S.identityAnswer p
        casting pid target gs = let (card, held) = S.addHandCard growth pid gs in S.runPure (choosing target) held (S.cast pid card)
        standard gs = Question.Web.automatic Stops.standard (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass]))
    Spec.assertEqWith s "her own spell" (standard (casting S.alice attacker blocked)) (Just (R.Number 0))
    Spec.assertEqWith s "bob's at his blocker" (standard (casting S.bob blocker blocked)) Nothing
    Spec.assertEqWith s "the same with no block" (standard (casting S.bob blocker (fought Map.empty))) (Just (R.Number 0))

  Spec.it s "CR 724.1 auto stops in the main phase of a turn the seat controls" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, gs0) = S.addObjectIn Zone.Hand mountain S.bob (Setup.emptyGame S.bothPlayers)
        gs = gs0 {GameState.turn = (GameState.turn gs0) {TurnRegisters.activePlayer = S.bob, TurnRegisters.phase = Phase.PrecombatMain}}
        auto decider = Question.Web.automatic Stops.auto (requestFor gs {GameState.control = if decider == S.bob then Map.empty else S.turnControl decider S.bob} (Prompt.ChooseAction (Decider.MkDecider decider) S.bob [Action.Pass, Action.Play land Nothing]))
    Spec.assertEqWith s "alice, for bob" (auto S.alice) Nothing
    Spec.assertEqWith s "bob himself" (auto S.bob) Nothing
    Spec.assertEqWith s "but not alice's own priority there" (Question.Web.automatic Stops.auto (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Play land Nothing]))) (Just (R.Number 0))

  Spec.it s "CR 117.3c the seat's own spell or ability on top of the stack is passed unless it holds priority" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    growth <- S.printingOf s registry "Giant Growth"
    bolt <- S.printingOf s registry "Lightning Bolt"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    sorcerersCard <- S.cardOf s registry "Prodigal Sorcerer"
    ping <- maybe (Spec.assertFailure s "Prodigal Sorcerer has no activated ability") pure (Maybe.listToMaybe (foldMap Face.activatedAbilities (Card.Type.faces sorcerersCard)))
    forest <- S.printingOf s registry "Forest"
    mountain <- S.printingOf s registry "Mountain"
    let (hers, b1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (pinger, b2) = S.addPermanent sorcerer S.alice b1
        (held, b3) = S.addHandCard growth S.alice b2
        board = Foldable.foldl' (\gs (land, pid) -> S.landsFor land pid 3 gs) b3 [(forest, S.alice), (mountain, S.bob)]
        aiming wanted p = case p of
          Prompt.ChooseTargets _ _ _ offer -> fmap (Set.filter wanted . snd) offer
          _ -> S.identityAnswer p
        atPlayer pid = (== Just pid) . Recipient.playerOf
        casting pid printing wanted gs = let (card, ready) = S.addHandCard printing pid gs in S.runPure (aiming wanted) ready (S.cast pid card)
        controllers gs = foldMap (fmap ObjectView.controller . PlayerView.Type.stack) (Request.view (offered gs))
        offered gs = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Cast held (CardName.MkCardName (Text.pack "Giant Growth")) Facing.FaceUp])
        asked setting gs = Question.Web.automatic setting (offered gs)
        holding = Stops.standard {Stops.holds = True}
        passed = Just (R.Number 0)
        creature = casting S.alice bears (const True) board
        bobs = casting S.bob bolt (atPlayer S.alice)
        response = casting S.alice growth ((== Just hers) . Recipient.objectOf) (bobs board)
        ability = S.runPure (aiming (atPlayer S.bob)) board (Activate.activateAbility S.alice pinger ping)
    Spec.assertEqWith s "her Grizzly Bears alone on the stack" (controllers creature) [Just S.alice]
    Spec.assertEqWith s "full, standard, auto, and standard holding" (fmap (\setting -> asked setting creature) [Stops.full, Stops.standard, Stops.auto, holding]) [Nothing, passed, passed, Nothing]
    Spec.assertEqWith s "her ability alone on the stack" (controllers ability) [Just S.alice]
    Spec.assertEqWith s "her ability" (fmap (\setting -> asked setting ability) [Stops.standard, Stops.auto, holding]) [passed, passed, Nothing]
    Spec.assertEqWith s "bob's Bolt over her spell" (controllers (bobs creature)) [Just S.bob, Just S.alice]
    Spec.assertEqWith s "bob's Bolt over her spell asks" (fmap (\setting -> asked setting (bobs creature)) [Stops.standard, Stops.auto]) [Nothing, Nothing]
    Spec.assertEqWith s "her Growth over his Bolt" (controllers response) [Just S.alice, Just S.bob]
    Spec.assertEqWith s "her Growth over his Bolt passes" (asked Stops.standard response) passed
    Spec.assertEqWith s "CR 117.3b his Bolt with her Growth resolved asks" (asked Stops.standard (S.runPure S.identityAnswer response Stack.resolveTop)) Nothing

  Spec.it s "an ability always passed for is passed on every copy of its card, unless it is aimed at the seat" $ do
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    fanatic <- S.printingOf s registry "Mogg Fanatic"
    morphling <- S.printingOf s registry "Morphling"
    pyromancer <- S.printingOf s registry "Prodigal Pyromancer"
    warden <- S.printingOf s registry "Soul Warden"
    bears <- S.printingOf s registry "Grizzly Bears"
    island <- S.printingOf s registry "Island"
    forest <- S.printingOf s registry "Forest"
    bolt <- S.printingOf s registry "Lightning Bolt"
    let abilities name = foldMap Face.activatedAbilities . Card.Type.faces <$> S.cardOf s registry name
        placed gs (printing, pid) = let (oid, next) = S.addPermanent printing pid gs in (next, oid)
        (b1, permanents) = Traversable.mapAccumL placed (Setup.emptyGame S.threePlayers) [(sorcerer, S.bob), (sorcerer, S.carol), (fanatic, S.bob), (fanatic, S.bob), (morphling, S.bob), (warden, S.carol), (bears, S.alice), (sorcerer, S.alice), (pyromancer, S.bob)]
        (held, b2) = S.addHandCard bolt S.alice b1
        board = S.landsFor forest S.bob 2 (S.landsFor island S.bob 3 b2)
        aiming wanted p = case p of
          Prompt.ChooseTargets _ _ _ offer -> fmap (Set.filter wanted . snd) offer
          _ -> S.identityAnswer p
        atPlayer pid = (== Just pid) . Recipient.playerOf
        atObject oid = (== Just oid) . Recipient.objectOf
        activating pid source ability wanted gs = S.runPure (aiming wanted) gs (Activate.activateAbility pid source ability)
        priority decider pid gs = requestFor gs (Prompt.ChooseAction (Decider.MkDecider decider) pid [Action.Pass, Action.Cast held (CardName.MkCardName (Text.pack "Lightning Bolt")) Facing.FaceUp])
        asked = priority S.alice S.alice
        -- Full control asks at every priority but one a seat always passes.
        fresh = Seat.newSeat Wording.unnamed (Just S.alice) Ending.unseen Stops.full
        -- Alice's page, reading the top of the stack's sheet, asked.
        pageAt state request = do
          top <- foldMap PlayerView.Type.stack (Request.view request) List.!? 0
          Just (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.alwaysPassed = Seat.yieldsOf S.alice state, Question.Web.reading = Just (Card.MkReading (ObjectView.object top) [] True Nothing)})
        press label page = Html.labelled (Text.pack "button") (Text.pack label) page >>= \path -> Html.handler (Text.pack "click") path page
        tapped label state request = pageAt state request >>= press label
        kept event state = case event of
          Question.Web.MkYielding seat yields -> Seat.yields seat yields state
          _ -> state
        always label state gs = maybe state (\event -> kept event state) (tapped label state (asked gs))
        yielding = always "Always pass for this" fresh
        passed = Just (R.Number 0)
    pings <- abilities "Prodigal Sorcerer"
    flings <- abilities "Mogg Fanatic"
    shifts <- abilities "Morphling"
    case (permanents, pings, flings, shifts) of
      ([bobs, carols, mogg, moggToo, shifter, _, hers, herOwn, burner], [ping], [fling], untap : fly : _) -> do
        let first = activating S.bob bobs ping (atPlayer S.carol) board
            another = activating S.carol carols ping (atPlayer S.bob)
            state = yielding first
        Spec.assertEqWith s "asked before" (Seat.automatic (asked first) fresh) Nothing
        Spec.assertEqWith s "the same copy" (Seat.automatic (asked first) state) passed
        Spec.assertEqWith s "another copy, another player's" (Seat.automatic (asked (another board)) state) passed
        Spec.assertEqWith s "her own copy" (Seat.automatic (asked (activating S.alice herOwn ping (atObject hers) board)) state) passed
        Spec.assertEqWith s "the same ability of another card" (Seat.automatic (asked (activating S.bob burner ping (atPlayer S.carol) board)) state) Nothing
        Spec.assertEqWith s "aimed at her" (Seat.automatic (asked (activating S.bob bobs ping (atPlayer S.alice) board)) state) Nothing
        Spec.assertEqWith s "aimed at her creature" (Seat.automatic (asked (activating S.bob bobs ping (atObject hers) board)) state) Nothing
        Spec.assertEqWith s "over one aimed at her" (Seat.automatic (asked (another (activating S.bob bobs ping (atPlayer S.alice) board))) state) passed
        Spec.assertEqWith s "under another ability" (Seat.automatic (asked (activating S.bob mogg fling (atPlayer S.carol) first)) state) Nothing
        Spec.assertEqWith s "an empty stack" (Seat.automatic (asked board) state) Nothing
        Spec.assertEqWith s "another seat's priority" (Seat.automatic (priority S.bob S.bob first) state) Nothing
        Spec.assertEqWith s "CR 724.1 aimed at the player she chooses for" (Seat.automatic (priority S.alice S.carol first {GameState.control = S.turnControl S.alice S.carol}) state) Nothing
        let untapping = activating S.bob shifter untap (const True) board
            flying = activating S.bob shifter fly (const True) board
        Spec.assertEqWith s "one of a card's abilities" (Seat.automatic (asked untapping) (yielding untapping)) passed
        Spec.assertEqWith s "not another of them" (Seat.automatic (asked flying) (yielding untapping)) Nothing
        let sacrificed source = activating S.bob source fling (atPlayer S.carol) board
        Spec.assertEqWith s "CR 113.7a a source that left" (Seat.automatic (asked (sacrificed moggToo)) (yielding (sacrificed mogg))) passed
        let (bear, ready) = S.addHandCard bears S.bob board
            spell = S.runPure S.identityAnswer ready (S.cast S.bob bear)
            triggered = S.runPure S.identityAnswer (S.runPure S.identityAnswer spell Stack.resolveTop) Engine.settleForPriority
        Spec.assertEqWith s "a triggered ability" (Seat.automatic (asked triggered) (yielding triggered)) passed
        Spec.assertEqWith s "a spell offers none" (tapped "Always pass for this" fresh (asked spell)) Nothing
        let unnamed request = request {Request.view = fmap (\shown -> shown {PlayerView.Type.stack = fmap (\o -> o {ObjectView.ability = fmap (\a -> a {AbilityView.source = Nothing}) (ObjectView.ability o)}) (PlayerView.Type.stack shown)}) (Request.view request)}
        Spec.assertEqWith s "nor does an ability with no source shown" (tapped "Always pass for this" fresh (unnamed (asked first))) Nothing
        -- Tapped while asked, it passes that priority too; not one aimed at her.
        let stepped gs = fmap (\event -> Question.Web.step Wording.unnamed (asked gs) Set.empty event Text.empty) (tapped "Always pass for this" fresh (asked gs))
        Spec.assertEqWith s "the tap passes" (stepped first) (Just (Question.Web.MkReplied (R.Number 0)))
        Spec.assertEqWith s "but not past one aimed at her" (stepped (activating S.bob bobs ping (atPlayer S.alice) board)) (Just (Question.Web.MkPicking Set.empty))
        -- Cleared from the sheet, or from the list beside the stops, asked or watching.
        Spec.assertEqWith s "cleared from the sheet" (Seat.automatic (asked first) (always "Stop always passing for this" state first)) Nothing
        let screen = Question.Web.blank {Question.Web.alwaysPassed = Seat.yieldsOf S.alice state}
            clearing = "Stop always passing for Prodigal Sorcerer \""
            cleared page = do
              path <- Html.search (Text.isPrefixOf (Text.pack clearing) . Html.spoken) page
              Html.handler (Text.pack "click") path page
        Spec.assertEqWith s "nothing listed" (cleared (Question.Web.view Wording.unnamed (asked board) Question.Web.blank)) Nothing
        Spec.assertEqWith s "listed, asked" (cleared (Question.Web.view Wording.unnamed (asked board) screen)) (Just (Question.Web.MkYielding S.alice Map.empty))
        Spec.assertEqWith s "listed, watching" (Question.Web.watching Wording.unnamed (Just S.alice) [] False (asked board) screen >>= cleared) (Just (Question.Web.MkYielding S.alice Map.empty))
      _ -> Spec.assertFailure s "the cards' abilities changed"

  Spec.it s "the stops menu's switch holds priority or not, asked or watching, and says the settings it leaves" $ do
    let request = requestFor S.threePlayerGame (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        at setting = Question.Web.blank {Question.Web.level = setting}
        views setting = Question.Web.view Wording.unnamed request (at setting) : Maybe.maybeToList (Question.Web.watching Wording.unnamed (Just S.alice) [] False request (at setting))
        switch page = do
          path <- Maybe.maybeToList (Html.labelled (Text.pack "button") (Text.pack "Hold priority after I cast") page)
          Html.MkElement node <- Maybe.maybeToList (Html.at path page)
          pure (fmap Text.unpack (Html.propertyOf (Text.pack "aria-checked") node), Html.propertyOf (Text.pack "data-level") node >>= Stops.readStored, Html.handler (Text.pack "click") path page)
        leaves on setting = (Just on, Just setting, Just (Question.Web.MkLevel setting))
        holding = Stops.standard {Stops.holds = True}
        loose = Stops.full {Stops.holds = False}
    Spec.assertEqWith s "off at standard" (fmap switch (views Stops.standard)) (replicate 2 [leaves "false" holding])
    Spec.assertEqWith s "on once flipped, and back to standard" (fmap switch (views holding)) (replicate 2 [leaves "true" Stops.standard])
    Spec.assertEqWith s "on at full control" (fmap switch (views Stops.full)) (replicate 2 [leaves "true" loose])

  Spec.it s "CR 302.6 a tile says summoning sick where it can matter: its controller's turn, or a {T} ability" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    elves <- S.printingOf s registry "Llanowar Elves"
    let (mine, b1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (theirs, b2) = S.addPermanent bears S.bob b1
        (elf, b3) = S.addPermanent elves S.bob b2
        -- Each new this turn (S.addPermanent settles them).
        view = PlayerView.viewFor (Viewpoint.Seat S.alice) b3 {GameState.objects = fmap (\o -> o {Object.sickness = Sickness.Sick}) (GameState.objects b3)}
        sick oid = maybe False (Text.isInfixOf (Text.pack "badge state sick") . Html.toText . Card.tile Wording.unnamed view (Card.MkCue [] () Nothing Nothing [])) (Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield view))
    Spec.assertEqWith s "the active player" (PlayerView.Type.active view) S.alice
    Spec.assertBool s (sick mine) "on its controller's turn"
    Spec.assertBool s (not (sick theirs)) "not on another's, where it can't attack"
    Spec.assertBool s (sick elf) "but where it can't use {T} abilities"

  Spec.it s "CR 509.1h once blocks are declared, the prompt pairs each attacker with its blockers" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    elves <- S.printingOf s registry "Llanowar Elves"
    sorcerer <- S.printingOf s registry "Prodigal Sorcerer"
    wall <- S.printingOf s registry "Wall of Fortune"
    let (first', b1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (second', b2) = S.addPermanent sorcerer S.alice b1
        (third, b3) = S.addPermanent wall S.alice b2
        (elf, b4) = S.addPermanent elves S.bob b3
        (bear, b5) = S.addPermanent bears S.bob b4
        fought phase =
          b5
            { GameState.turn =
                (GameState.turn b5)
                  { TurnRegisters.phase = phase,
                    TurnRegisters.combat = (TurnRegisters.combat (GameState.turn b5)) {Combat.attackers = Map.fromList (fmap (\o -> (o, AttackTarget.OfPlayer S.bob)) [first', second', third]), Combat.blockers = Map.fromList [(first', Set.singleton elf), (second', Set.singleton bear)]}
                  }
            }
        said seat phase = Html.content (Question.Web.view Wording.unnamed (requestFor (fought phase) (Prompt.ChooseAction (Decider.MkDecider seat) seat [Action.Pass])) Question.Web.blank)
        blocking = Phase.Combat CombatStep.DeclareBlockers
    Spec.assertBool s (Text.isInfixOf (Text.pack "Your Grizzly Bears 2/2 is blocked by Player 2's Llanowar Elves 1/1.") (said S.alice blocking)) "the first pairing"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Your Prodigal Sorcerer 1/1 is blocked by Player 2's Grizzly Bears 2/2.") (said S.alice blocking)) "the second pairing"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Your Wall of Fortune 0/4 is unblocked.") (said S.alice blocking)) "an unblocked attacker"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Player 1's Grizzly Bears 2/2 is blocked by your Llanowar Elves 1/1.") (said S.bob blocking)) "the defender sees it too"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Blocks are declared.") (said S.bob blocking)) "the stop says why it stops"
    Spec.assertBool s (Text.isInfixOf (Text.pack "is blocked by") (said S.alice (Phase.Combat CombatStep.CombatDamage))) "until combat ends"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "is unblocked") (said S.alice (Phase.Combat CombatStep.DeclareAttackers)))) "but not before blocks are declared"

  Spec.it s "a turn begun since the seat last decided is said above the prompt" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        turns = Seq.fromList [Log.MkTurn 1 S.bob, Log.MkTurn 2 S.alice, Log.MkTurn 3 S.bob]
        said fresh' = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.logged = turns, Question.Web.fresh = fresh'})
    Spec.assertBool s (Text.isInfixOf (Text.pack "Turn 3 began. It's Player 2's turn.") (said 2)) "the newest turn begun"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "Turn 2 began.") (said 2))) "only the newest"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "began.") (said 0))) "none since"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "began.") (said 3))) "nor before the seat ever decided"

  Spec.it s "a seat a bot took over since the seat last decided is said above the prompt and while others decide, by the seat's name, and kept in the log" $ do
    let request = requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        called = Naming.MkNaming (Map.singleton S.bob (Text.pack "Maya"))
        line = Text.pack "A bot now plays Maya's seat."
        screen fresh' = Question.Web.blank {Question.Web.logged = Seq.fromList [Log.MkTurn 1 S.bob, Log.MkChanged (Change.sentence called (Change.MkBotSeated S.bob))], Question.Web.fresh = fresh'}
        times shown = Text.count line (Html.content shown)
        asked = times . Question.Web.view called request . screen
        -- The recent log and the whole one say it besides.
        inLog = asked 0
    Spec.assertBool s (inLog > 0) "in the log"
    Spec.assertEqWith s "asked" (asked 1) (inLog + 1)
    Spec.assertEqWith s "watching" (fmap times (Question.Web.watching called (Just S.alice) [S.bob] False request (screen 1))) (Just (inLog + 1))

  Spec.it s "CR 103.1 full control asks who of three seats takes the first turn, each seat a button" $ do
    let asked = bare (Text.pack "ChooseStarter") starters
        page = Question.Web.view Wording.unnamed asked Question.Web.blank {Question.Web.level = Stops.full}
        tapped label = Html.labelled (Text.pack "button") (Text.pack label) page >>= \path -> Html.handler (Text.pack "click") path page
    Spec.assertEqWith s "asked" (Question.Web.automatic Stops.full asked) Nothing
    Spec.assertBool s (not (Question.Web.answersTyped Wording.unnamed asked)) "a form of its own"
    Spec.assertEqWith s "you" (tapped "You") (Just (Question.Web.MkAnswer (R.Text (Text.pack "0"))))
    Spec.assertEqWith s "another seat" (tapped "Player 3") (Just (Question.Web.MkAnswer (R.Text (Text.pack "2"))))

  Spec.it s "full control asks a lone pass and who plays first; auto passes an empty stack outside the seat's main phases" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, gs0) = S.addObjectIn Zone.Hand mountain S.alice (Setup.emptyGame S.bothPlayers)
        at phase = gs0 {GameState.turn = (GameState.turn gs0) {TurnRegisters.phase = phase}}
        offering phase = requestFor (at phase) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Play land Nothing])
        lonePass = requestFor gs0 (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
    Spec.assertEqWith s "full: a lone pass" (Question.Web.automatic Stops.full lonePass) Nothing
    Spec.assertEqWith s "full: play first" (Question.Web.automatic Stops.full (bare (Text.pack "PlayOrDraw") (R.Array [R.Text (Text.pack "Play"), R.Text (Text.pack "Draw")]))) Nothing
    Spec.assertEqWith s "auto: upkeep" (Question.Web.automatic Stops.auto (offering (Phase.Beginning BeginningStep.Upkeep))) (Just (R.Number 0))
    Spec.assertEqWith s "auto: main phase" (Question.Web.automatic Stops.auto (offering Phase.PrecombatMain)) Nothing
    Spec.assertEqWith s "standard: upkeep" (Question.Web.automatic Stops.standard (offering (Phase.Beginning BeginningStep.Upkeep))) Nothing
    Spec.assertEqWith s "a covered cost is paid" (Question.Web.paying Nothing (bare (Text.pack "ChooseExtraManaSource") R.Null)) (Just R.Null)
    Spec.assertEqWith s "named" (Stops.readStored (Text.pack "auto")) (Just Stops.auto)

  Spec.it s "CR 733.2b the seat passes until the step, turn or stack it asked for, and is asked anything else" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, gs0) = S.addObjectIn Zone.Hand mountain S.alice (Setup.emptyGame S.bothPlayers)
        on active turn phase gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.activePlayer = active, TurnRegisters.turnNumber = turn, TurnRegisters.phase = phase}}
        withStack gs = let (spell, gs') = S.addObjectIn Zone.Stack mountain S.bob gs in gs' {GameState.turn = (GameState.turn gs') {TurnRegisters.stack = [spell]}}
        priority gs = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Play land Nothing])
        upkeep = Phase.Beginning BeginningStep.Upkeep
        endStep = Phase.Ending EndingStep.EndStep
        theirs = on S.bob 2 upkeep gs0
        view = Question.Web.view Wording.unnamed (priority theirs) Question.Web.blank
        tap label = Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
        toEnd = Question.Web.MkStep 2 endStep
        passes stop gs = Question.Web.passesFor stop (priority gs)
    Spec.assertEqWith s "their end step" (tap "Pass to their end step") (Just (Question.Web.MkSkip toEnd))
    Spec.assertEqWith s "their combat" (tap "Pass to their combat") (Just (Question.Web.MkSkip (Question.Web.MkStep 2 (Phase.Combat CombatStep.BeginningOfCombat))))
    Spec.assertEqWith s "the stack" (tap "Pass until a spell or ability") (Just (Question.Web.MkSkip Question.Web.MkStacked))
    Spec.assertEqWith s "tapping passes now" (Question.Web.step Wording.unnamed (priority theirs) Set.empty (Question.Web.MkSkip toEnd) Text.empty) (Question.Web.MkReplied (R.Number 0))
    Spec.assertBool s (Maybe.isNothing (Html.labelled (Text.pack "button") (Text.pack "Pass to their combat") (Question.Web.view Wording.unnamed (priority (on S.alice 2 upkeep gs0)) Question.Web.blank))) "the seat's own combat starts with its declaration"
    Spec.assertEqWith s "short of the step" (passes toEnd theirs) (Just (R.Number 0), Just toEnd)
    Spec.assertEqWith s "the step reached" (passes toEnd (on S.bob 2 endStep gs0)) (Nothing, Nothing)
    Spec.assertEqWith s "the turn over" (passes toEnd (on S.alice 3 upkeep gs0)) (Nothing, Nothing)
    Spec.assertEqWith s "something on the stack" (passes toEnd (withStack theirs)) (Nothing, Nothing)
    Spec.assertEqWith s "a question but priority" (Question.Web.passesFor toEnd (requestFor theirs (Prompt.DeclareBlockers (Decider.MkDecider S.alice) S.alice [] []))) (Nothing, Nothing)
    Spec.assertEqWith s "the concession before each priority" (Question.Web.passesFor toEnd (requestFor theirs (Prompt.Concede S.alice))) (Nothing, Just toEnd)
    Spec.assertEqWith s "the stack's stop past a concession" (Question.Web.passesFor Question.Web.MkStacked (requestFor theirs (Prompt.Concede S.alice))) (Nothing, Just Question.Web.MkStacked)
    Spec.assertEqWith s "the stack's stop crosses turns" (passes Question.Web.MkStacked (on S.alice 3 Phase.PrecombatMain gs0)) (Just (R.Number 0), Just Question.Web.MkStacked)
    Spec.assertEqWith s "and ends at the stack" (passes Question.Web.MkStacked (withStack theirs)) (Nothing, Nothing)
    Spec.assertEqWith s "the turn's end keeps through a response" (passes (Question.Web.MkTurns (Question.Web.MkThisTurn 2)) (withStack theirs)) (Nothing, Just (Question.Web.MkTurns (Question.Web.MkThisTurn 2)))
    Spec.assertBool s (not (Foldable.null (foldMap PlayerView.Type.stack (Request.view (priority (withStack theirs)))))) "the stack shows"
    Spec.assertEqWith s "and declares no attackers" (Question.Web.passesFor (Question.Web.MkTurns (Question.Web.MkThisTurn 1)) (asking (Text.pack "DeclareAttackers") R.Null)) (Just (R.Array []), Just (Question.Web.MkTurns (Question.Web.MkThisTurn 1)))

  Spec.it s "among three seats, pass to my turn passes through every other player's turn and stops at the seat's own; end turn stops at the next" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, gs0) = S.addObjectIn Zone.Hand mountain S.alice (Setup.emptyGame S.threePlayers)
        on active turn gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.activePlayer = active, TurnRegisters.turnNumber = turn, TurnRegisters.phase = Phase.Beginning BeginningStep.Upkeep}}
        withStack gs = let (spell, gs') = S.addObjectIn Zone.Stack mountain S.bob gs in gs' {GameState.turn = (GameState.turn gs') {TurnRegisters.stack = [spell]}}
        priority gs = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass, Action.Play land Nothing])
        tap label gs = let page = Question.Web.view Wording.unnamed (priority gs) Question.Web.blank in Html.labelled (Text.pack "button") (Text.pack label) page >>= \path -> Html.handler (Text.pack "click") path page
        passes stop gs = Question.Web.passesFor stop (priority gs)
        toMine = Question.Web.MkTurns Question.Web.MkOwnTurn
        toEnd = Question.Web.MkTurns (Question.Web.MkThisTurn 4)
    Spec.assertEqWith s "pass to my turn" (tap "Pass to my turn" (on S.bob 2 gs0)) (Just (Question.Web.MkSkip toMine))
    Spec.assertEqWith s "through bob's turn" (passes toMine (on S.bob 2 gs0)) (Just (R.Number 0), Just toMine)
    Spec.assertEqWith s "through carol's turn" (passes toMine (on S.carol 3 gs0)) (Just (R.Number 0), Just toMine)
    Spec.assertEqWith s "keeping through a response" (passes toMine (withStack (on S.carol 3 gs0))) (Nothing, Just toMine)
    Spec.assertEqWith s "a question but priority" (Question.Web.passesFor toMine (requestFor (on S.carol 3 gs0) (Prompt.DeclareBlockers (Decider.MkDecider S.alice) S.alice [] []))) (Nothing, Just toMine)
    Spec.assertEqWith s "to the seat's own" (passes toMine (on S.alice 4 gs0)) (Nothing, Nothing)
    Spec.assertEqWith s "end turn" (tap "End turn" (on S.alice 4 gs0)) (Just (Question.Web.MkSkip toEnd))
    Spec.assertEqWith s "through the seat's own turn" (passes toEnd (on S.alice 4 gs0)) (Just (R.Number 0), Just toEnd)
    Spec.assertEqWith s "to the next player's" (passes toEnd (on S.bob 5 gs0)) (Nothing, Nothing)

  Spec.it s "a payment shows each source with what it makes, and a tap answers with that source" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, gs) = S.addPermanent mountain S.alice (Setup.emptyGame S.bothPlayers)
        source = R.Object [(Text.pack "source", PromptOffer.object Protocol.namer land), (Text.pack "makes", R.Array [R.Array [Either.fromRight R.Null (Codec.Reply.fromValue (Codec.encode Codec.ManaType.codec (ManaType.Colored Color.Red)))]])]
        shown = requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])
        request = shown {Request.question = Question.MkQuestion S.alice (Text.pack "ChooseManaSource") (R.Object [(Text.pack "sources", R.Array [source])]) Nothing Nothing}
        page = Question.Web.view Wording.unnamed request Question.Web.blank
    Spec.assertBool s (Text.isInfixOf (Text.pack "<h2>Choose a source.</h2>") (Html.toText page)) "heading"
    Spec.assertEqWith s "tap" (fmap (\event -> Question.Web.step Wording.unnamed request Set.empty event Text.empty) (Html.labelled (Text.pack "button") (Text.pack "Your Mountain (makes )") page >>= \path -> Html.handler (Text.pack "click") path page)) (Just (Question.Web.MkReplied (PromptOffer.object Protocol.namer land)))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Your Mountain (makes <span class=\"ms\" title=\"{R}\"") (Html.toText page)) "what it makes, drawn"
    Spec.assertEqWith s "what it makes, read aloud" (fmap Html.spoken (filter ((== Text.pack "Your Mountain (makes )") . Html.content) (Html.elements (Text.pack "button") page))) [Text.pack "Your Mountain (makes red)"]
    -- The Mountain's tile on the battlefield pays too.
    Spec.assertEqWith s "tile" (Html.search isCard page >>= \path -> Html.handler (Text.pack "click") path page) (Just (Question.Web.MkAnswer (PromptOffer.object Protocol.namer land)))

  Spec.it s "CR 734.1 a cast's own mana payment offers Cancel in place of Stop paying" $ do
    shock <- S.printingOf s registry "Shock"
    mountain <- S.printingOf s registry "Mountain"
    let (land, g1) = S.addPermanent mountain S.alice (Setup.emptyGame S.bothPlayers)
        (card, g2) = S.addHandCard shock S.alice g1
        announcing = g2 {GameState.scratch = (GameState.scratch g2) {Scratch.keptFaceDown = Just Map.empty}}
        prompt = Prompt.ChooseManaSource (Decider.MkDecider S.alice) S.alice (ManaCost.MkManaCost [ManaSymbol.OfType (ManaType.Colored Color.Red)]) (land :| [])
        clicked label request = let view = Question.Web.view Wording.unnamed request Question.Web.blank in Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
        withdrawing = requestFor announcing (prompt (Just card))
        nested = requestFor announcing (prompt Nothing)
    Spec.assertEqWith s "Cancel stops paying" (clicked "Cancel" withdrawing) (Just (Question.Web.MkAnswer R.Null))
    Spec.assertEqWith s "and is the only way to" (clicked "Stop paying" withdrawing) Nothing
    Spec.assertEqWith s "elsewhere it is Stop paying" (clicked "Stop paying" nested) (Just (Question.Web.MkAnswer R.Null))
    Spec.assertEqWith s "with no Cancel" (clicked "Cancel" nested) Nothing

  -- CR 702.52a: one question for a draw, each card with how many it mills.
  Spec.it s "a draw that may be a dredge offers Draw and each card with its number, alike cards sharing a button" $ do
    imp <- S.printingOf s registry "Stinkweed Imp"
    troll <- S.printingOf s registry "Golgari Grave-Troll"
    let (one, g1) = S.addGraveyardCard imp S.alice (Setup.emptyGame S.bothPlayers)
        (two, g2) = S.addGraveyardCard imp S.alice g1
        (big, gs) = S.addGraveyardCard troll S.alice g2
        view = Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseDredge (Decider.MkDecider S.alice) S.alice ((one, 5) :| [(two, 5), (big, 6)]))) Question.Web.blank
        clicked label = Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
        dredged card n = Just (Question.Web.MkAnswer (R.Array [PromptOffer.object Protocol.namer card, R.Number n]))
        entry card n = fmap (\effect -> ReplacementEntry.MkReplacementEntry card effect Nothing) (Engine.Keyword.graveyardReplacementsOf (Set.singleton (Keyword.Dredge n)))
        choosing = Html.toText (Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseReplacement (Decider.MkDecider S.alice) S.alice (entry one 5 <> entry big 6))) Question.Web.blank)
    Spec.assertEqWith s "the two Imps are one button, for the first" (clicked "Dredge Stinkweed Imp (mill 5) \x00d7\&2") (dredged one 5)
    Spec.assertEqWith s "the Troll with its own number" (clicked "Dredge Golgari Grave-Troll (mill 6)") (dredged big 6)
    Spec.assertEqWith s "Draw is none of them" (clicked "Draw") (Just (Question.Web.MkAnswer R.Null))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Draw a card, or dredge instead?") (Html.toText view)) "the question"
    Spec.assertBool s (Text.isInfixOf (Text.pack "Golgari Grave-Troll: Dredge 6") choosing) "CR 616.1 beside another replacement, the number too"

  Spec.it s "a payment one tap of its one source pays offers no Pay automatically, which would be the same tap" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (one, g1) = S.addPermanent mountain S.alice (Setup.emptyGame S.bothPlayers)
        (two, gs) = S.addPermanent mountain S.alice g1
        red = ManaSymbol.OfType (ManaType.Colored Color.Red)
        paying symbols sources = Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseManaSource (Decider.MkDecider S.alice) S.alice (ManaCost.MkManaCost symbols) sources Nothing)) Question.Web.blank
        offersAuto = Maybe.isJust . Html.labelled (Text.pack "button") (Text.pack "Pay automatically")
    Spec.assertBool s (not (offersAuto (paying [red] (one :| [])))) "one source"
    Spec.assertBool s (offersAuto (paying [red] (one :| [two]))) "two sources"
    -- Two Mountains are offered as one where nothing tells them apart.
    Spec.assertBool s (offersAuto (paying [red, red] (one :| []))) "one source offered for two taps"
    Spec.assertBool s (offersAuto (paying [ManaSymbol.Generic 1, red] (one :| []))) "and for generic"

  Spec.it s "CR 605.3b paying automatically chooses the mana of an any-color source it tapped" $ do
    brass <- S.printingOf s registry "City of Brass"
    forest <- S.printingOf s registry "Forest"
    let (city, g1) = S.addPermanent brass S.alice (Setup.emptyGame S.bothPlayers)
        (land, gs) = S.addPermanent forest S.alice g1
        colors = [Color.White, Color.Blue, Color.Black, Color.Red, Color.Green]
        owingFrom sources symbols = requestFor gs (Prompt.ChooseManaSource (Decider.MkDecider S.alice) S.alice (ManaCost.MkManaCost symbols) sources Nothing)
        owing = owingFrom (city :| [land])
        unit color = Either.fromRight R.Null (Codec.Reply.fromValue (Codec.encode Codec.ManaType.codec (ManaType.Colored color)))
        yielding source = (owing []) {Request.question = Question.MkQuestion S.alice (Text.pack "ChooseManaYield") (R.Object [(Text.pack "source", PromptOffer.object Protocol.namer source), (Text.pack "yields", R.Array (fmap (\c -> R.Array [unit c]) colors))]) Nothing Nothing}
        blue = owing [ManaSymbol.OfType (ManaType.Colored Color.Blue)]
    Spec.assertEqWith s "auto taps the city for blue" (Question.Web.paying Nothing blue) (Just (PromptOffer.object Protocol.namer city))
    Spec.assertEqWith s "and makes blue" (Question.Web.paying (Just blue) (yielding city)) (Just (R.Number 1))
    Spec.assertEqWith s "the color still owed" (Question.Web.paying (Just (owing [ManaSymbol.OfType (ManaType.Colored Color.Red)])) (yielding city)) (Just (R.Number 3))
    Spec.assertEqWith s "any color for generic" (Question.Web.paying (Just (owingFrom (city :| []) [ManaSymbol.Generic 1])) (yielding city)) (Just (R.Number 0))
    Spec.assertEqWith s "not another source's" (Question.Web.paying (Just (owing [ManaSymbol.OfType (ManaType.Colored Color.Green)])) (yielding city)) Nothing
    Spec.assertEqWith s "nor one auto did not tap" (Question.Web.paying Nothing (yielding city)) Nothing

  Spec.it s "paying automatically taps the source that gives up least: a noncreature, a land, no other abilities" $ do
    -- Each pair lists the source auto should pass over first, so offer order
    -- alone would tap it.
    let tapsLast names symbols = do
          printings <- traverse (S.printingOf s registry) names
          let (ids, gs) = Foldable.foldl' (\(acc, g) p -> let (o, g') = S.addPermanent p S.alice g in (acc <> [o], g')) ([], Setup.emptyGame S.bothPlayers) printings
              asked = fmap (\sources -> requestFor gs (Prompt.ChooseManaSource (Decider.MkDecider S.alice) S.alice (ManaCost.MkManaCost symbols) sources Nothing)) (NonEmpty.nonEmpty ids)
          pure ((asked >>= Question.Web.paying Nothing) == fmap (PromptOffer.object Protocol.namer . NonEmpty.last) (NonEmpty.nonEmpty ids))
        green = [ManaSymbol.OfType (ManaType.Colored Color.Green)]
        generic = [ManaSymbol.Generic 1]
    elves <- tapsLast ["Llanowar Elves", "Forest"] green
    Spec.assertBool s elves "the Forest over Llanowar Elves"
    forElves <- tapsLast ["Llanowar Elves", "Forest"] generic
    Spec.assertBool s forElves "and for generic"
    arbor <- tapsLast ["Dryad Arbor", "Forest"] green
    Spec.assertBool s arbor "the Forest over Dryad Arbor, a land creature"
    ring <- tapsLast ["Sol Ring", "Wastes"] generic
    Spec.assertBool s ring "Wastes over Sol Ring"
    vault <- tapsLast ["Mutavault", "Wastes"] generic
    Spec.assertBool s vault "Wastes over Mutavault, which can become a creature"

  Spec.it s "CR 601.2c paying automatically leaves the land Overgrowth targets untapped" $ do
    forest <- S.printingOf s registry "Forest"
    overgrowth <- S.printingOf s registry "Overgrowth"
    let (aimed, g0) = S.addPermanent forest S.alice (Setup.emptyGame S.bothPlayers)
        (others, g1) = Foldable.foldl' (\(acc, g) _ -> let (o, g') = S.addPermanent forest S.alice g in (acc <> [o], g')) ([], g0) [1 :: Int .. 3]
        (board, card) = S.handOne overgrowth g1
        answer :: Asked.Asked GameState.GameState r -> r
        answer question = case Asked.prompt question of
          Prompt.ChooseTargets _ _ _ offer -> S.preferring ((==) (Just aimed) . Recipient.objectOf) offer
          prompt@(Prompt.ChooseManaSource _ _ _ candidates _) ->
            let auto = Question.Web.paying Nothing (requestFor (Asked.game question) prompt)
             in Just (Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find ((== auto) . Just . PromptOffer.object Protocol.namer) (NonEmpty.toList candidates)))
          prompt -> S.identityAnswer prompt
        paid = snd (Engine.runGameAskedPure answer board (S.cast S.alice card))
        tapped oid = fmap Object.tapped (Game.lookupObject oid paid) == Just TapState.Tapped
    Spec.assertBool s (Foldable.all tapped others) "auto taps the three other Forests"
    Spec.assertBool s (not (tapped aimed)) "and not the Forest Overgrowth will enchant"

  Spec.it s "CR 601.2g-h paying automatically leaves War Room untapped for its own {T}" $ do
    room <- S.printingOf s registry "War Room"
    tundra <- S.printingOf s registry "Tundra"
    traxos <- S.printingOf s registry "Traxos, Scourge Eternal"
    mountain <- S.printingOf s registry "Mountain"
    -- Each Tundra makes two types and War Room one, so the sort alone would
    -- tap War Room first; a colorless commander makes its life payment 0.
    let (source, g0) = S.addPermanent room S.alice (Setup.emptyGame S.bothPlayers)
        (duals, g1) = Foldable.foldl' (\(acc, g) _ -> let (o, g') = S.addPermanent tundra S.alice g in (acc <> [o], g')) ([], g0) [1 :: Int .. 3]
        (commander, g2) = S.addObjectIn Zone.Command traxos S.alice g1
        (_, board) = S.addLibraryCard mountain S.alice (S.designateCommander commander g2)
        answer :: Asked.Asked GameState.GameState r -> r
        answer question = case Asked.prompt question of
          prompt@(Prompt.ChooseManaSource _ _ _ candidates _) ->
            let auto = Question.Web.paying Nothing (requestFor (Asked.game question) prompt)
             in Just (Maybe.fromMaybe (NonEmpty.head candidates) (Foldable.find ((== auto) . Just . PromptOffer.object Protocol.namer) (NonEmpty.toList candidates)))
          prompt -> S.identityAnswer prompt
        draw = drop 1 (Face.activatedAbilities (S.combinedFace room))
        resolved = case draw of
          ability : _ -> Just (snd (Engine.runGameAskedPure answer board (do Activate.activateAbility S.alice source ability; Stack.resolveTop)))
          [] -> Nothing
        tapped gs oid = fmap Object.tapped (Game.lookupObject oid gs) == Just TapState.Tapped
    Spec.assertEqWith s "War Room pays its {T}, drawing a card" (fmap (Foldable.length . Game.cardsIn Zone.Hand S.alice) resolved) (Just 1)
    Spec.assertBool s (fmap (\gs -> Foldable.all (tapped gs) duals) resolved == Just True) "auto tapped the three Tundras for {3}"

  Spec.it s "CR 601.2b paying automatically announces Sunken Ruins' hybrid half itself, sparing the mana its spell needs" $ do
    ruins <- S.printingOf s registry "Sunken Ruins"
    swamp <- S.printingOf s registry "Swamp"
    djinn <- S.printingOf s registry "Tempest Djinn"
    let (filterLand, g0) = S.addPermanent ruins S.alice (Setup.emptyGame S.bothPlayers)
        (land, g1) = S.addPermanent swamp S.alice g0
        blue = ManaType.Colored Color.Blue
        black = ManaType.Colored Color.Black
        cast board pool =
          let (gs, card) = S.handOne djinn (Mana.setPool S.alice (Mana.Type.MkMana (fmap ManaSourceSpec.plainOf pool)) board)
              ((_, paid), (_, asked)) = State.runState (Engine.runGameAsked autoHotseat gs (S.cast S.alice card)) (Nothing, [])
           in (asked, Foldable.length (TurnRegisters.stack (GameState.turn paid)) == 1 && Maybe.isNothing (Game.lookupObject card paid), fmap Object.tapped . flip Game.lookupObject paid)
        -- {U} floats and the Swamp makes {B}: {U} is the Djinn's, so {B}.
        (fromSwamp, castFromSwamp, tappedFromSwamp) = cast g1 [blue]
        -- {U}{B} float: {U} is the Djinn's and {B} spare.
        (fromPool, castFromPool, tappedFromPool) = cast g0 [blue, black]
    Spec.assertEqWith s "nothing asked with a Swamp" fromSwamp []
    Spec.assertBool s castFromSwamp "the Djinn cast with a Swamp"
    Spec.assertEqWith s "the Swamp paid the filter" (fmap tappedFromSwamp [filterLand, land]) [Just TapState.Tapped, Just TapState.Tapped]
    Spec.assertEqWith s "nothing asked from the pool" fromPool []
    Spec.assertBool s castFromPool "the Djinn cast from the pool"
    Spec.assertEqWith s "the filter tapped" (tappedFromPool filterLand) (Just TapState.Tapped)

  Spec.it s "CR 605.1b paying automatically chooses the color of Verdant Haven's extra mana, one the cost still owes" $ do
    forest <- S.printingOf s registry "Forest"
    haven <- S.printingOf s registry "Verdant Haven"
    oracle <- S.printingOf s registry "Coiling Oracle"
    bears <- S.printingOf s registry "Grizzly Bears"
    let (land, g0) = S.addPermanent forest S.alice (Setup.emptyGame S.bothPlayers)
        (aura, g1) = S.addPermanent haven S.alice g0
        board = S.attachTo aura (Recipient.ToObject land) g1
        cast printing =
          let (gs, card) = S.handOne printing board
              ((_, paid), (_, asked)) = State.runState (Engine.runGameAsked autoHotseat gs (S.cast S.alice card)) (Nothing, [])
           in (asked, Foldable.length (TurnRegisters.stack (GameState.turn paid)) == 1 && Maybe.isNothing (Game.lookupObject card paid))
        -- {G}{U}: the Forest makes {G}, so the extra mana is {U}.
        (oracleAsked, oracleCast) = cast oracle
        -- {1}{G}: no color is owed, so any one pays the {1}.
        (bearsAsked, bearsCast) = cast bears
    Spec.assertEqWith s "nothing asked for Coiling Oracle" oracleAsked []
    Spec.assertBool s oracleCast "Coiling Oracle cast"
    Spec.assertEqWith s "nothing asked for Grizzly Bears" bearsAsked []
    Spec.assertBool s bearsCast "Grizzly Bears cast"

  Spec.it s "CR 601.2b paying automatically announces a monocolored hybrid or Phyrexian symbol's mana route, paying life only where no mana route is left" $ do
    mountain <- S.printingOf s registry "Mountain"
    plains <- S.printingOf s registry "Plains"
    bears <- S.printingOf s registry "Grizzly Bears"
    javelin <- S.printingOf s registry "Flame Javelin"
    aggression <- S.printingOf s registry "Act of Aggression"
    let -- Alice's lands, beside a creature of Bob's for Act of Aggression.
        lands = Foldable.foldl' (\(acc, g) p -> let (o, g') = S.addPermanent p S.alice g in (acc <> [o], g')) ([], snd (S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)))
        -- What the seat is asked casting the card, whether it is cast, which
        -- lands tapped, and Alice's life.
        cast card names =
          let (ids, board) = lands names
              (gs, oid) = S.handOne card board
              ((_, paid), (_, asked)) = State.runState (Engine.runGameAsked autoHotseat gs (S.cast S.alice oid)) (Nothing, [])
           in (filter (Text.isPrefixOf (Text.pack "Announce")) asked, Maybe.isNothing (Game.lookupObject oid paid), fmap (\x -> fmap Object.tapped (Game.lookupObject x paid)) ids, S.lifeOf S.alice paid)
        tapped = Just TapState.Tapped
        untapped = Just TapState.Untapped
    -- {2/R}{2/R}{2/R}: either route pays each symbol, and {R} is the cheaper.
    let (javelinAsked, javelinCast, javelinTapped, _) = cast javelin (replicate 3 mountain <> replicate 3 plains)
    Spec.assertEqWith s "nothing announced asked for Flame Javelin" javelinAsked []
    Spec.assertBool s javelinCast "Flame Javelin cast"
    Spec.assertEqWith s "the Mountains paid {R}{R}{R}" javelinTapped (replicate 3 tapped <> replicate 3 untapped)
    -- {3}{R/P}{R/P} from five Mountains: mana for both.
    let (fiveAsked, fiveCast, fiveTapped, fiveLife) = cast aggression (replicate 5 mountain)
    Spec.assertEqWith s "nothing announced asked for Act of Aggression" fiveAsked []
    Spec.assertBool s fiveCast "Act of Aggression cast"
    Spec.assertEqWith s "five Mountains paid it" fiveTapped (replicate 5 tapped)
    Spec.assertEqWith s "and no life" fiveLife (Just 20)
    -- From four, the first symbol's mana leaves only life for the second.
    let (fourAsked, fourCast, _, fourLife) = cast aggression (replicate 4 mountain)
    Spec.assertEqWith s "nothing asked from four" fourAsked []
    Spec.assertBool s fourCast "cast from four"
    Spec.assertEqWith s "2 life for the one symbol" fourLife (Just 18)

  Spec.it s "CR 601.2g a payment's heading names what the pool leaves owed once some is paid" $ do
    mountain <- S.printingOf s registry "Mountain"
    let (land, g0) = S.addPermanent mountain S.alice (Setup.emptyGame S.bothPlayers)
        heading pool symbols =
          let gs = Mana.setPool S.alice (Mana.Type.MkMana (fmap ManaSourceSpec.plainOf pool)) g0
              page = Question.Web.view Wording.unnamed (requestFor gs (Prompt.ChooseManaSource (Decider.MkDecider S.alice) S.alice (ManaCost.MkManaCost symbols) (land :| []) Nothing)) Question.Web.blank
           in foldMap Html.spoken (Html.elements (Text.pack "h2") page)
        red = ManaType.Colored Color.Red
    Spec.assertEqWith s "Sol Ring paid two of four" (heading [ManaType.Colorless, ManaType.Colorless] [ManaSymbol.Generic 4]) (Text.pack "Paying 4 generic (need 2 generic). Choose a source.")
    Spec.assertBool s (Text.isInfixOf (Text.pack " (need red). ") (heading [ManaType.Colorless] [ManaSymbol.Generic 1, ManaSymbol.OfType red])) "a color still owed"
    Spec.assertEqWith s "nothing paid yet" (heading [] [ManaSymbol.Generic 4]) (Text.pack "Paying 4 generic. Choose a source.")

  Spec.it s "a bottom pick toggles cards and answers with exactly the count picked" $ do
    let request = asking (Text.pack "Bottom") (R.Object [(Text.pack "from", R.Array [R.Text (Text.pack "$1"), R.Text (Text.pack "$2")]), (Text.pack "count", R.Number 1)])
        after = picking request
    Spec.assertEqWith s "too few" (Question.Web.step Wording.unnamed request Set.empty Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Pick 1 first."))
    Spec.assertEqWith s "picked" (Question.Web.step Wording.unnamed request (after [Question.Web.MkToggle 0 1]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Text (Text.pack "$2")]))
    Spec.assertEqWith s "unpicked" (after [Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 1]) Set.empty
    -- Too many is refused as such, and a range by the bound missed.
    Spec.assertEqWith s "too many" (Question.Web.step Wording.unnamed request (after [Question.Web.MkToggle 0 0, Question.Web.MkToggle 0 1]) Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Pick only 1."))
    let ranged = asking (Text.pack "ChooseFew") (R.Object [(Text.pack "among", R.Array [R.Text (Text.pack "$1"), R.Text (Text.pack "$2"), R.Text (Text.pack "$3")]), (Text.pack "least", R.Number 1), (Text.pack "most", R.Number 2)])
        submitted toggles = Question.Web.step Wording.unnamed ranged (picking ranged toggles) Question.Web.MkSubmit Text.empty
    Spec.assertEqWith s "too few of a range" (submitted []) (Question.Web.MkRefused (Text.pack "Pick at least 1 first."))
    Spec.assertEqWith s "too many of a range" (submitted (fmap (Question.Web.MkToggle 0) [0, 1, 2])) (Question.Web.MkRefused (Text.pack "Pick at most 2."))

  Spec.it s "CR 508.1a attackers are any of those offered, none included" $ do
    let request = asking (Text.pack "DeclareAttackers") (R.Object [(Text.pack "attackers", R.Array [R.Text (Text.pack "$1"), R.Text (Text.pack "$2")])])
    Spec.assertEqWith s "none" (Question.Web.step Wording.unnamed request Set.empty Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array []))
    Spec.assertEqWith s "both" (Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 0]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Text (Text.pack "$1"), R.Text (Text.pack "$2")]))

  Spec.it s "CR 509.1a blocks pair each blocker picked for with the attackers it blocks" $ do
    let request = asking (Text.pack "DeclareBlockers") (R.Object [(Text.pack "blockers", R.Array [R.Array [R.Text (Text.pack "$3"), R.Array [R.Text (Text.pack "$1")]], R.Array [R.Text (Text.pack "$4"), R.Array [R.Text (Text.pack "$1")]]]), (Text.pack "attackers", R.Array [R.Text (Text.pack "$1")])])
    Spec.assertEqWith s "one block" (Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 1 0]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Array [R.Text (Text.pack "$4"), R.Array [R.Text (Text.pack "$1")]]]))
    -- On the table, a blocker's tile is tapped first, then the attacker's.
    Spec.assertEqWith s "table" (Question.Web.blocks request) (Just ([(ObjectId.MkObjectId 3, [ObjectId.MkObjectId 1]), (ObjectId.MkObjectId 4, [ObjectId.MkObjectId 1])], [ObjectId.MkObjectId 1]))
    Spec.assertEqWith s "focus keeps picks" (Question.Web.step Wording.unnamed request (Set.singleton (1, 0)) (Question.Web.MkFocus 0) Text.empty) (Question.Web.MkPicking (Set.singleton (1, 0)))

  Spec.it s "CR 509.1b a blocker is offered only the attackers it may block, on the table too" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (flier, gs1) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
        (walker, gs2) = S.addPermanent bears S.bob gs1
        (grounded, gs3) = S.addPermanent bears S.alice gs2
        (reacher, gs) = S.addPermanent bears S.alice gs3
        ref oid = R.Text (Text.pack ("$" <> show (ObjectId.unwrap oid)))
        request = asking (Text.pack "DeclareBlockers") (R.Object [(Text.pack "blockers", R.Array [R.Array [ref grounded, R.Array [ref walker]], R.Array [ref reacher, R.Array [ref flier, ref walker]]]), (Text.pack "attackers", R.Array [ref flier, ref walker])])
        marksOn focused oid = fmap (Card.marks . Board.object (Question.Web.cues Wording.unnamed request Set.empty focused)) (Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)))
    Spec.assertEqWith s "each blocker's own attackers" (fmap (fmap (fmap fst . Question.Web.options) . Question.Web.groups) (Question.Web.picker Wording.unnamed request)) (Just [[ref walker], [ref flier, ref walker]])
    Spec.assertEqWith s "the walker's block" (Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 0 0]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Array [ref grounded, R.Array [ref walker]]]))
    Spec.assertEqWith s "the flier, not choosable for the grounded blocker" (marksOn (Just 0) flier) (Just ["attacking", "reads"])
    Spec.assertEqWith s "the walker, choosable for it" (marksOn (Just 0) walker) (Just ["attacking", "choosable"])
    Spec.assertEqWith s "the flier, choosable for the other" (marksOn (Just 1) flier) (Just ["attacking", "choosable"])

  Spec.it s "CR 509.1a alike blockers and attackers each take one tap, another blocker's pairing shown" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let (first, gs1) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
        (second, gs2) = S.addPermanent bears S.bob gs1
        (one, gs3) = S.addPermanent bears S.alice gs2
        (other, gs) = S.addPermanent bears S.alice gs3
        ref oid = R.Text (Text.pack ("$" <> show (ObjectId.unwrap oid)))
        both = R.Array [ref first, ref second]
        offer = R.Object [(Text.pack "blockers", R.Array [R.Array [ref one, both], R.Array [ref other, both]]), (Text.pack "attackers", both)]
        request = (requestFor gs (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) {Request.question = Question.MkQuestion S.alice (Text.pack "DeclareBlockers") offer Nothing Nothing}
        tiles picked focused =
          Maybe.mapMaybe
            (Html.handler (Text.pack "click") Seq.empty)
            (filter (Text.isPrefixOf (Text.pack "<button class=\"card") . Html.toText) (Html.elements (Text.pack "button") (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked, Question.Web.focus = focused})))
        marksOn picked focused oid = fmap (Card.marks . Board.object (Question.Web.cues Wording.unnamed request picked focused)) (Foldable.find ((== oid) . ObjectView.object) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)))
    Spec.assertBool s (Foldable.elem (Question.Web.MkFocus 1) (tiles Set.empty Nothing)) "the other blocker has a tile of its own"
    Spec.assertEqWith s "attackers no blocker picks among still share one" (Foldable.length (filter (Text.isPrefixOf (Text.pack "<span class=\"many\"") . Html.toText) (Html.elements (Text.pack "span") (Question.Web.view Wording.unnamed request Question.Web.blank)))) 1
    Spec.assertBool s (Foldable.elem (Question.Web.MkToggle 1 1) (tiles Set.empty (Just 1))) "so does the second attacker"
    Spec.assertEqWith s "the other blocker on the second attacker" (Question.Web.step Wording.unnamed request (picking request [Question.Web.MkFocus 1, Question.Web.MkToggle 1 1]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Array [ref other, R.Array [ref second]]]))
    Spec.assertEqWith s "the first attacker, blocked by the first blocker" (marksOn (Set.singleton (0, 0)) (Just 1) first) (Just ["attacking", "blocked", "choosable"])
    Spec.assertEqWith s "the second, not" (marksOn (Set.singleton (0, 0)) (Just 1) second) (Just ["attacking", "choosable"])
    Spec.assertEqWith s "nor by the focused blocker's own pick" (marksOn (Set.singleton (1, 0)) (Just 1) first) (Just ["attacking", "chosen"])

  Spec.it s "CR 508.1 / 509.1 / 601.2c the picks so far propose dashed arrows from their tiles, the unpicked none" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    shock <- S.printingOf s registry "Shock"
    jace <- S.printingOf s registry "Jace Beleren"
    let (one, gs1) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        (other, gs2) = S.addPermanent bears S.alice gs1
        (blocker, gs3) = S.addPermanent bears S.bob gs2
        (spell, gs4) = S.addObjectIn Zone.Stack shock S.alice gs3
        gs = gs4 {GameState.turn = (GameState.turn gs4) {TurnRegisters.stack = [spell]}}
        (_, walking) = S.addPermanent jace S.bob gs
        ref oid = R.Text (Text.pack ("$" <> show (ObjectId.unwrap oid)))
        asked board seat kind offer = (requestFor board (Prompt.ChooseAction (Decider.MkDecider seat) seat [Action.Pass])) {Request.question = Question.MkQuestion seat (Text.pack kind) offer Nothing Nothing}
        proposed request picked name oid = do
          Html.MkElement node <- Html.elements (Text.pack "button") (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked})
          Monad.guard (Html.propertyOf (Text.pack "data-object") node == Just (Text.pack (show (ObjectId.unwrap oid))))
          Foldable.toList (Html.propertyOf (Text.pack ("data-proposed-" <> name)) node)
        attacking board = asked board S.alice "DeclareAttackers" (R.Object [(Text.pack "attackers", R.Array [ref one, ref other])])
        blocking = asked gs S.bob "DeclareBlockers" (R.Object [(Text.pack "blockers", R.Array [R.Array [ref blocker, R.Array [ref one]]]), (Text.pack "attackers", R.Array [ref one])])
        targeting = requestFor gs (Prompt.ChooseTargets (Decider.MkDecider S.alice) S.alice spell (Map.singleton (SlotName.MkSlotName (Text.pack "target")) (1, Set.fromList [Recipient.ToCreature blocker, Recipient.ToPlayer S.bob])))
        number = Text.pack . show . ObjectId.unwrap
    Spec.assertEqWith s "the picked attacker at Bob" (proposed (attacking gs) (Set.singleton (0, 0)) "attacks" one) [Text.pack "p1"]
    Spec.assertEqWith s "the unpicked one at nothing" (proposed (attacking gs) (Set.singleton (0, 0)) "attacks" other) []
    Spec.assertEqWith s "with a planeswalker to attack, not yet announced" (proposed (attacking walking) (Set.singleton (0, 0)) "attacks" one) []
    Spec.assertEqWith s "the focused blocker's pick" (proposed blocking (Set.singleton (0, 0)) "blocks" blocker) [number one]
    Spec.assertEqWith s "no block picked" (proposed blocking Set.empty "blocks" blocker) []
    -- Bob's seat is offered first (Offer.bySeat), so the second option is his creature.
    Spec.assertEqWith s "the spell at its picked target" (proposed targeting (Set.singleton (0, 1)) "targets" spell) [number blocker]
    Spec.assertEqWith s "no target picked" (proposed targeting Set.empty "targets" spell) []

  Spec.it s "CR 601.2c targets are exactly each slot's count, sent by slot" $ do
    let slot = R.Text (Text.pack "target")
        request = asking (Text.pack "ChooseTargets") (R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "slots", R.Array [R.Array [slot, R.Array [R.Number 1, R.Array [R.Text (Text.pack "$1"), R.Text (Text.pack "$2")]]]])])
    Spec.assertEqWith s "too few" (Question.Web.step Wording.unnamed request Set.empty Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Pick 1 first."))
    -- Refused, the page states the question once, the banner saying only
    -- what is missing; a slot named "target" adds nothing to it.
    let refused = Html.toText (Question.Web.view Wording.unnamed request {Request.problem = Just (Text.pack "Pick 1 first.")} Question.Web.blank)
    Spec.assertEqWith s "stated once" (Text.count (Text.pack "Choose 1 target for object 9") refused) 1
    Spec.assertBool s (Text.isInfixOf (Text.pack "<h2>Choose 1 target for object 9</h2>") refused) ("its heading: " <> Text.unpack refused)
    Spec.assertBool s (Text.isInfixOf (Text.pack "role=\"alert\">Pick 1 first.</p>") refused) "the banner"
    Spec.assertEqWith s "one" (Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 0 0]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Array [slot, R.Array [R.Text (Text.pack "$1")]]]))
    -- Done waits on a pick; a withdrawal, where the question carries one, is
    -- a Cancel answering it (CR 734.1).
    let withdrawal = R.Array [R.Array [slot, R.Array [R.Text (Text.pack "$9")]]]
        withdrawing = request {Request.question = (Request.question request) {Question.withdraw = Just withdrawal}}
        page picks = Html.toText (Question.Web.view Wording.unnamed withdrawing Question.Web.blank {Question.Web.selected = picks})
        cancel = let view = Question.Web.view Wording.unnamed withdrawing Question.Web.blank in Html.labelled (Text.pack "button") (Text.pack "Cancel") view >>= \path -> Html.handler (Text.pack "click") path view
    Spec.assertBool s (Text.isInfixOf (Text.pack "disabled=\"\" data-pending=\"Working\x2026\">Done</button>") (page Set.empty)) "Done is disabled with nothing picked"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "disabled=\"\">Done</button>") (page (Set.singleton (0, 0))))) "and enabled with the target picked"
    Spec.assertEqWith s "Cancel withdraws" cancel (Just (Question.Web.MkAnswer withdrawal))
    Spec.assertBool s (not (Text.isInfixOf (Text.pack ">Cancel</button>") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank)))) "no Cancel without a withdrawal"

  Spec.it s "CR 603.5 a slot only a may reads says its may is chosen as it resolves" $ do
    let slot = R.Text (Text.pack "target")
        offer optional = R.Object ([(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "slots", R.Array [R.Array [slot, R.Array [R.Number 1, R.Array [R.Text (Text.pack "$1"), R.Text (Text.pack "$2")]]]])] <> optional)
        heading optional = Html.toText (Question.Web.view Wording.unnamed (asking (Text.pack "ChooseTargets") (offer optional)) Question.Web.blank)
        said = Text.pack "<h2>Choose 1 target for object 9, whether to do it chosen as it resolves</h2>"
    Spec.assertBool s (Text.isInfixOf said (heading [(Text.pack "optional", R.Array [slot])])) "an optional slot says so"
    Spec.assertBool s (not (Text.isInfixOf said (heading []))) "a mandatory one does not"

  Spec.it s "CR 734.1 a number the seat announces offers a Cancel where the question carries a withdrawal" $ do
    let request = asking (Text.pack "ChooseKicker") (R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "least", R.Number 0), (Text.pack "greatest", R.Number 1)])
        withdrawal = R.Number 2
        withdrawing = request {Request.question = (Request.question request) {Question.withdraw = Just withdrawal}}
        cancel = let view = Question.Web.view Wording.unnamed withdrawing Question.Web.blank in Html.labelled (Text.pack "button") (Text.pack "Cancel") view >>= \path -> Html.handler (Text.pack "click") path view
    Spec.assertEqWith s "Cancel withdraws" cancel (Just (Question.Web.MkAnswer withdrawal))
    Spec.assertBool s (not (Text.isInfixOf (Text.pack ">Cancel</button>") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank)))) "no Cancel without a withdrawal"

  Spec.it s "CR 118.8b a printed optional cost is asked about by its place on the card" $ do
    let request = asking (Text.pack "ChooseKicker") (R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "printed", R.Number 2), (Text.pack "least", R.Number 0), (Text.pack "greatest", R.Number 1)])
    Spec.assertBool s (Text.isInfixOf (Text.pack "How many times do you pay optional cost 3 for object 9?") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank))) "the third"

  Spec.it s "a player offered as a target is labelled with their life total" $ do
    let bob = R.Array [R.Text (Text.pack "Player"), R.Text (Text.pack "1")]
        request = asking (Text.pack "ChooseTargets") (R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "slots", R.Array [R.Array [R.Text (Text.pack "target"), R.Array [R.Number 1, R.Array [bob]]]])])
    Spec.assertBool s (Maybe.isJust (Html.labelled (Text.pack "button") (Text.pack "Player 2 (20 life)") (Question.Web.view Wording.unnamed request Question.Web.blank))) "Player 2 (20 life)"
    -- The seat itself is named as its side of the table is.
    let alice = R.Array [R.Text (Text.pack "Player"), R.Text (Text.pack "0")]
        yours = asking (Text.pack "ChooseTargets") (R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "slots", R.Array [R.Array [R.Text (Text.pack "target"), R.Array [R.Number 1, R.Array [alice, bob]]]])])
    Spec.assertEqWith s "You (20 life)" (fmap (\label -> Maybe.isJust (Html.labelled (Text.pack "button") (Text.pack label) (Question.Web.view Wording.unnamed yours Question.Web.blank))) ["You (20 life)", "Player 1 (20 life)", "Player 2 (20 life)"]) [True, False, True]

  Spec.it s "a picked option, a placed item and a chosen amount are read aloud as pressed, and a focused blocker as choosing" $ do
    let pressed request picked = do
          b@(Html.MkElement node) <- Html.elements (Text.pack "button") (Html.element (Text.pack "div") [] (Question.Web.form Wording.unnamed request Map.empty picked Nothing Text.empty))
          Just state <- [Html.propertyOf (Text.pack "aria-pressed") node]
          pure (Html.spoken b, state)
        on = Text.pack "true"
        off = Text.pack "false"
        search names count = asking (Text.pack "Search") (R.Object [(Text.pack "from", R.Array [R.Text (Text.pack "$1"), R.Text (Text.pack "$2")]), (Text.pack "names", R.Array (fmap (R.Text . Text.pack) names)), (Text.pack "count", R.Number count)])
        distinct = search ["Forest", "Plains"] 1
        alike = search ["Forest", "Forest"] 2
    -- The check mark is drawn, not spoken.
    Spec.assertEqWith s "choose many" (pressed distinct (picking distinct [Question.Web.MkToggle 0 0])) [(Text.pack "Forest", on), (Text.pack "Plains", off)]
    Spec.assertEqWith s "a shared stepper is not pressed" (pressed alike (picking alike [Question.Web.MkToggle 0 0])) []
    let triggers = asking (Text.pack "OrderTriggers") (R.Array [R.Object [(Text.pack "source", R.Text (Text.pack "$1"))], R.Object [(Text.pack "source", R.Text (Text.pack "$2"))]])
    Spec.assertEqWith s "ordering" (fmap snd (pressed triggers (picking triggers [Question.Web.MkToggle 0 1]))) [off, on]
    Spec.assertBool s (Foldable.any (\(label, state) -> state == on && Text.isPrefixOf (Text.pack "1. ") label) (pressed triggers (picking triggers [Question.Web.MkToggle 0 1]))) "placed first"
    let damage = asking (Text.pack "AssignCombatDamage") (R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "lethal", R.Array (fmap (\n -> R.Array [R.Text (Text.pack ("$" <> show n)), R.Number 1]) [1 :: Int, 2])), (Text.pack "paid", R.Array []), (Text.pack "total", R.Number 3)])
        rows = Html.elements (Text.pack "div") (Html.element (Text.pack "div") [] (Question.Web.form Wording.unnamed damage Map.empty (Question.Web.initial damage) Nothing Text.empty))
        grouped = do
          Html.MkElement node <- rows
          Monad.guard (Html.propertyOf (Text.pack "role") node == Just (Text.pack "group"))
          Monad.guard (Maybe.isJust (Html.propertyOf (Text.pack "aria-label") node))
          [Html.MkElement node]
    Spec.assertEqWith s "amount rows are named groups" (Foldable.length grouped) 2
    Spec.assertEqWith
      s
      "the amount chosen"
      ( do
          Html.MkElement node <- foldMap (Html.elements (Text.pack "button")) grouped
          Monad.guard (Html.propertyOf (Text.pack "aria-pressed") node == Just on)
          b <- [Html.MkElement node]
          pure (Html.spoken b)
      )
      [Text.pack "1", Text.pack "2"]
    bears <- S.printingOf s registry "Grizzly Bears"
    let (blocker, gs) = S.addPermanent bears S.alice (Setup.emptyGame S.bothPlayers)
        blocking = asking (Text.pack "DeclareBlockers") (R.Object [(Text.pack "blockers", R.Array [R.Array [R.Text (Text.pack "$3"), R.Array [R.Text (Text.pack "$1")]], R.Array [R.Text (Text.pack "$4"), R.Array [R.Text (Text.pack "$1")]]]), (Text.pack "attackers", R.Array [R.Text (Text.pack "$1")])])
        current focus = do
          h@(Html.MkElement node) <- Html.elements (Text.pack "h3") (Html.element (Text.pack "div") [] (Question.Web.form Wording.unnamed blocking Map.empty Set.empty focus Text.empty))
          Monad.guard (Html.propertyOf (Text.pack "aria-current") node == Just on)
          pure (Html.content h)
    Spec.assertEqWith s "no blocker focused" (current Nothing) []
    Spec.assertEqWith s "the focused blocker's section" (current (Just 1)) (fmap (\heading -> heading <> Text.pack ": choose the attacker it blocks") (take 1 (drop 1 (fmap Html.content (Html.elements (Text.pack "h3") (Html.element (Text.pack "div") [] (Question.Web.form Wording.unnamed blocking Map.empty Set.empty Nothing Text.empty)))))))
    let shown = PlayerView.viewFor (Viewpoint.Seat S.alice) gs
    Spec.assertBool s (maybe False (Text.isSuffixOf (Text.pack "blocking with it: choose the attacker it blocks") . Card.summary Wording.unnamed shown (Card.MkCue ["focused"] () Nothing Nothing [])) (Wording.recalled shown blocker)) "the focused blocker's tile"

  Spec.it s "CR 510.1c-d combat damage without trample is pre-filled to kill as many recipients as it can" $ do
    let offer lethals hints total = R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "lethal", R.Array (fmap (\(n, t) -> R.Array [R.Text (Text.pack ("$" <> show n)), R.Number t]) (zip [1 :: Int ..] lethals))), (Text.pack "paid", R.Array []), (Text.pack "hint", R.Array (fmap (\(n, t) -> R.Array [R.Text (Text.pack ("$" <> show n)), R.Number t]) (zip [1 :: Int ..] hints))), (Text.pack "total", R.Number total)]
        filled lethals hints total = Question.Web.initial (asking (Text.pack "AssignCombatDamage") (offer lethals hints total))
    Spec.assertEqWith s "3 power over toughness 1 and 2" (filled [0, 0] [1, 2] 3) (Set.fromList [(0, 1), (1, 2)])
    Spec.assertEqWith s "3 power over 2/2 and 4/4: the rest on the 4/4" (filled [0, 0] [2, 4] 3) (Set.fromList [(0, 2), (1, 1)])
    Spec.assertEqWith s "deathtouch over three" (filled [0, 0, 0] [1, 1, 1] 3) (Set.fromList [(0, 1), (1, 1), (2, 1)])
    Spec.assertEqWith s "the cheapest first, though offered last" (filled [0, 0] [4, 2] 3) (Set.fromList [(0, 1), (1, 2)])
    Spec.assertEqWith s "a trampler's is unchanged" (filled [2, 3, 0] [2, 3, 0] 7) (Set.fromList [(0, 2), (1, 3), (2, 2)])

  Spec.it s "CR 603.3b triggered abilities are ordered by tapping each in turn, answered by Done" $ do
    let request = asking (Text.pack "OrderTriggers") (R.Array [R.Object [(Text.pack "source", R.Text (Text.pack "$1"))], R.Object [(Text.pack "source", R.Text (Text.pack "$2"))], R.Object [(Text.pack "source", R.Text (Text.pack "$3"))]])
    Spec.assertEqWith s "first" (Question.Web.step Wording.unnamed request Set.empty (Question.Web.MkToggle 0 1) Text.empty) (Question.Web.MkPicking (Set.singleton (0, 1)))
    Spec.assertEqWith s "the last waits for Done" (picking request [Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 2, Question.Web.MkToggle 0 0]) (Set.fromList [(0, 1), (1, 2), (2, 0)])
    Spec.assertEqWith s "done" (Question.Web.step Wording.unnamed request (Set.fromList [(0, 1), (1, 2), (2, 0)]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Number 1, R.Number 2, R.Number 0]))
    Spec.assertEqWith s "a placed item is taken out, those after it moving up" (picking request [Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 2, Question.Web.MkToggle 0 1]) (Set.singleton (0, 2))
    Spec.assertEqWith s "the rest follow in the order offered" (Question.Web.step Wording.unnamed request (Set.singleton (0, 2)) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Number 2, R.Number 0, R.Number 1]))

  Spec.it s "CR 510.1c combat damage goes to a lone recipient unasked, and among several adds up to the total" $ do
    let offer recipients = R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "lethal", R.Array (fmap (\r -> R.Array [r, R.Number 1]) recipients)), (Text.pack "paid", R.Array []), (Text.pack "total", R.Number 3)]
        one = R.Text (Text.pack "$1")
        two = R.Text (Text.pack "$2")
        request = asking (Text.pack "AssignCombatDamage") (offer [one, two])
    Spec.assertEqWith s "lone" (Question.Web.automatic Stops.standard (asking (Text.pack "AssignCombatDamage") (offer [one]))) (Just (R.Array [R.Array [one, R.Number 3]]))
    Spec.assertEqWith s "several" (Question.Web.automatic Stops.standard request) Nothing
    Spec.assertEqWith s "adds up" (Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 0 1, Question.Web.MkToggle 1 2]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Array [one, R.Number 1], R.Array [two, R.Number 2]]))
    Spec.assertBool s (case Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 0 1, Question.Web.MkToggle 1 1]) Question.Web.MkSubmit Text.empty of Question.Web.MkRefused _ -> True; _ -> False) "short"
    Spec.assertEqWith s "a pick replaces the row's last" (picking request [Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 3]) (Set.singleton (0, 3))
    -- The form starts lethal to the first and the rest to the last, which answers as it stands.
    Spec.assertEqWith s "default" (Question.Web.initial request) (Set.fromList [(0, 1), (1, 2)])
    Spec.assertEqWith s "default answers" (Question.Web.step Wording.unnamed request (Question.Web.initial request) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Array [one, R.Number 1], R.Array [two, R.Number 2]]))

  Spec.it s "an amount row past segmentedPast options is a stepper between its options, one at most a bar" $ do
    let damage total = asking (Text.pack "AssignCombatDamage") (R.Object [(Text.pack "source", R.Text (Text.pack "$9")), (Text.pack "lethal", R.Array (fmap (\n -> R.Array [R.Text (Text.pack ("$" <> show n)), R.Number 1]) [1 :: Int, 2])), (Text.pack "paid", R.Array []), (Text.pack "total", R.Number (toInteger total))])
        formOf request picked = Html.element (Text.pack "div") [] (Question.Web.form Wording.unnamed request Map.empty picked Nothing Text.empty)
        -- The buttons whose aria-label starts so, and what a click on the nth (from 0) sends.
        steppers said html = do
          b@(Html.MkElement node) <- Html.elements (Text.pack "button") html
          Monad.guard (maybe False (Text.isPrefixOf (Text.pack said)) (Html.propertyOf (Text.pack "aria-label") node))
          [b]
        clicked said n html = do
          target <- Maybe.listToMaybe (drop n (steppers said html))
          path <- Html.search (== target) html
          Html.handler (Text.pack "click") path html
        short = damage (Question.Web.segmentedPast - 1)
        long = damage Question.Web.segmentedPast
        rendered request = Html.toText (formOf request (Question.Web.initial request))
    Spec.assertBool s (Text.isInfixOf (Text.pack "class=\"segmented amounts\"") (rendered short) && not (Text.isInfixOf (Text.pack "class=\"stepper\"") (rendered short))) "segmentedPast options: a bar"
    Spec.assertBool s (Text.isInfixOf (Text.pack "class=\"stepper\"") (rendered long) && not (Text.isInfixOf (Text.pack "class=\"segmented amounts\"") (rendered long))) "one more: a stepper"
    -- Lethal (1) to the first, the rest to the last, shown as picked.
    Spec.assertEqWith s "the picks shown" (fmap Html.content (Html.elements (Text.pack "output") (formOf long (Question.Web.initial long)))) [Text.pack "1", Text.pack (show (Question.Web.segmentedPast - 1))]
    Spec.assertEqWith s "minus, the previous option" (clicked "One fewer for " 0 (formOf long (Question.Web.initial long))) (Just (Question.Web.MkToggle 0 0))
    Spec.assertEqWith s "plus, the next option" (clicked "One more for " 0 (formOf long (Question.Web.initial long))) (Just (Question.Web.MkToggle 0 2))
    let plussed = case Question.Web.step Wording.unnamed long (Question.Web.initial long) (Question.Web.MkToggle 0 2) Text.empty of
          Question.Web.MkPicking now -> now
          _ -> Set.empty
        back = do
          event <- clicked "One fewer for " 0 (formOf long plussed)
          case Question.Web.step Wording.unnamed long plussed event Text.empty of
            Question.Web.MkPicking now -> Just now
            _ -> Nothing
    Spec.assertEqWith s "plus replaces the pick" plussed (Set.fromList [(0, 2), (1, Int.toNaturalSaturating (Question.Web.segmentedPast - 1))])
    Spec.assertEqWith s "plus then minus: the starting pick" back (Just (Question.Web.initial long))
    let top :: Set.Set (Natural.Type.Natural, Natural.Type.Natural)
        top = Set.fromList [(0, 0), (1, Int.toNaturalSaturating Question.Web.segmentedPast)]
    Spec.assertEqWith s "no plus at the last option" (clicked "One more for " 1 (formOf long top)) Nothing
    Spec.assertEqWith s "no minus at the first" (clicked "One fewer for " 0 (formOf long top)) Nothing
    Spec.assertEqWith s "a minus and a plus a row" (Foldable.length (steppers "One " (formOf long top))) 4
    bears <- S.printingOf s registry "Grizzly Bears"
    let (a, g1) = S.addPermanent bears S.bob (Setup.emptyGame S.bothPlayers)
        (b, g2) = S.addPermanent bears S.bob g1
        (source, gs) = S.addPermanent bears S.alice g2
        division = requestFor gs (Prompt.ChooseDivision (Decider.MkDecider S.alice) S.alice source (Dividing.Total (Int.toNaturalSaturating Question.Web.segmentedPast + 1)) (NonEmpty.fromList [Recipient.ToCreature a, Recipient.ToCreature b]))
        divided = formOf division (Question.Web.initial division)
        disabled said n = do
          Html.MkElement node <- take 1 (drop n (steppers said divided))
          pure (Html.propertyOf (Text.pack "disabled") node)
    Spec.assertEqWith s "a division's second at 1, its first option" (fmap Html.content (Html.elements (Text.pack "output") divided)) [Text.pack (show Question.Web.segmentedPast), Text.pack "1"]
    Spec.assertEqWith s "minus disabled at 1" (disabled "One fewer for " 1) [Just Text.empty]
    Spec.assertEqWith s "minus sends nothing at 1" (clicked "One fewer for " 1 divided) Nothing
    Spec.assertEqWith s "minus enabled above it" (disabled "One fewer for " 0) [Nothing]
    Spec.assertEqWith s "named for the row" (fmap Html.spoken (take 1 (steppers "One more for " divided))) [Text.pack "One more for Player 2's Grizzly Bears 2/2"]

  Spec.it s "CR 701.23b a search finds up to its count, none included" $ do
    let request = asking (Text.pack "Search") (R.Object [(Text.pack "from", R.Array [R.Text (Text.pack "$1"), R.Text (Text.pack "$2")]), (Text.pack "names", R.Array [R.Text (Text.pack "Forest"), R.Text (Text.pack "Plains")]), (Text.pack "count", R.Number 1)])
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button type=\"button\" aria-pressed=\"false\">Forest</button><button type=\"button\" aria-pressed=\"false\">Plains</button></div><div class=\"foot\"><div class=\"passes\"><button class=\"primary\" type=\"button\" data-pending=\"Working\x2026\">Find nothing</button></div>") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank))) "names, and nothing picked finds nothing"
    Spec.assertBool s (Maybe.isJust (Html.labelled (Text.pack "button") (Text.pack "Find") (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = Set.singleton (0, 0)}))) "a pick finds it"
    Spec.assertEqWith s "none" (Question.Web.step Wording.unnamed request Set.empty Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array []))
    Spec.assertBool s (case Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 0 0, Question.Web.MkToggle 0 1]) Question.Web.MkSubmit Text.empty of Question.Web.MkRefused _ -> True; _ -> False) "too many"

  Spec.it s "CR 701.22a a scry places each card on top or bottom in the order chosen, sent as the bottom pile then the top" $ do
    let one = R.Text (Text.pack "$1")
        two = R.Text (Text.pack "$2")
        request = asking (Text.pack "ChooseScry") (R.Object [(Text.pack "from", R.Array [one, two])])
    Spec.assertEqWith s "placed" (Question.Web.step Wording.unnamed request (picking request [Question.Web.MkToggle 1 0, Question.Web.MkToggle 0 1]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Array [one], R.Array [two]]))
    Spec.assertEqWith s "the last waits for Done" (picking request [Question.Web.MkToggle 1 0, Question.Web.MkToggle 0 1]) (Set.fromList [(1, 0), (2, 1)])
    Spec.assertEqWith s "a placed card is taken out" (picking request [Question.Web.MkToggle 1 0, Question.Web.MkToggle 0 1, Question.Web.MkToggle 1 0]) (Set.singleton (0, 1))
    Spec.assertEqWith s "a card put in the other pile moves there, last" (picking request [Question.Web.MkToggle 1 0, Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 0]) (Set.fromList [(0, 1), (2, 0)])
    Spec.assertEqWith s "the unplaced stay on top below those placed there" (Question.Web.step Wording.unnamed request (Set.singleton (1, 1)) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Array [two], R.Array [one]]))

  Spec.it s "CR 701.22a a scry asks Top or Bottom of each card in a row of its own, the choice pressed and numbered in its pile" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    mountain <- S.printingOf s registry "Mountain"
    let (one, g1) = S.addObjectIn Zone.Library bears S.alice (Setup.emptyGame S.bothPlayers)
        (two, g2) = S.addObjectIn Zone.Library mountain S.alice g1
        look oid = Event.recordEvent (GameEvent.Looked (Looked.MkLooked S.alice oid (Projection.project oid g2) (Set.singleton S.alice)))
        request = requestFor (look two (look one g2)) (Prompt.ChooseScry (Decider.MkDecider S.alice) S.alice [one, two])
        page picked = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked}
        -- The button labelled so in the row named so.
        side picked card label = do
          row <- Html.search (\html -> case html of Html.MkElement node -> Html.propertyOf (Text.pack "aria-label") node == Just (Text.pack card); _ -> False) (page picked)
          within <- Html.at row (page picked) >>= Html.labelled (Text.pack "button") (Text.pack label)
          Html.handler (Text.pack "click") (row <> within) (page picked)
        pressed picked card label = Text.isInfixOf (Text.pack ("aria-pressed=\"true\">" <> label <> "</button>")) (foldMap Html.toText (Html.search (\html -> case html of Html.MkElement node -> Html.propertyOf (Text.pack "aria-label") node == Just (Text.pack card); _ -> False) (page picked) >>= (\x -> Html.at x (page picked))))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Scry 2: put each card on the top or the bottom of your library.") (Html.toText (page Set.empty))) "the heading"
    Spec.assertEqWith s "CR 701.20e each card a tile, read by tapping" (fmap (Html.handler (Text.pack "click") Seq.empty) (amongTiles (page Set.empty))) (fmap (Just . Question.Web.MkRead) [one, two])
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "tap") (Text.toLower (Html.content (Html.element (Text.pack "div") [] (Question.Web.form Wording.unnamed request Map.empty Set.empty Nothing Text.empty)))))) "no tap"
    Spec.assertEqWith s "top" (side Set.empty "Mountain" "Top") (Just (Question.Web.MkToggle 0 1))
    Spec.assertEqWith s "bottom" (side Set.empty "Grizzly Bears" "Bottom") (Just (Question.Web.MkToggle 1 0))
    Spec.assertEqWith s "nothing placed keeps all on top" (Html.labelled (Text.pack "button") (Text.pack "Keep all on top") (page Set.empty) >>= \path -> Html.handler (Text.pack "click") path (page Set.empty)) (Just Question.Web.MkSubmit)
    let both = picking request [Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 0]
    Spec.assertEqWith s "numbered in its pile" (fmap (uncurry (pressed both)) [("Mountain", "Top 1"), ("Grizzly Bears", "Top 2")]) [True, True]
    Spec.assertEqWith s "the other side pressed, renumbered" (fmap (uncurry (pressed (picking request [Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 0, Question.Web.MkToggle 1 1]))) [("Mountain", "Bottom 1"), ("Grizzly Bears", "Top 1")]) [True, True]

  Spec.it s "an offer listing an order is ordered by tapping, an offer listing options is one tap, and a range is a number" $ do
    let ordered = asking (Text.pack "OrderTimestamps") (R.Object [(Text.pack "order", R.Array [R.Text (Text.pack "a"), R.Text (Text.pack "b")])])
        listed = asking (Text.pack "ChooseWhatever") (R.Object [(Text.pack "options", R.Array [R.Text (Text.pack "Up"), R.Text (Text.pack "Down")])])
        ranged = asking (Text.pack "ChooseNumber") (R.Object [(Text.pack "least", R.Number 1), (Text.pack "greatest", R.Number 3)])
        fromTop = asking (Text.pack "ChooseNumber") (R.Object [(Text.pack "least", R.Number 1), (Text.pack "floor", R.Text (Text.pack "FromTop")), (Text.pack "greatest", R.Number 3)])
        gapped = asking (Text.pack "ChooseNumber") (R.Object [(Text.pack "least", R.Number 1), (Text.pack "greatest", R.Number 3), (Text.pack "except", R.Array [R.Number 2])])
    Spec.assertEqWith s "ordered" (Question.Web.step Wording.unnamed ordered (picking ordered [Question.Web.MkToggle 0 1, Question.Web.MkToggle 0 0]) Question.Web.MkSubmit Text.empty) (Question.Web.MkReplied (R.Array [R.Number 1, R.Number 0]))
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button type=\"button\" data-pending=\"Working\x2026\">Up</button><button type=\"button\" data-pending=\"Working\x2026\">Down</button>") (Html.toText (Question.Web.view Wording.unnamed listed Question.Web.blank))) "listed"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button type=\"button\" data-pending=\"Working\x2026\">1</button><button type=\"button\" data-pending=\"Working\x2026\">2</button><button type=\"button\" data-pending=\"Working\x2026\">3</button>") (Html.toText (Question.Web.view Wording.unnamed ranged Question.Web.blank))) "ranged"
    Spec.assertBool s (Text.isInfixOf (Text.pack "<button type=\"button\" data-pending=\"Working\x2026\">1</button><button type=\"button\" data-pending=\"Working\x2026\">3</button>") (Html.toText (Question.Web.view Wording.unnamed gapped Question.Web.blank))) "a number chosen before is not offered"
    Spec.assertBool s (Text.isInfixOf (Text.pack "counting down from the top of your library (1 to 3)") (Html.toText (Question.Web.view Wording.unnamed fromTop Question.Web.blank))) "a place in a library says what it counts"

  Spec.it s "CR 701.20e library cards looked at are listed, linked and read by name while arranged" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    mountain <- S.printingOf s registry "Mountain"
    let (one, g1) = S.addObjectIn Zone.Library bears S.alice (Setup.emptyGame S.bothPlayers)
        (two, g2) = S.addObjectIn Zone.Library mountain S.alice g1
        look oid = Event.recordEvent (GameEvent.Looked (Looked.MkLooked S.alice oid (Projection.project oid g2) (Set.singleton S.alice)))
        request = requestFor (look two (look one g2)) (Prompt.ArrangeLibraryCards (Decider.MkDecider S.alice) S.alice [one, two])
        tap picked label = let view = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked} in Html.labelled (Text.pack "button") (Text.pack label) view >>= \path -> Html.handler (Text.pack "click") path view
        reading = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.reading = Just (Card.MkReading one [] True Nothing)}
    Spec.assertEqWith s "listed by name" (tap Set.empty "Mountain") (Just (Question.Web.MkToggle 0 1))
    Spec.assertEqWith s "each a tile, read by tapping" (fmap (Html.handler (Text.pack "click") Seq.empty) (amongTiles (Question.Web.view Wording.unnamed request Question.Web.blank))) (fmap (Just . Question.Web.MkRead) [one, two])
    Spec.assertEqWith s "placed, then Done" (tap (Set.singleton (0, 1)) "Done") (Just Question.Web.MkSubmit)
    Spec.assertEqWith s "linked" (fmap (Map.lookup (Text.pack "Grizzly Bears") . Log.linkable) (Request.view request)) (Just (Just one))
    Spec.assertBool s (maybe False (Text.isInfixOf (Text.pack "Grizzly Bears") . Html.toText) (Html.search (Text.isPrefixOf (Text.pack "<section class=\"sheet") . Html.toText) reading >>= \path -> Html.at path reading)) "read"

  Spec.it s "a card name is typed as itself" $ do
    let request = asking (Text.pack "ChooseCardName") R.Null
    Spec.assertEqWith s "named" (Question.Web.step Wording.unnamed request Set.empty Question.Web.MkTyped (Text.pack " Grizzly Bears ")) (Question.Web.MkReplied (R.Text (Text.pack "Grizzly Bears")))
    Spec.assertBool s (case Question.Web.step Wording.unnamed request Set.empty Question.Web.MkTyped Text.empty of Question.Web.MkRefused _ -> True; _ -> False) "empty"

  Spec.it s "a token's name is typed, or its own type taken at a tap" $ do
    let request letters = asking (Text.pack "NameToken") (R.Object ((Text.pack "suggested", R.Text (Text.pack "<b>Dog")) : letters))
        free = request []
        short = request [(Text.pack "letters", R.Number 4)]
        typed asked = Question.Web.step Wording.unnamed asked Set.empty Question.Web.MkTyped . Text.pack
        page = Question.Web.view Wording.unnamed free Question.Web.blank
    Spec.assertEqWith s "typed" (typed free " Sgt. Pepper ") (Question.Web.MkReplied (R.Text (Text.pack "Sgt. Pepper")))
    Spec.assertEqWith s "blank" (typed free " ") (Question.Web.MkRefused (Text.pack "Type a name of 1 to 60 characters."))
    Spec.assertEqWith s "four letters" (typed short "Abe") (Question.Web.MkReplied (R.Text (Text.pack "Abe")))
    Spec.assertEqWith s "five letters" (typed short "Gideo") (Question.Web.MkRefused (Text.pack "Type a name of 1 to 4 letters, and nothing else."))
    Spec.assertBool s (Text.isInfixOf (Text.pack "Name it &lt;b&gt;Dog") (Html.toText page)) "its own type, escaped"

  Spec.it s "any other question shows its offer and reads a reply typed as JSON" $ do
    let request = bare (Text.pack "ChooseX") (R.Object [(Text.pack "least", R.Number 0)])
    Spec.assertBool s (Text.isInfixOf (Text.pack "<pre>{&quot;least&quot;:0}</pre>") (Html.toText (Question.Web.view Wording.unnamed request Question.Web.blank))) "offer"
    Spec.assertEqWith s "read" (Question.Web.step Wording.unnamed request Set.empty Question.Web.MkTyped (Text.pack "3")) (Question.Web.MkReplied (R.Number 3))
    Spec.assertBool s (case Question.Web.step Wording.unnamed request Set.empty Question.Web.MkTyped (Text.pack "{") of Question.Web.MkRefused _ -> True; _ -> False) "refused"

-- | The cards' tiles a question shows beside its answers (CR 701.20e).
amongTiles :: Html.Html msg -> [Html.Html msg]
amongTiles page = case Html.search (Text.isPrefixOf (Text.pack "<div class=\"seen among\">") . Html.toText) page >>= \path -> Html.at path page of
  Just (Html.MkElement node) -> filter isCard (Foldable.toList (Html.childList (Html.children node)))
  _ -> []

-- | Whether a node is a card's tile.
-- | The sprite symbols an element draws, in document order.
glyphs :: Html.Html msg -> [Text.Text]
glyphs html = do
  Html.MkElement node <- Html.elements (Text.pack "use") html
  Maybe.maybeToList (Html.propertyOf (Text.pack "href") node)

isCard :: Html.Html msg -> Bool
isCard html = Text.isPrefixOf (Text.pack "<button class=\"card ") (Html.toText html)

-- | CR 103.8: the game in the first turn's precombat main phase, past the
-- untap step a fresh game waits at before it begins.
-- | The hotseat at the auto level (Parun.Browser.Hotseat.exchange): what it
-- answers unasked, else auto's next step given the source question it last
-- answered, forgotten at a question auto leaves to the seat; each such
-- question is noted, and the answer identityAnswer's.
autoHotseat :: Asked.Asked GameState.GameState r -> State.State (Maybe Request.Request, [Text.Text]) r
autoHotseat question = do
  let prompt = Asked.prompt question
  (tapped, asked) <- State.get
  case Protocol.requestFor question of
    Nothing -> pure (S.identityAnswer prompt)
    Just request -> do
      let kind = Question.kind (Request.question request)
          auto = Question.Web.paying tapped request
          reply = Monad.mplus (Question.Web.automatic Stops.auto request) auto
      State.put $ case (auto, Text.unpack kind) of
        (Nothing, _) -> (Nothing, asked)
        (_, "ChooseManaSource") -> (Just request, asked)
        _ -> (tapped, asked)
      case reply >>= either (const Nothing) Just . Protocol.decodeAnswer prompt of
        Just r -> pure r
        Nothing -> S.identityAnswer prompt <$ State.modify (fmap (<> [kind]))

inMain :: GameState.GameState -> GameState.GameState
inMain gs = gs {GameState.turn = (GameState.turn gs) {TurnRegisters.phase = Phase.PrecombatMain, TurnRegisters.remaining = Seq.drop 1 (Seq.dropWhileL (/= Phase.PrecombatMain) (TurnRegisters.remaining (GameState.turn gs)))}}

-- | The request a question left standing sends.
standingRequest :: ShortcutSpec.Standing -> Maybe Request.Request
standingRequest (ShortcutSpec.MkStanding _ asked) = Protocol.requestFor asked

-- | The text a request's page shows with these picks.
pageText :: Request.Request -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> Text.Text
pageText request picked = Html.content (Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked})

-- | What tapping the button so named does, with these picks.
tapOn :: Request.Request -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> String -> Maybe Question.Web.Outcome
tapOn request picked label = do
  let page = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked}
      wanted html = case html of
        Html.MkElement node -> Html.tag node == Text.pack "button" && Html.spoken html == Text.pack label
        Html.MkText _ -> False
  path <- Html.search wanted page
  event <- Html.handler (Text.pack "click") path page
  pure (Question.Web.step Wording.unnamed request picked event Text.empty)

-- | Where a menu's offer to repeat a pass sits.
repeatIndex :: Request.Request -> Maybe Int
repeatIndex request = Protocol.arrayOf (Question.offer (Request.question request)) >>= List.findIndex ((== Just (Text.pack "RepeatPass")) . Question.Web.actionOf)

-- | The request the line protocol sends for a prompt, with the deciding seat's view.
requestFor :: GameState.GameState -> Prompt.Prompt r -> Request.Request
requestFor gs prompt = case Protocol.questionOf gs prompt of
  Just question -> Request.MkRequest (Just (PlayerView.viewFor (Viewpoint.Seat (Question.seat question)) gs)) question Nothing 0
  Nothing -> bare (Text.pack "unasked") R.Null

-- | A request with no view, for questions whose form reads only the offer.
-- | CR 103.1's three seats, offered to choose the first turn's.
starters :: R.Reply
starters = R.Array (fmap (R.Text . Text.pack) ["0", "1", "2"])

bare :: Text.Text -> R.Reply -> Request.Request
bare kind offer = Request.MkRequest Nothing (Question.MkQuestion S.alice kind offer Nothing Nothing) Nothing 0

-- | A request asking the kind with the offer, with a view of an empty game.
asking :: Text.Text -> R.Reply -> Request.Request
asking kind offer = (requestFor (Setup.emptyGame S.bothPlayers) (Prompt.ChooseAction (Decider.MkDecider S.alice) S.alice [Action.Pass])) {Request.question = Question.MkQuestion S.alice kind offer Nothing Nothing}

-- | Every kind of question the scenario corpus answers has a form of its own,
-- none falling back to a reply typed as JSON or labelling an option in JSON,
-- and the engine takes what each form sends (untaken), but Concede, which the
-- hotseat answers itself. One case per kind (PromptKind), replaying the kind's
-- shortest scenario to the stops about its first answer to the kind (a stop
-- counts entries, not prompts); a kind no scenario answers passes. One more
-- case holds every kind the scenarios answer to the list. The corpus @scan@
-- ('scanned') runs once per process, for Parun.WebManabrewSpec too.
--
-- The per-kind cases never enumerate the card pool (CR 108.1's reference): a
-- scenario that would gives way to its kind's next shortest, and a kind all of
-- whose scenarios would is left to the last case, which replays it over the
-- pool of the cards it names ('namedPool'), so no case's budget pays the whole
-- pool's parse.
corpusSpec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> IO (Map.Map Text.Text [FilePath]) -> Registry.Registry IO -> n ()
corpusSpec dataRoot s scan registry = Spec.describe s "WebQuestion" $ do
  Spec.describe s "every kind of question the scenarios answer has a form" . Foldable.for_ [minBound .. maxBound] $ \promptKind -> do
    let kind = Scenario.Prompt.nameOf promptKind
    Spec.it s (Text.unpack kind) $ do
      byLength <- scan
      found <- firstUnpooled registry kind (Map.findWithDefault [] kind byLength)
      case found of
        Nothing -> Spec.assertBool s (Map.notMember kind byLength || Foldable.elem kind poolOnlyKinds) "only poolOnlyKinds lack a scenario that enumerates no pool"
        Just (path, stops) -> do
          Spec.assertEqWith s "typed" (ListUtils.nubOrd (formless path stops)) []
          Spec.assertEqWith s "not taken" (ListUtils.nubOrd (untaken path stops)) []
  Spec.it s "every kind of question the scenarios answer is a PromptKind" $ do
    byLength <- scan
    Spec.assertEqWith s "unlisted" (Map.keys (Foldable.foldr (Map.delete . Scenario.Prompt.nameOf) byLength [minBound .. maxBound :: PromptKind.PromptKind])) []
  Spec.it s "every kind of question only a pool-reading scenario answers has a form" $ do
    byLength <- scan
    found <- Traversable.for poolOnlyKinds $ \kind -> case Map.findWithDefault [] kind byLength of
      [] -> pure [(kind, "", Text.pack "no scenario answers it")]
      path : _ -> do
        narrowed <- namedPool (Registry.rootIn dataRoot) registry path
        stops <- stopsAbout narrowed kind path
        let asked = do
              Right (Stop.MkBefore _ _ question) <- stops
              Just request <- [Protocol.requestFor question]
              pure (Question.kind (Request.question request))
            unasked = if Foldable.elem kind asked then [] else [(kind, path, Text.pack "never asked")]
        pure (unasked <> formless path stops <> untaken path stops)
    Spec.assertEqWith s "typed" (ListUtils.nubOrd (Foldable.concat found)) []

-- | The kinds of question whose every scenario enumerates the card pool:
-- Maelstrom Archangel Avatar's random creature card (CR 108.1).
poolOnlyKinds :: [Text.Text]
poolOnlyKinds = [Text.pack "OfferedTokenCopy"]

-- | The registry enumerating as the pool only the cards whose file names a
-- scenario's strings slug to, its lookups the registry's own.
namedPool :: FilePath -> Registry.Registry IO -> FilePath -> IO (Registry.Registry IO)
namedPool cardRoot registry path = do
  bytes <- ByteString.readFile path
  let texts value = case value of
        R.Text text -> [text]
        R.Array values -> Foldable.concatMap texts values
        R.Object fields -> Foldable.concatMap (texts . snd) fields
        _ -> []
      named = Set.fromList (fmap Slug.fromText (either (const []) texts (Common.parse (Encoding.Extra.decodeUtf8Lenient bytes) >>= Codec.Reply.fromValue)))
  files <- filter (\file -> Set.member (Registry.stemOf file) named) <$> Registry.listRoot cardRoot
  loaded <- traverse (\file -> (,) file . Registry.parseCard <$> ByteString.readFile file) files
  let small = Registry.registryOver cardRoot loaded
  pure registry {Registry.cards = Registry.cards small, Registry.characteristics = Registry.characteristics small}

-- | The action, running the given one on its first run and answering every
-- run after with that run's result.
once :: IO a -> IO (IO a)
once action = do
  cell <- MVar.newMVar Nothing
  pure . MVar.modifyMVar cell $ \cached -> case cached of
    Just a -> pure (cached, a)
    Nothing -> (\a -> (Just a, a)) <$> action

-- | 'scenariosByKind' over the data directory's scenarios, scanned by the first
-- case that asks.
scanned :: DataRoot.DataRoot -> IO (IO (Map.Map Text.Text [FilePath]))
scanned = once . scenariosByKind . Load.rootIn

-- | The scenarios answering each kind of question, shortest first. Held packed
-- until a kind is asked for, since most answer several and few are replayed.
scenariosByKind :: FilePath -> IO (Map.Map Text.Text [FilePath])
scenariosByKind root = do
  paths <- Load.listRoot root
  byLength <-
    Foldable.foldlM
      ( \found path -> do
          contents <- Encoding.Extra.decodeUtf8Lenient <$> ByteString.readFile path
          let entry = (Text.length contents, Text.pack path)
          pure $! Foldable.foldr (\kind -> Map.insertWith (<>) kind (Set.singleton entry)) found (kindsIn contents)
      )
      Map.empty
      paths
  pure (fmap (fmap (Text.unpack . snd) . Set.toAscList) byLength)

-- | The first of the scenarios whose replay enumerates no card pool, with its
-- stops about the kind (stopsAbout).
firstUnpooled :: Registry.Registry IO -> Text.Text -> [FilePath] -> IO (Maybe (FilePath, [Either Failure.ScenarioFailure Stop.Stop]))
firstUnpooled registry kind paths =
  let pooled = InvalidCorpus.MkInvalidCorpus "" ["this case enumerates no pool"]
      unpooled = registry {Registry.cards = pure (Left pooled), Registry.characteristics = pure (Left pooled)}
      enumerated stop = case stop of
        Left (Failure.MkInvalidCorpus corpus) -> corpus == pooled
        _ -> False
   in case paths of
        [] -> pure Nothing
        path : rest -> do
          stops <- stopsAbout unpooled kind path
          if Foldable.any enumerated stops then firstUnpooled registry kind rest else pure (Just (path, stops))

-- | A scenario replayed to the stops about its first answer to the kind, each
-- going on from the run the stop before it kept (Scenario.replay); none for
-- a file that does not parse.
stopsAbout :: Registry.Registry IO -> Text.Text -> FilePath -> IO [Either Failure.ScenarioFailure Stop.Stop]
stopsAbout registry kind path = do
  bytes <- ByteString.readFile path
  case (Load.parse bytes, Common.parse (Encoding.Extra.decodeUtf8Lenient bytes) >>= Codec.Reply.fromValue) of
    (Right scenario, Right raw) -> do
      let entries = Maybe.fromMaybe [] (Protocol.field "timeline" raw >>= Protocol.arrayOf)
          answering entry = (Protocol.field "do" entry >>= Protocol.field "Answer" >>= Protocol.field "prompt") == Just (R.Text kind)
          at = maybe 0 Int.toNaturalSaturating (List.findIndex answering entries)
      snd <$> Foldable.foldlM (\(kept, sofar) i -> fmap (: sofar) <$> Scenario.replay registry kept (Just i) scenario) (Scenario.keeping, []) [Natural.minusSaturating at 2 .. at + 3]
    _ -> pure []

-- | Each question but Concede, among the stops, whose form falls back to a
-- reply typed as JSON or labels an option in JSON.
formless :: FilePath -> [Either Failure.ScenarioFailure Stop.Stop] -> [(Text.Text, FilePath, Text.Text)]
formless path stops = do
  Right (Stop.MkBefore _ _ asked) <- stops
  Just request <- [Protocol.requestFor asked]
  Monad.guard (Question.kind (Request.question request) /= Text.pack "Concede")
  Monad.guard (Question.Web.answersTyped Wording.unnamed request || Text.isInfixOf (Text.pack "{\"") (Html.content (Question.Web.view Wording.unnamed request Question.Web.blank)))
  pure (Question.kind (Request.question request), path, if Question.Web.answersTyped Wording.unnamed request then Text.pack "typed as JSON" else Text.take 160 (snd (Text.Extra.breakOn (Text.pack "{\"") (Html.content (Question.Web.view Wording.unnamed request Question.Web.blank)))))

-- | Each question but Concede, among the stops, whose form sends a reply the
-- engine does not take, or sends none: every button that answers, and Done
-- after each option picked in turn, one that overfills its group passed over.
untaken :: FilePath -> [Either Failure.ScenarioFailure Stop.Stop] -> [(Text.Text, FilePath, Text.Text)]
untaken path stops = do
  Right (Stop.MkBefore _ _ asked) <- stops
  Just request <- [Protocol.requestFor asked]
  let question = Request.question request
      kind = Question.kind question
      page picked = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked}
      events picked = Maybe.mapMaybe (Html.handler (Text.pack "click") Seq.empty) (Html.elements (Text.pack "button") (page picked))
      stepped picked event = Question.Web.step Wording.unnamed request picked event Text.empty
      overfull picked = Foldable.or (zipWith (\g group -> Natural.length (filter ((== g) . fst) (Set.toList picked)) > Question.Web.most group) [0 ..] (foldMap Question.Web.groups (Question.Web.picker Wording.unnamed request)))
      next picked event = case stepped picked event of
        Question.Web.MkPicking now | not (overfull now) -> now
        _ -> picked
      start = Question.Web.initial request
      picks = List.scanl' next start (filter (\event -> case event of Question.Web.MkToggle _ _ -> True; _ -> False) (events start))
      replies =
        ListUtils.nubOrd
          ( do
              picked <- picks
              event <- events picked
              Question.Web.MkReplied reply <- case event of
                Question.Web.MkAnswer _ -> [stepped picked event]
                Question.Web.MkSubmit -> [stepped picked event]
                _ -> []
              -- A withdrawal is on no offer (Protocol.over).
              Monad.guard (Just reply /= Question.withdraw question)
              pure reply
          )
      taken reply = Protocol.decodeAnswer (Asked.prompt asked) reply >>= Protocol.onOffer (Question.offer question) (Asked.prompt asked)
  -- A card's name is typed.
  Monad.guard (Foldable.notElem kind (fmap Text.pack ["Concede", "ChooseCardName"]))
  problem <- if Foldable.null replies then [Text.pack "sends nothing"] else fmap (\(reply, why) -> why <> Text.pack ": " <> Common.render (Codec.Reply.toValue reply)) (Maybe.mapMaybe (\reply -> either (Just . (,) reply) (const Nothing) (taken reply)) replies)
  pure (kind, path, problem)

-- | CR 730.1a: a question a subgame raises says so, in its request and on
-- the turn bar; the main game's does not.
subgameSpec :: (Stack.HasCallStack) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> n ()
subgameSpec dataRoot s registry = Spec.describe s "WebQuestion" . Spec.it s "CR 730.1a a subgame's question is marked as one" $ do
  let root = Load.rootIn dataRoot
  bytes <- ByteString.readFile (root <> "/game/cr-730-1b-730-3-gameplay-alice-casts-shahrazad-bob-decks-bob-loses-half.json")
  case Load.parse bytes of
    Left problem -> Spec.assertFailure s (Text.unpack problem)
    Right scenario -> do
      let at i = do
            (_, stop) <- Scenario.replay registry Scenario.unkept (Just i) scenario
            pure $ case stop of
              Right (Stop.MkBefore _ _ asked) -> Protocol.requestFor asked
              _ -> Nothing
      before <- at 0
      -- Entry 5 keeps a hand in the subgame (CR 730.2).
      inside <- at 5
      Spec.assertEqWith s "the main game" (fmap Request.depth before) (Just 0)
      Spec.assertEqWith s "the subgame" (fmap Request.depth inside) (Just 1)
      Spec.assertBool s (maybe False (Text.isInfixOf (Text.pack "class=\"subgame\"") . Html.toText . (\request -> Question.Web.view Wording.unnamed request Question.Web.blank)) inside) "the turn bar says so"

-- | The replay page (Parun.Web.Replay) at scenario positions: a subgame's
-- (CR 730.1a), a turn's extra phase (CR 500.8) and a skipped one (CR
-- 500.11) on the turn bar, and a card on an adventure in exile (CR 716.3d).
replaySpec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> n ()
replaySpec dataRoot s registry = Spec.describe s "WebQuestion" . Spec.describe s "replay" $ do
  Spec.it s "the log holds every turn before the position, as the live game's does" $ do
    let named = "lavaborn-muse-burns-an-opponent-with-two-or-fewer-cards"
    -- Entries 0 and 1 open turns 2 and 3; entry 3 is turn 4's.
    starts <- traverse (replayed dataRoot s registry named) [0, 1]
    at <- replayed dataRoot s registry named 3
    let seen stop = PlayerView.viewFor (Viewpoint.Seat S.bob) (Stop.state stop)
        frame = (frameAt at) {Replay.viewer = S.bob, Replay.board = Just (seen at), Replay.earlier = Replay.readOn Wording.unnamed Replay.unread (fmap seen starts)}
        page = Html.toText (Replay.view Wording.unnamed frame)
        logged = Replay.logOf Wording.unnamed (fmap seen starts <> [seen at])
    Spec.assertEqWith
      s
      "the turns"
      ( do
          Log.MkTurn n _ <- Foldable.toList logged
          pure n
      )
      [2, 3, 4]
    Spec.assertEqWith s "the events" (Log.events Wording.unnamed (Just S.bob) logged) (fmap Text.pack ["Lavaborn Muse's ability triggers: \"At the beginning of each opponent's upkeep, if that player has two or fewer cards in hand, Lavaborn Muse deals 3 damage to that player.\"", "Lavaborn Muse deals 3 damage to you.", "You draw a card.", "Player 1 draws a card.", "You draw a card."])
    Spec.assertBool s (Text.isInfixOf (Text.pack "Turn 2 \x00b7 You") page) "turn 2 on the page"

  Spec.it s "CR 605.1a the log tells the seat's own mana abilities, each tapped in a decision of its own, as one line" $ do
    let named = "vernal-bloom-adds-an-extra-green-for-each-forest-tapped"
    -- Entry 0 taps the Forest, entry 2 the Mountain.
    views <- traverse (fmap (PlayerView.viewFor (Viewpoint.Seat S.alice) . Stop.state) . replayed dataRoot s registry named) [1, 3]
    let told = [Text.pack "You get mana from Forest and Mountain."]
    Spec.assertEqWith s "the replay's log" (Log.events Wording.unnamed (Just S.alice) (Replay.logOf Wording.unnamed views)) told
    Spec.assertEqWith s "the ending's log" (Log.events Wording.unnamed (Just S.alice) (Ending.loggedFor (Just S.alice) (Foldable.foldl' (flip (Ending.see Wording.unnamed)) Ending.unseen views))) told

  Spec.it s "CR 603.3 the log tells a trigger, what it says and its targets" $ do
    let named = "cavalry-drillmaster-gives-plus-two-and-first-strike-as-it-enters"
    -- Entry 2 asks for the trigger's target; entry 4 follows its resolution.
    views <- traverse (fmap (PlayerView.viewFor (Viewpoint.Seat S.alice) . Stop.state) . replayed dataRoot s registry named) [2, 4]
    Spec.assertEqWith
      s
      "the events"
      (Log.events Wording.unnamed (Just S.alice) (Replay.logOf Wording.unnamed views))
      ( fmap
          Text.pack
          [ "You cast Cavalry Drillmaster.",
            "Cavalry Drillmaster moves from the stack to the battlefield.",
            "Cavalry Drillmaster's ability triggers: \"When Cavalry Drillmaster enters, target creature gets +2/+0 and gains first strike until end of turn.\"",
            "Cavalry Drillmaster's ability targets Grizzly Bears."
          ]
      )

  Spec.describe s "the log folds one deed's lines under its heading" $ do
    let outlined entry = case entry of
          Log.MkDeed _ heading under -> heading : fmap (Text.pack "  " <>) (Foldable.concatMap outlined under)
          _ -> [Log.sentence Wording.unnamed (Just S.alice) entry]
        logOf named stops = do
          views <- traverse (fmap (PlayerView.viewFor (Viewpoint.Seat S.alice) . Stop.state) . replayed dataRoot s registry named) stops
          pure (Foldable.concatMap outlined (Foldable.toList (Replay.logOf Wording.unnamed views)))
        tells label named stops expected = Spec.it s label $ do
          told <- logOf named stops
          Spec.assertEqWith s "the entries" told (fmap Text.pack expected)
    tells
      "a trigger from what a resolution did is its own"
      "a-festering-goblin-that-dies-gives-a-creature-minus-one-minus-one"
      [10]
      [ "Turn 1: your turn",
        "You discard Island.",
        "You activate Skirk Ridge Exhumer's ability.",
        "Your Skirk Ridge Exhumer's ability",
        "  Festering Goblin is created.",
        "You cast Shock.",
        "Shock targets Festering Goblin.",
        "Your Shock",
        "  Shock deals 2 damage to Festering Goblin.",
        "  Shock is put into your graveyard from the stack.",
        "Festering Goblin is put into your graveyard from the battlefield.",
        "Festering Goblin's ability triggers: \"When Festering Goblin is put into a graveyard from the battlefield, target creature gets -1/-1 until end of turn.\"",
        "Festering Goblin's ability targets Goblin Piker.",
        "Your Festering Goblin's ability",
        "Goblin Piker is put into your graveyard from the battlefield."
      ]
    tells
      "CR 608.1 a spell another makes resolve is its own, and the rest of the other's is the other's"
      "nah-yeah-resolves-a-spell-beneath-others-before-they-do"
      [5]
      [ "Turn 1: your turn",
        "You get mana from Forest and Forest.",
        "You cast Grizzly Bears.",
        "You get mana from Mountain.",
        "You cast Shock.",
        "Shock targets Player 2.",
        "You get mana from Island.",
        "You cast Nah Yeah.",
        "Nah Yeah targets Grizzly Bears.",
        "Your Nah Yeah",
        "  Nah Yeah is put into your graveyard from the stack.",
        "Your Grizzly Bears",
        "  Grizzly Bears moves from the stack to the battlefield."
      ]
    tells
      "CR 608.2b no legal target"
      "color/cr-608-2b-doom-blade-fizzles-when-its-target-becomes-black-in-response"
      [7]
      [ "Turn 1: your turn",
        "You get mana from Swamp and Swamp.",
        "You cast Doom Blade.",
        "Doom Blade targets Llanowar Elves.",
        "You get mana from Swamp.",
        "You cast Aphotic Wisps.",
        "Aphotic Wisps targets Llanowar Elves.",
        "Your Aphotic Wisps",
        "  You draw a card.",
        "  Aphotic Wisps is put into your graveyard from the stack.",
        "Your Doom Blade: no legal target",
        "  Doom Blade is put into your graveyard from the stack."
      ]
    tells
      "CR 608.2b an ability's"
      "cast-prohibition/cr-702-16k-an-opponent-s-ping-from-a-source-she-stole-in-response-fizzles"
      [3]
      [ "Turn 1: Player 2's turn",
        "Player 2 activates Prodigal Sorcerer's ability.",
        "Prodigal Sorcerer's ability targets you.",
        "You get mana from Island, Plains, Plains and Plains.",
        "You cast Ray of Command.",
        "Ray of Command targets Prodigal Sorcerer.",
        "You get mana from Island, Plains, Plains, Plains, Plains, Plains, Island and Island.",
        "You cast Absolute Virtue.",
        "Your Absolute Virtue",
        "  Absolute Virtue moves from the stack to the battlefield.",
        "Your Ray of Command",
        "  You gain control of Prodigal Sorcerer.",
        "  Ray of Command is put into your graveyard from the stack.",
        "Player 2's Prodigal Sorcerer's ability: no legal target"
      ]
    tells
      "CR 608.2a its condition"
      "attack-keyword-trigger/cr-608-2a-pumping-the-raptor-in-response-takes-the-counter-away"
      [8]
      [ "Turn 1: your turn",
        "You get mana from Mountain and Mountain.",
        "You cast Goblin Piker.",
        "Your Goblin Piker",
        "  Goblin Piker moves from the stack to the battlefield.",
        "Cloudfin Raptor's ability triggers.",
        "You get mana from Forest.",
        "You cast Giant Growth.",
        "Giant Growth targets Cloudfin Raptor.",
        "Your Giant Growth",
        "  Giant Growth is put into your graveyard from the stack.",
        "Your Cloudfin Raptor's ability: its condition is no longer true"
      ]
    tells
      "CR 608.3b an Aura's"
      "aura/cr-608-3b-the-aura-spell-whose-graveyard-target-left-does-not-resolve"
      [99]
      [ "Turn 1: your turn",
        "You get mana from Swamp and Swamp.",
        "You cast Animate Dead.",
        "Animate Dead targets Goblin Piker.",
        "Player 2 sacrifices Tormod's Crypt.",
        "Tormod's Crypt is put into Player 2's graveyard from the battlefield.",
        "Player 2 activates Tormod's Crypt's ability.",
        "Tormod's Crypt's ability targets Player 2.",
        "Player 2's Tormod's Crypt's ability",
        "  Goblin Piker moves from Player 2's graveyard to exile.",
        "  Tormod's Crypt moves from Player 2's graveyard to exile.",
        "Your Animate Dead: no legal target",
        "  Animate Dead is put into your graveyard from the stack."
      ]
    tells
      "CR 608.2a a sourceless ability's"
      "speed/cr-608-2a-gomif-gone-before-the-trigger-resolves-speed-stops-at-4"
      [8]
      [ "Turn 1: your turn",
        "You get mana from Mountain.",
        "You cast Lightning Bolt.",
        "Lightning Bolt targets Player 2.",
        "Your Lightning Bolt",
        "  Lightning Bolt deals 3 damage to Player 2.",
        "  Lightning Bolt is put into your graveyard from the stack.",
        "You get mana from Mountain.",
        "You cast Shock.",
        "Shock targets Gomif, Fast Racer.",
        "Your Shock",
        "  Shock deals 2 damage to Gomif, Fast Racer.",
        "  Shock is put into your graveyard from the stack.",
        "Gomif, Fast Racer is put into your graveyard from the battlefield.",
        "Your ability: its condition is no longer true"
      ]
    tells
      "a question in the middle"
      "darksteel-pendant-pays-one-and-taps-to-scry-one"
      [3, 4]
      [ "Turn 1: your turn",
        "You get mana from Island.",
        "You activate Darksteel Pendant's ability.",
        "Your Darksteel Pendant's ability",
        "  You look at Hill Giant.",
        "  You scry.",
        "  You put 1 scried cards on the bottom."
      ]
    tells
      "CR 701.6a countered"
      "bygone-marvels-countered-still-copies-itself-twice"
      [9]
      [ "Turn 1: your turn",
        "You get mana from Forest and Forest.",
        "You cast Bygone Marvels.",
        "Bygone Marvels targets Grizzly Bears.",
        "Bygone Marvels's ability triggers.",
        "Player 2 gets mana from Island and Island.",
        "Player 2 casts Counterspell.",
        "Counterspell targets Bygone Marvels.",
        "Player 2's Counterspell: Bygone Marvels is countered",
        "  Bygone Marvels is put into your graveyard from the stack.",
        "  Bygone Marvels is countered.",
        "  Counterspell is put into Player 2's graveyard from the stack.",
        "Your Bygone Marvels's ability",
        "  You copy Bygone Marvels.",
        "  You copy Bygone Marvels.",
        "Your Bygone Marvels",
        "  Coral Merfolk moves from your graveyard to your hand.",
        "  Bygone Marvels moves from the stack to exile.",
        "Your Bygone Marvels",
        "  Hill Giant moves from your graveyard to your hand.",
        "  Bygone Marvels moves from the stack to exile."
      ]
    tells
      "CR 615.13 prevented"
      "amulet-of-kroog-prevents-the-next-1-damage"
      [5]
      [ "Turn 1: your turn",
        "You activate Amulet of Kroog's ability.",
        "Amulet of Kroog's ability targets Player 2.",
        "Your Amulet of Kroog's ability",
        "You get mana from Mountain.",
        "You cast Lightning Bolt.",
        "Lightning Bolt targets Player 2.",
        "Your Lightning Bolt: some damage prevented",
        "  1 damage Lightning Bolt would deal to Player 2 is prevented.",
        "  Lightning Bolt deals 2 damage to Player 2.",
        "  Lightning Bolt is put into your graveyard from the stack."
      ]
    tells
      "CR 615.13 combat damage prevented"
      "angelsong-prevents-all-combat-damage-this-turn"
      [4]
      [ "Turn 1: your turn",
        "You cast Angelsong.",
        "Your Angelsong",
        "  Angelsong is put into your graveyard from the stack.",
        "Grizzly Bears attacks Player 2.",
        "Combat damage: damage prevented",
        "  2 damage Grizzly Bears would deal to Player 2 is prevented."
      ]
    tells
      "CR 510.2 / 702.15e combat damage and its lifelink"
      "deafening-clarion-lifelink-mode-gains-life-from-an-attack"
      [3]
      [ "Turn 1: your turn",
        "You face a dilemma over Deafening Clarion.",
        "You cast Deafening Clarion.",
        "Your Deafening Clarion",
        "  Deafening Clarion is put into your graveyard from the stack.",
        "Serra Angel attacks Player 2.",
        "Combat damage",
        "  Serra Angel deals 4 damage to Player 2.",
        "  You gain 4 life."
      ]
    tells
      "CR 728.1 a game restarted by a resolution never heads it"
      "conspiracy/cr-728-1-702-106e-a-restart-shows-every-seat-the-face-down-conspiracy-it-revealed"
      [7]
      [ "Before the first turn",
        "Your library is shuffled.",
        "Player 2's library is shuffled.",
        "You draw 7 cards.",
        "Player 2 draws 7 cards.",
        "You keep.",
        "Player 2 keeps.",
        "Turn 1: your turn"
      ]

  Spec.it s "CR 601.2c / 602.2b the log tells a spell's and an activated ability's targets after the cast or activation" $ do
    let logOf named = do
          -- Entry 1 follows the cast or activation, before it resolves.
          views <- traverse (fmap (PlayerView.viewFor (Viewpoint.Seat S.alice) . Stop.state) . replayed dataRoot s registry named) [1]
          pure (Log.events Wording.unnamed (Just S.alice) (Replay.logOf Wording.unnamed views))
    shocked <- logOf "cr-120-3-everlasting-torment-deals-damage-to-a-creature-as-minus-one-counters"
    Spec.assertEqWith s "the spell" shocked (fmap Text.pack ["You cast Shock.", "Shock targets Hill Giant."])
    fired <- logOf "orcish-artillery-hits-its-target-and-its-controller"
    Spec.assertEqWith s "the ability" fired (fmap Text.pack ["You activate Orcish Artillery's ability.", "Orcish Artillery's ability targets Player 2."])

  Spec.it s "CR 730.1a a replayed subgame position is marked as one" $ do
    let named = "game/cr-730-1b-730-3-gameplay-alice-casts-shahrazad-bob-decks-bob-loses-half"
    before <- replayed dataRoot s registry named 0
    -- Entry 5 keeps a hand in the subgame (CR 730.2).
    inside <- replayed dataRoot s registry named 5
    let marked stop = Text.isInfixOf (Text.pack "class=\"subgame\"") (Html.toText (Replay.view Wording.unnamed (frameAt stop)))
    Spec.assertBool s (not (marked before)) "the main game is not"
    Spec.assertBool s (marked inside) "the subgame is"

  Spec.it s "CR 405.1 every stack entry says its rules text, then its targets, a spell's keywords among it" $ do
    -- Entry 3 has Civic Wayfinder's trigger on the stack.
    stop <- replayed dataRoot s registry "civic-wayfinder-may-fetch-a-basic-land-card" 2
    commune <- S.printingOf s registry "Commune with Nature"
    spider <- S.printingOf s registry "Canopy Spider"
    let gs = snd (S.spellOnStack spider S.alice (snd (S.spellOnStack commune S.alice (Stop.state stop))))
        board = PlayerView.viewFor (Viewpoint.Seat S.alice) gs
        cards = fmap Printing.card [commune, spider]
        lookUp n = Right (Foldable.find (Foldable.any ((== n) . Face.name) . Card.Type.faces) cards) :: Either () (Maybe Card.Type.Card)
        texts = Card.written lookUp board
        printedOf = foldMap Text.lines . Face.oracleText . NonEmpty.head . Card.Type.faces . Printing.card
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        table = Board.view Wording.unnamed marks texts board
        laneOf t = maybe Text.empty Html.toText (Html.search (Text.isPrefixOf (Text.pack "<div class=\"stack-lane\"") . Html.toText) t >>= (\x -> Html.at x t))
        lane = laneOf table
        detail = fmap (\o -> (Wording.nameOf board o, Card.stackDetail Wording.unnamed texts board o)) (PlayerView.Type.stack board)
    Spec.assertEqWith s "the entries" (fmap fst detail) (fmap Text.pack ["Canopy Spider", "Commune with Nature", "Civic Wayfinder's ability"])
    case fmap snd detail of
      [spiderSays, communeSays, trigger] -> do
        Spec.assertEqWith s "the creature spell's rules text" spiderSays (printedOf spider)
        Spec.assertEqWith s "the sorcery's rules text" communeSays (printedOf commune)
        Spec.assertBool s (Foldable.any (Text.isInfixOf (Text.pack "search your library for a basic land card")) trigger) ("the trigger's: " <> show trigger)
      other -> Spec.assertFailure s ("expected three entries: " <> show other)
    Spec.assertBool s (Foldable.all (\(_, says) -> Foldable.all ((\x -> Text.isInfixOf x lane) . Text.takeWhile (/= '(')) says) (take 2 detail)) ("the lane shows the spells' text: " <> Text.unpack lane)
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "Keyword abilities:") lane)) "and no keyword line"
    Spec.assertEqWith s "an empty stack says nothing" (laneOf (Board.view Wording.unnamed marks texts board {PlayerView.Type.stack = []})) (Text.pack "<div class=\"stack-lane\"></div>")

  Spec.it s "CR 701.20e Commune with Nature's choices show the five cards looked at" $ do
    let named = "commune-with-nature-takes-a-creature-from-the-top-five"
        asked stop = case stop of
          Stop.MkBefore _ _ a -> Protocol.requestFor a
          _ -> Nothing
        tiles request = amongTiles (Question.Web.view Wording.unnamed request Question.Web.blank)
        choosable = filter (Text.isInfixOf (Text.pack " choosable\"") . Html.toText)
    -- Entry 2 answers whether to reveal a creature, entry 4 which.
    optional <- maybe (Spec.assertFailure s "no question") pure . asked =<< replayed dataRoot s registry named 2
    among <- maybe (Spec.assertFailure s "no question") pure . asked =<< replayed dataRoot s registry named 4
    Spec.assertEqWith s "kinds" (fmap (Question.kind . Request.question) [optional, among]) (fmap Text.pack ["ChooseOptional", "ChooseCardFromAmong"])
    Spec.assertEqWith s "the five, asked whether" (Foldable.length (tiles optional)) 5
    Spec.assertEqWith s "none answers whether" (Foldable.length (choosable (tiles optional))) 0
    Spec.assertEqWith s "the five, asked which" (Foldable.length (tiles among)) 5
    Spec.assertEqWith s "the creatures answer which" (Foldable.length (choosable (tiles among))) 2

  Spec.it s "CR 701.23a Nature's Lore's search shows the library as tiles, each read, those it may find picked by tapping" $ do
    stop <- replayed dataRoot s registry "resolve/cr-110-5b-whole-card-nature-s-lore-puts-the-forest-it-finds-onto-the-battlefield-untapped" 1
    request <- maybe (Spec.assertFailure s "no question") pure $ case stop of
      Stop.MkBefore _ _ a -> Protocol.requestFor a
      _ -> Nothing
    let view = Question.Web.view Wording.unnamed request Question.Web.blank
        tiles = amongTiles view
        on event = fmap (Html.handler (Text.pack event) Seq.empty) tiles
        from = foldMap (Maybe.mapMaybe Offer.objectOf) (Protocol.field "from" (Question.offer (Request.question request)) >>= Protocol.arrayOf)
        peeked = do
          Just (Question.Web.MkPeek oid) <- on "peek"
          pure oid
        named = fmap (\x -> Request.view request >>= \v -> Wording.recalled v x >>= fmap PromptOffer.snapshotName . ObjectView.characteristics) peeked
    Spec.assertEqWith s "a search" (Question.kind (Request.question request)) (Text.pack "Search")
    Spec.assertEqWith s "the library searched, each previewed" named (fmap (Just . Text.pack) ["Goblin Piker", "Dryad Arbor", "Forest"])
    Spec.assertEqWith s "the finds" (drop 1 peeked) from
    Spec.assertEqWith s "the finds picked by a tap, the Goblin Piker read" (on "click") (fmap Just (fmap Question.Web.MkRead (take 1 peeked) <> [Question.Web.MkToggle 0 0, Question.Web.MkToggle 0 1]))
    Spec.assertEqWith s "the opponent's view shows neither" (Maybe.mapMaybe (Wording.recalled (PlayerView.viewFor (Viewpoint.Seat S.bob) (Stop.state stop))) from) []

  Spec.it s "CR 500.8 an added beginning phase is lit as extra, the phase before it passed" $ do
    -- Entry 11 is answered in the upkeep Sphinx of the Second Sun adds after
    -- the first of the turn's two postcombat main phases, Relentless
    -- Assault's added combat and main phase having run; the turn's own combat
    -- and postcombat main phase are still to come.
    stop <- replayed dataRoot s registry "sphinx-of-the-second-sun-adds-a-beginning-phase-that-neither-settles-nor-grants-a-land" 10
    let bar = turnBarOf stop
    Spec.assertEqWith s "the step" (PlayerView.Type.phase (boardOf stop)) (Phase.Beginning BeginningStep.Upkeep)
    Spec.assertEqWith s "lit as extra" (phaseOf stop "Beginning phase") (Just (Text.pack "<li class=\"now extra\" title=\"An extra phase or step this turn (CR 500.8, 500.9, 514.3a)\" aria-current=\"step\">", Text.pack "ui-beginning"))
    Spec.assertEqWith s "the precombat main phase passed" (phaseOf stop "Precombat main phase") (Just (Text.pack "<li class=\"past\" title=\"Precombat main phase\">", Text.pack "ui-main"))
    Spec.assertEqWith
      s
      "still to come"
      (fmap (phaseOf stop) ["Combat phase", "Postcombat main phase", "Ending phase"])
      [ Just (Text.pack "<li title=\"Combat phase\">", Text.pack "ui-combat"),
        Just (Text.pack "<li class=\"second\" title=\"Postcombat main phase\">", Text.pack "ui-main"),
        Just (Text.pack "<li title=\"Ending phase\">", Text.pack "ui-ending")
      ]
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"extra\"") bar) "said beside the turn"

  Spec.it s "CR 500.11 a skipped combat phase shows as passed and nothing as extra" $ do
    -- Entry 3 is checked in bob's postcombat main phase, his combat skipped.
    stop <- replayed dataRoot s registry "blinding-angel-makes-the-player-it-hits-skip-their-next-combat" 2
    let bar = turnBarOf stop
    Spec.assertEqWith s "the step" (PlayerView.Type.phase (boardOf stop)) Phase.PostcombatMain
    Spec.assertEqWith s "combat passed" (phaseOf stop "Combat phase") (Just (Text.pack "<li class=\"past\" title=\"Combat phase\">", Text.pack "ui-combat"))
    Spec.assertEqWith s "the main phase lit" (phaseOf stop "Postcombat main phase") (Just (Text.pack "<li class=\"now second\" title=\"Postcombat main phase\" aria-current=\"step\">", Text.pack "ui-main"))
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "extra") bar)) "nothing extra"

  Spec.it s "CR 205.3a a tile and sheet list subtypes as printed, a gained one after" $ do
    stop <- replayed dataRoot s registry "annihilating-glare-sacrifices-a-creature-to-destroy-a-planeswalker" 0
    let board = boardOf stop
    case filter (\o -> Wording.nameOf board o == Text.pack "Llanowar Elves") (PlayerView.Type.battlefield board) of
      o : _ -> do
        Spec.assertEqWith s "the tile" (Card.typeLine o) (Text.pack "Elf Druid")
        Spec.assertEqWith s "the sheet" (Card.fullType (Card.MkLive o)) (Text.pack "Creature \8212 Elf Druid")
        let gained = o {ObjectView.characteristics = fmap (\c -> c {ProjectedCharacteristics.subtypes = Set.insert (Subtype.Listed ListedSubtype.Ally) (ProjectedCharacteristics.subtypes c)}) (ObjectView.characteristics o)}
        Spec.assertEqWith s "a gained subtype" (Card.typeLine gained) (Text.pack "Elf Druid Ally")
      [] -> Spec.assertFailure s "expected Llanowar Elves on the battlefield"

  Spec.it s "CR 707.2 / 205.3a a Clone of Llanowar Elves lists the subtypes as the Elves print them" $ do
    elves <- S.printingOf s registry "Llanowar Elves"
    clone <- S.printingOf s registry "Clone"
    let (elvesId, board) = S.addPermanent elves S.alice (Setup.emptyGame S.bothPlayers)
        (_, staged) = S.spellOnStack clone S.alice board
        resolved = snd (Engine.runGamePure (copying elvesId) staged (Stack.resolveTop >> Engine.settleForPriority))
        view = PlayerView.viewFor (Viewpoint.Seat S.alice) resolved
    case filter (\o -> ObjectView.object o /= elvesId) (PlayerView.Type.battlefield view) of
      [o] -> do
        Spec.assertEqWith s "the tile" (Card.typeLine o) (Text.pack "Elf Druid")
        Spec.assertEqWith s "the sheet" (Card.fullType (Card.MkLive o)) (Text.pack "Creature \8212 Elf Druid")
      other -> Spec.assertFailure s ("expected the Clone beside the Elves, got " <> show (Foldable.length other))

  Spec.it s "CR 702.73a a changeling's type line spells out five subtypes at most, the rest behind a count" $ do
    changeling <- S.printingOf s registry "Avian Changeling"
    let (oid, board) = S.addPermanent changeling S.alice (Setup.emptyGame S.bothPlayers)
        view = PlayerView.viewFor (Viewpoint.Seat S.alice) board
        every = Set.size Engine.Subtype.everyCreatureType
        withSubtypes f o = o {ObjectView.characteristics = fmap (\c -> c {ProjectedCharacteristics.subtypes = f (ProjectedCharacteristics.subtypes c)}) (ObjectView.characteristics o)}
        sheetOf o = Html.toText (Card.sheet Wording.unnamed Map.empty view (Just o) (Card.MkReading oid [] True Nothing) [] (const ()) ())
        held n = Text.pack ("<details class=\"held-types\"><summary>+" <> show n <> " more</summary>")
    case filter ((== oid) . ObjectView.object) (PlayerView.Type.battlefield view) of
      [o] -> do
        Spec.assertEqWith s "the tile leads with the printed subtype" (take 1 (Text.words (Card.typeLine o))) [Text.pack "Shapeshifter"]
        Spec.assertEqWith s "the tile counts the rest" (drop 4 (Text.words (Card.typeLine o))) [Text.pack ("+" <> show (every - 4)), Text.pack "more"]
        Spec.assertEqWith s "the sheet spells out four" (Text.words (Card.fullType (Card.MkLive o))) (Text.words (Text.pack "Creature \8212") <> take 4 (Text.words (Card.typeLine o)))
        Spec.assertBool s (Text.isInfixOf (held (every - 4)) (sheetOf o)) ("the sheet discloses the rest: " <> Text.unpack (sheetOf o))
        let lost = withSubtypes (Set.delete (Subtype.Listed ListedSubtype.Advisor)) o
        Spec.assertEqWith s "one lost type still counts the rest" (drop 4 (Text.words (Card.typeLine lost))) [Text.pack ("+" <> show (every - 5)), Text.pack "more"]
        let five = withSubtypes (const (Set.fromList [Subtype.Listed ListedSubtype.Shapeshifter, Subtype.Listed ListedSubtype.Elf, Subtype.Listed ListedSubtype.Druid, Subtype.Listed ListedSubtype.Ally, Subtype.Listed ListedSubtype.Wizard])) o
        Spec.assertEqWith s "five are spelled out whole" (Text.words (Card.typeLine five)) (fmap Text.pack ["Shapeshifter", "Ally", "Druid", "Elf", "Wizard"])
        Spec.assertBool s (not (Text.isInfixOf (Text.pack "held-types") (sheetOf five))) "and the sheet holds none back"
      other -> Spec.assertFailure s ("expected the Avian Changeling, got " <> show (Foldable.length other))

  Spec.it s "CR 205.4d a legendary tile wears a crown, and Shore Leave Planet's nonlegendary copy of one does not" $ do
    -- Entry 5 follows the copy ability's resolution.
    stop <- replayed dataRoot s registry "shore-leave-planet-enters-tapped-and-becomes-a-nonlegendary-robot-artifact-copy-until-end-of" 5
    let board = boardOf stop
        hounds = filter (\o -> Wording.nameOf board o == Text.pack "Isamaru, Hound of Konda") (PlayerView.Type.battlefield board)
        cue = Card.MkCue [] () Nothing Nothing []
        crowned = Text.isInfixOf (Text.pack "<span class=\"legend\"") . Html.toText . Card.tile Wording.unnamed board cue
        readAloud = Text.isInfixOf (Text.pack ", legendary, ") . Card.summary Wording.unnamed board cue
    Spec.assertEqWith s "the Hound and the Planet copying it" (Foldable.length hounds) 2
    Spec.assertEqWith s "only the Hound is crowned" (Foldable.length (filter crowned hounds)) 1
    Spec.assertEqWith s "only the Hound is read aloud as legendary" (Foldable.length (filter readAloud hounds)) 1

  Spec.it s "CR 716.3d a card exiled as its Adventure resolved is marked on its tile and sheet" $ do
    -- Entry 10 follows Can't Wake Up's resolution.
    after <- replayed dataRoot s registry "chancellor-of-tales-copies-an-adventure-onto-a-new-target" 9
    -- Flaxen Intruder put into exile by the scenario, never cast.
    placed <- replayed dataRoot s registry "howling-galefang-has-haste-while-you-own-an-exiled-adventure-card--control" 0
    let exiled name stop = do
          let b = boardOf stop
          seat <- PlayerView.Type.seats b
          o <- SeatView.exile seat
          Monad.guard (Wording.nameOf b o == Text.pack name)
          pure (o, b)
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        said = Text.isInfixOf (Text.pack "On an adventure")
    case (exiled "Cruel Somnophage" after, exiled "Flaxen Intruder" placed) of
      ([(o, b)], [(other, b')]) -> do
        Spec.assertBool s (said (Html.toText (Board.view Wording.unnamed marks Map.empty b))) "its tile"
        Spec.assertBool s (said (Html.toText (Card.sheet Wording.unnamed Map.empty b (Just o) (Card.MkReading (ObjectView.object o) [] True Nothing) [] (const (ObjectView.object o)) (ObjectView.object o)))) "its sheet"
        Spec.assertBool s (not (said (Html.toText (Board.view Wording.unnamed marks Map.empty b')) || ObjectView.onAdventure other)) "not a card merely exiled"
      (one, two) -> Spec.assertFailure s ("expected one exiled card in each: " <> show (Foldable.length one, Foldable.length two))

  Spec.it s "CR 612.2 a Sleight of Mind's swap shows on the Paladin's sheet, and the Clone of it reads as printed" $ do
    -- Entry 4 casts the Clone after the swap resolves; entry 9 follows the
    -- Terror's resolution, the Paladin in the graveyard and the Clone left.
    swapped <- replayed dataRoot s registry "text-change/cr-612-2-a-sleight-of-mind-turns-protection-from-black-into-green-but-a-clone-keeps-it" 3
    copied <- replayed dataRoot s registry "text-change/cr-612-2-a-sleight-of-mind-turns-protection-from-black-into-green-but-a-clone-keeps-it" 8
    paladin <- sheetText s registry swapped "Paladin en-Vec"
    clone <- sheetText s registry copied "Paladin en-Vec"
    Spec.assertEqWith s "the Paladin's abilities now" paladin [Text.pack "First strike", Text.pack "Protection from red and from green"]
    Spec.assertEqWith s "the Clone's, as printed" (fmap (Text.takeWhile (/= '(')) clone) [Text.pack "First strike, protection from black and from red "]

  Spec.it s "CR 613.1f Humility's wipe shows as no abilities, on itself and on History of Benalia under Opalescence" $ do
    -- Entry 3 follows History of Benalia's entry.
    stop <- replayed dataRoot s registry "saga/cr-613-1f-history-of-benalia-under-opalescence-and-humility-enters-with-no-lore" 2
    humility <- sheetText s registry stop "Humility"
    history <- sheetText s registry stop "History of Benalia"
    plains <- sheetText s registry stop "Plains"
    opalescence <- sheetText s registry stop "Opalescence"
    Spec.assertEqWith s "Humility" humility [Text.pack "It has no abilities."]
    Spec.assertEqWith s "History of Benalia" history [Text.pack "It has no abilities."]
    Spec.assertEqWith s "a Plains, as printed" plains [Text.pack "({T}: Add {W}.)"]
    Spec.assertBool s (not (Foldable.null opalescence) && Foldable.notElem (Text.pack "It has no abilities.") opalescence) ("Opalescence, as printed: " <> show opalescence)

  Spec.it s "CR 305.7 a Palace Guard stripped by Blood Moon reads as the Mountain's intrinsic mana ability, its block permission gone" $ do
    stripped <- replayed dataRoot s registry "combat-cost/cr-305-7-an-animated-palace-guard-set-to-mountain-blocks-stripped" 0
    control <- replayed dataRoot s registry "combat-cost/cr-305-7-an-animated-palace-guard-set-to-mountain-blocks-control" 0
    guard <- sheetText s registry stripped "Palace Guard"
    unchanged <- sheetText s registry control "Palace Guard"
    Spec.assertEqWith s "stripped" guard [Text.pack "({T}: Add {R}.)"]
    Spec.assertEqWith s "the control, as printed" unchanged [Text.pack "This creature can block any number of creatures."]

  Spec.it s "CR 702.140e a mutated permanent's sheet reads its top card as printed and then the card merged under it" $ do
    -- Entry 9 follows Cubwarden's mutate over Silent Arbiter.
    stop <- replayed dataRoot s registry "mutate/cr-702-140e-a-silent-arbiter-under-a-cubwarden-still-holds-alice-to-one-attacker" 8
    cubwarden <- S.printingOf s registry "Cubwarden"
    arbiter <- S.printingOf s registry "Silent Arbiter"
    sheet <- sheetText s registry stop "Cubwarden"
    let printedOf = foldMap Text.lines . Face.oracleText . NonEmpty.head . Card.Type.faces . Printing.card
    Spec.assertEqWith s "the sheet" sheet ([Text.pack "Cubwarden:"] <> printedOf cubwarden <> [Text.pack "Silent Arbiter (merged under it):"] <> printedOf arbiter)

  Spec.it s "CR 731.2e / 708.5 a face-down card merged under a face-up one is named to its controller alone" $ do
    -- Entry 7 follows Cubwarden's mutate over a face-down Misthoof Kirin.
    stop <- replayed dataRoot s registry "mutate/cr-731-2e-a-merge-over-a-face-down-permanent-leaves-the-topmost-component-s-face" 6
    let mergedFor seat = fmap ObjectView.merged (filter (not . Foldable.null . ObjectView.merged) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat seat) (Stop.state stop))))
    Spec.assertEqWith s "alice" (mergedFor S.alice) [Seq.singleton (Just (CardName.MkCardName (Text.pack "Misthoof Kirin")))]
    Spec.assertEqWith s "bob" (mergedFor S.bob) [Seq.singleton Nothing]
    sheet <- sheetText s registry stop "Cubwarden"
    Spec.assertBool s (Foldable.elem (Text.pack "Misthoof Kirin (merged under it):") sheet) ("alice's sheet: " <> show sheet)

  Spec.it s "CR 707.2 Shore Leave Planet copying Isamaru is marked a copy to every seat, naming the Planet beneath" $ do
    -- Entry 5 follows the Planet's copy ability resolving.
    stop <- replayed dataRoot s registry "shore-leave-planet-enters-tapped-and-becomes-a-nonlegendary-robot-artifact-copy-until-end-of" 5
    let copies seat = do
          o <- PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat seat) (Stop.state stop))
          Just n <- [ObjectView.beneathCopy o]
          pure (n, fmap fst (Card.marked Wording.unnamed o))
        planet = CardName.MkCardName (Text.pack "Shore Leave Planet")
    Spec.assertEqWith s "alice" (copies S.alice) [(planet, ["Copy"])]
    Spec.assertEqWith s "bob" (copies S.bob) [(planet, ["Copy"])]

  Spec.it s "CR 613.2a a Sol Ring that entered as a 7/7 Dinosaur is marked no copy, and a Clone of it is" $ do
    -- Entry 9 checks the Clone's subtypes.
    stop <- replayed dataRoot s registry "displaced-dinosaurs/cr-707-2-an-opponents-clone-of-the-dinosaur-sol-ring-is-a-7-7-dinosaur-too" 9
    let beneath = Maybe.mapMaybe ObjectView.beneathCopy (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) (Stop.state stop)))
    Spec.assertEq s beneath [CardName.MkCardName (Text.pack "Clone")]

  Spec.it s "CR 708.5 a look at a face-down Delver of Secrets that Displaced Dinosaurs shaped shows the 1/1 card" $ do
    -- Entry 3 follows the manifest.
    stop <- replayed dataRoot s registry "displaced-dinosaurs/cr-701-27c-a-manifested-delver-of-secrets-turned-up-transforms-into-a-7-7-dinosaur" 3
    let looks = Maybe.mapMaybe ObjectView.face (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat S.alice) (Stop.state stop)))
    Spec.assertEq s (fmap ProjectedCharacteristics.power looks) [Just 1]

  Spec.it s "CR 607.2d a permanent's choice shows on its tile and sheet to every seat" $ do
    -- Each stop follows the choice's answer.
    let cases :: [(String, Natural.Type.Natural, String, String, String)]
        cases =
          [ ("heralds-horn-discounts-and-finds-creatures-of-the-chosen-type", 4, "Herald's Horn", "Goblin", "Chosen type: Goblin"),
            ("grave-sifter-returns-to-each-player-only-cards-of-the-type-that-player-chose", 10, "Grave Sifter", "Goblin", "Player 1 chose Goblin"),
            ("voice-of-all-has-protection-from-the-chosen-color", 3, "Voice of All", "Red", "Chosen color: Red"),
            ("pithing-needle-stops-the-named-cards-non-mana-abilities", 3, "Pithing Needle", "Named Prodigal Sorcerer", "Named Prodigal Sorcerer"),
            ("entry-replacement/cr-120-1-the-doll-s-own-t-ability-feeds-its-own-trigger", 3, "Stuffy Doll", "Player 2", "Chosen player: Player 2"),
            ("arachne-psionic-weaver-makes-every-players-spells-of-a-noncreature-chosen-type-cost-one-more", 4, "Arachne, Psionic Weaver", "Artifact", "Chosen card type: Artifact"),
            ("talion-the-kindly-lord-drains-an-opponent-casting-the-chosen-mana-value-power-or-toughness", 3, "Talion, the Kindly Lord", "4", "Chosen number: 4"),
            ("polis-the-planeshifter-has-the-abilities-of-the-last-plane-chosen", 5, "Polis the Planeshifter", "Krosa", "Chosen card: Krosa")
          ]
        badge = Text.pack "class=\"badge state chosen-value\""
    Foldable.for_ cases $ \(scenario, at, name, label, tip) -> do
      stop <- replayed dataRoot s registry scenario at
      Foldable.for_ [S.alice, S.bob] $ \seat -> do
        let board = PlayerView.viewFor (Viewpoint.Seat seat) (Stop.state stop)
            cue = Card.MkCue [] () Nothing Nothing []
            (picked, others) = List.partition (\o -> Wording.nameOf board o == Text.pack name) (PlayerView.Type.battlefield board)
        case picked of
          [o] -> do
            let tile = Html.toText (Card.tile Wording.unnamed board cue o)
                sheet = Html.toText (Card.sheet Wording.unnamed Map.empty board (Just o) (Card.MkReading (ObjectView.object o) [] True Nothing) [] (const ()) ())
            Spec.assertBool s (Text.isInfixOf (badge <> Text.pack (" title=\"" <> tip <> "\">" <> label <> "</span>")) tile) (name <> "'s tile: " <> Text.unpack tile)
            Spec.assertBool s (Text.isInfixOf (Text.pack (tip <> "</p>")) sheet) (name <> "'s sheet: " <> Text.unpack sheet)
            Spec.assertBool s (not (Foldable.any (Text.isInfixOf badge . Html.toText . Card.tile Wording.unnamed board cue) others)) "no badge on a permanent with no choice"
          found -> Spec.assertFailure s ("expected one " <> name <> ": " <> show (Foldable.length found))

  Spec.it s "CR 709.3b a Room spell's sheet checks the half cast" $ do
    -- Entry 1 has Bottomless Pool cast, its half alone on the stack.
    stop <- replayed dataRoot s registry "bottomless-pool-returns-up-to-one-creature-to-its-owners-hand-and-locker-room-draws-on-combat" 1
    room <- S.printingOf s registry "Bottomless Pool"
    let card = Printing.card room
        lookUp n = Right (if Foldable.any ((== n) . Face.name) (Card.Type.faces card) then Just card else Nothing) :: Either () (Maybe Card.Type.Card)
        printedText = foldMap (\f -> (CardName.unwrap (Face.name f) <> Text.pack ":") : foldMap Text.lines (Face.oracleText f)) (Card.Type.faces card)
    Spec.assertEqWith s "the sheet" (fmap (Card.oracle lookUp) (Maybe.listToMaybe (PlayerView.Type.stack (boardOf stop)))) (Just (Right printedText))

  Spec.it s "CR 731.2f a face-down merged permanent's controller reads its top card as printed and the card under it" $ do
    -- Entry 9 follows Cyber Conversion turning Cubwarden over a manifested
    -- Thragtusk face down.
    stop <- replayed dataRoot s registry "mutate/cr-731-2g-a-face-down-merged-permanent-with-a-sorcery-card-in-it-stays-face-down--control" 8
    cubwarden <- S.printingOf s registry "Cubwarden"
    thragtusk <- S.printingOf s registry "Thragtusk"
    sheet <- sheetWhere s registry stop "the face-down pile" (\_ o -> not (Foldable.null (ObjectView.merged o)))
    let printedOf = foldMap Text.lines . Face.oracleText . NonEmpty.head . Card.Type.faces . Printing.card
    Spec.assertEqWith s "the sheet" sheet ([Text.pack "Cubwarden:"] <> printedOf cubwarden <> [Text.pack "Thragtusk (merged under it):"] <> printedOf thragtusk)
    let mergedFor seat = fmap ObjectView.merged (filter (not . Foldable.null . ObjectView.merged) (PlayerView.Type.battlefield (PlayerView.viewFor (Viewpoint.Seat seat) (Stop.state stop))))
    Spec.assertEqWith s "bob" (mergedFor S.bob) [Seq.singleton Nothing]

  Spec.it s "CR 903.10a every seat sees the combat damage a commander dealt, beside the seat's life" $ do
    -- Entry 3 is checked after Kalakscion's second 7-point swing.
    stop <- replayed dataRoot s registry "commander/cr-903-10a-fourteen-does-not" 2
    let dealt seat = fmap SeatView.commanderDamage (Foldable.find ((== S.bob) . SeatView.player) (PlayerView.Type.seats (PlayerView.viewFor (Viewpoint.Seat seat) (Stop.state stop))))
        tally = Map.singleton S.alice (Map.singleton (CardName.MkCardName (Text.pack "Kalakscion, Hunger Tyrant")) (14 :: Natural.Type.Natural))
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        page = Html.toText (Board.view Wording.unnamed marks Map.empty (boardOf stop))
    Spec.assertEqWith s "bob's seat, as each seat sees it" (dealt S.alice, dealt S.bob) (Just tally, Just tally)
    Spec.assertBool s (Text.isInfixOf (Text.pack "aria-label=\"14 commander damage\"") page) ("drawn: " <> Text.unpack page)
    Spec.assertBool s (Text.isInfixOf (Text.pack "<span class=\"k\">Kalakscion</span>14</span>") page) ("drawn: " <> Text.unpack page)

  Spec.it s "CR 903.8 every seat sees a commander's tax on it in the command zone" $ do
    -- Entry 5 follows the first cast's return to the command zone, entry 13
    -- the second's.
    stops <- traverse (replayed dataRoot s registry "commander/cr-903-8-the-second-cast-from-the-command-zone-costs-2-more") [0, 4, 12]
    let taxes seat stop = fmap ObjectView.commanderTax (PlayerView.Type.command (PlayerView.viewFor (Viewpoint.Seat seat) (Stop.state stop)))
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        drawn stop = Text.isInfixOf (Text.pack ">Tax +4<") (Html.toText (Board.view Wording.unnamed marks Map.empty (boardOf stop)))
        generic n = [Just (Cost.MkCost (Just (ManaCost.MkManaCost [ManaSymbol.Generic n])) [])]
    Spec.assertEqWith s "alice's" (fmap (taxes S.alice) stops) [[Nothing], generic 2, generic 4]
    Spec.assertEqWith s "bob's" (fmap (taxes S.bob) stops) [[Nothing], generic 2, generic 4]
    Spec.assertEqWith s "drawn on its tile" (fmap drawn stops) [False, False, True]

  Spec.it s "CR 903.8 Liesa, Shroud of Dusk's tax is drawn as life" $ do
    -- Entry 5 follows her first return to the command zone.
    stop <- replayed dataRoot s registry "commander/cr-903-8-liesa-shroud-of-dusk-is-taxed-2-life-for-each-earlier-cast" 5
    let marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        page = Html.toText (Board.view Wording.unnamed marks Map.empty (boardOf stop))
    Spec.assertBool s (Text.isInfixOf (Text.pack ">Tax +2 life<") page) ("drawn: " <> Text.unpack page)

  Spec.it s "CR 800.4a the other seats sit in turn order from the viewer's, a departed one dropped, each showing its turn, priority and monarchy" $ do
    let marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        start = S.withMonarch S.bob (inMain S.fourPlayerGame)
        held = start {GameState.turn = (GameState.turn start) {TurnRegisters.priority = Just S.dave}}
        -- Each seat's section of carol's table, by its label, in page order.
        sections :: GameState.GameState -> [(Text.Text, Text.Text)]
        sections gs =
          fmap (\section -> (Text.takeWhile (/= '"') (Text.drop (Text.length label) (snd (Text.Extra.breakOn label section))), section)) (drop 1 (Text.Extra.splitOn ('<' :| "section class=\"seat ") (Html.toText (Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.carol) gs)))))
        label = Text.pack "aria-label=\""
        order gs = fmap fst (sections gs)
        labelled = Board.name Wording.unnamed
        has cls gs pid = maybe False (Text.isInfixOf (Text.pack ("class=\"count " <> cls <> "\""))) (lookup (labelled pid) (sections gs))
        reversed = held {GameState.turnOrderReversed = True}
        departed = S.runPure S.identityAnswer held (Departure.leaveGame Departure.Type.Conceded S.alice)
    Spec.assertEqWith s "turn order from carol" (order held) (fmap labelled [S.dave, S.alice, S.bob] <> [Text.pack "Your side"])
    Spec.assertEqWith s "reversed" (order reversed) (fmap labelled [S.bob, S.alice, S.dave] <> [Text.pack "Your side"])
    Spec.assertEqWith s "alice conceded" (order departed) (fmap labelled [S.dave, S.bob] <> [Text.pack "Your side"])
    Spec.assertEqWith s "alice's turn" (fmap (has "turn" held) S.fourPlayers) (True :| [False, False, False])
    Spec.assertEqWith s "dave's priority" (fmap (has "priority" held) S.fourPlayers) (False :| [False, False, True])
    Spec.assertEqWith s "bob the monarch" (fmap (has "monarch" held) S.fourPlayers) (False :| [True, False, False])
    let said pid words' = maybe False (Text.isInfixOf (Text.pack words')) (lookup (labelled pid) (sections held))
    Spec.assertBool s (said S.alice "aria-label=\"Their turn\"><span class=\"k\"><svg class=\"icon\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><use href=\"#ui-active\">") "their turn, by its icon, named aloud"
    Spec.assertBool s (said S.dave "title=\"Holds priority (CR 117.1)\" role=\"img\" aria-label=\"Has priority\"><span class=\"k\"><svg class=\"icon\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><use href=\"#ui-priority\">") "their priority, by its icon, named aloud"

  Spec.it s "a view of no seat's lays the first seat in turn order at the foot, and calls nobody you" $ do
    let marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        start = S.withMonarch S.bob (inMain S.fourPlayerGame)
        drew = S.withEvents [GameEvent.Drew (Drew.MkDrew S.alice 1 False (ObjectId.MkObjectId 1))] start {GameState.turn = (GameState.turn start) {TurnRegisters.priority = Just S.alice}}
        shown = PlayerView.viewFor Viewpoint.Everything
        page gs = foldMap Html.toText ([Board.turnBar Wording.unnamed [] [] (shown gs), Board.view Wording.unnamed marks Map.empty (shown gs)] <> Board.hand Wording.unnamed marks (shown gs))
        openings gs = fmap (Text.takeWhile (/= '>')) (drop 1 (Text.Extra.splitOn ('<' :| "section class=\"seat ") (page gs)))
        logged = snd (Log.unseen Wording.unnamed Map.empty (shown drew))
    Spec.assertEqWith
      s
      "alice at the foot, by name"
      (openings drew)
      (fmap Text.pack ["opponent\" aria-label=\"Player 2\"", "opponent\" aria-label=\"Player 3\"", "opponent\" aria-label=\"Player 4\"", "you\" aria-label=\"Player 1\""])
    Spec.assertBool s (Text.isInfixOf (Text.pack "aria-label=\"Player 1's hand\"") (page drew)) "alice's hand apart"
    Spec.assertBool s (not (Foldable.any (\word -> Text.isInfixOf (Text.pack word) (page drew)) ["You", "your "])) ("nobody is you: " <> Text.unpack (page drew))
    Spec.assertBool s (Foldable.elem (Log.MkEvent Log.MkMajor (Text.pack "Player 1 draws a card.")) logged) ("the log names alice: " <> show logged)

  Spec.it s "CR 808.1 the viewer's teammates sit in a row of their own beside the viewer's side, each seat naming its team" $ do
    let marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        start = inMain S.fourPlayerGame
        teams = Teams.MkTeams (Map.fromList [(S.alice, TeamId.MkTeamId 0), (S.bob, TeamId.MkTeamId 0), (S.carol, TeamId.MkTeamId 1), (S.dave, TeamId.MkTeamId 1)])
        teamed = start {GameState.match = (GameState.match start) {MatchScope.settings = (MatchScope.settings (GameState.match start)) {GameSettings.teams = teams}}}
        page = Html.toText (Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.carol) teamed))
        has piece = Spec.assertBool s (Text.isInfixOf (Text.pack piece) page) piece
        -- Each section opening, in page order, as far as its label.
        openings :: [Text.Text]
        openings = fmap (Text.takeWhile (/= '>')) (drop 1 (Text.Extra.splitOn ('<' :| "section class=\"seat ") page))
    Spec.assertEqWith
      s
      "the opponents across, the teammate by carol"
      openings
      (fmap Text.pack ["opponent\" aria-label=\"Player 1\"", "opponent\" aria-label=\"Player 2\"", "teammate\" aria-label=\"Player 4\"", "you\" aria-label=\"Your side\""])
    has "<div class=\"teammates\">"
    has "<span class=\"count team\" title=\"On Team 2 (CR 808.1)\"><span class=\"k\">Team 2</span></span>"
    Spec.assertBool s (not (Text.isInfixOf (Text.pack "teammate") (Html.toText (Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.carol) start))))) "no team, no teammate"

  -- CR 904.2a / 904.12b through Setup.newGame: carol alone brings a scheme
  -- deck, then everyone does (Supervillain Rumble), then nobody does in a
  -- game of two teams. Each seat head, as alice sees it, holds the Archenemy chip
  -- in its team's place, or its team's chip.
  Spec.it s "CR 904.2a the archenemy's seat head names it the archenemy, the others their team" $ do
    forest <- S.printingOf s registry "Forest"
    look <- S.printingOf s registry "Look Skyward and Despair"
    let plain = Deck.fromCards (Map.singleton forest 20)
        schemer = plain {Deck.sideDecks = Map.singleton SideDeck.Scheme (Map.singleton look 2)}
        marks = Board.MkMarks (\o -> Card.MkCue [] (ObjectView.object o) Nothing Nothing []) (const Nothing) (const Nothing)
        started setup decks = S.runPure S.identityAnswer setup (Setup.newGame (Resolve.Effect.performHandAction Resolve.Common.noSubgame) decks)
        three alices bobs carols = started (Setup.emptyGame S.threePlayers) ((S.alice, alices) :| [(S.bob, bobs), (S.carol, carols)])
        teams = Teams.MkTeams (Map.fromList [(S.alice, TeamId.MkTeamId 0), (S.bob, TeamId.MkTeamId 1)])
        teamed =
          let gs = Setup.emptyGame S.bothPlayers
           in started (gs {GameState.match = (GameState.match gs) {MatchScope.settings = (MatchScope.settings (GameState.match gs)) {GameSettings.teams = teams}}}) ((S.alice, plain) :| [(S.bob, plain)])
        -- Each seat head's chip naming its side, in page order: the
        -- archenemy's, its team's, or neither.
        chips gs =
          fmap
            ( \head' ->
                if Text.isInfixOf (Text.pack "<span class=\"count archenemy\" title=\"An archenemy, who sets a scheme in motion on each of their turns (CR 904.2a, 904.9)\"><span class=\"k\">") head' && Text.isInfixOf (Text.pack "</svg> Archenemy</span>") head'
                  then "Archenemy"
                  else if Text.isInfixOf (Text.pack "class=\"count team\"") head' then "Team" else "neither"
            )
            (drop 1 (Text.Extra.splitOn ('<' :| "div class=\"seat-head") (Html.toText (Board.view Wording.unnamed marks Map.empty (PlayerView.viewFor (Viewpoint.Seat S.alice) gs)))))
    Spec.assertEqWith s "carol the archenemy, bob and alice the other team" (chips (three plain plain schemer)) ["Archenemy", "Team", "Team"]
    Spec.assertEqWith s "CR 904.12b every player an archenemy" (chips (three schemer schemer schemer)) ["Archenemy", "Archenemy", "Archenemy"]
    Spec.assertEqWith s "two teams and no archenemy" (chips teamed) ["Team", "Team"]

-- | The sheet's Oracle text (Card.oracle) of the one battlefield object named,
-- as the stop's active player reads it.
sheetText :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> Stop.Stop -> String -> IO [Text.Text]
sheetText s registry stop name = sheetWhere s registry stop name (\board o -> Wording.nameOf board o == Text.pack name)

-- | sheetText of the first battlefield object the predicate picks, described.
sheetWhere :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> Stop.Stop -> String -> (PlayerView.Type.PlayerView -> ObjectView.ObjectView -> Bool) -> IO [Text.Text]
sheetWhere s registry stop name picks = do
  let board = boardOf stop
  case filter (picks board) (PlayerView.Type.battlefield board) of
    o : _ -> do
      looked <- Traversable.for (Set.toList (Wording.cardNames o) <> Maybe.catMaybes (Foldable.toList (ObjectView.merged o))) $ \n -> fmap ((,) n) (Registry.named registry (Text.unpack (CardName.unwrap n)))
      let lookUp n = Maybe.fromMaybe (Right Nothing) (lookup n looked)
      either (Spec.assertFailure s . show) pure (Card.oracle lookUp o)
    [] -> Spec.assertFailure s ("no " <> name <> " on the battlefield")

-- | The scenario named (beneath data/scenarios, less its extension) replayed
-- to a position.
replayed :: (Stack.HasCallStack) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> String -> Natural.Type.Natural -> IO Stop.Stop
replayed dataRoot s registry name at = do
  let root = Load.rootIn dataRoot
  bytes <- ByteString.readFile (root <> "/" <> name <> ".json")
  case Load.parse bytes of
    Left problem -> Spec.assertFailure s (Text.unpack problem)
    Right scenario -> do
      (_, stopped) <- Scenario.replay registry Scenario.unkept (Just at) scenario
      either (Spec.assertFailure s . Text.unpack . Scenario.render) pure stopped

-- | Answers the as-enters copy choice with ONE PINNED object, and every other
-- prompt by S.identityAnswer.
copying :: ObjectId.ObjectId -> Prompt.Prompt r -> r
copying original p = case p of
  Prompt.ChooseCopyTarget {} -> Just original
  _ -> S.identityAnswer p

-- | The stop's board as its active player sees it.
boardOf :: Stop.Stop -> PlayerView.Type.PlayerView
boardOf stop = let gs = Stop.state stop in PlayerView.viewFor (Viewpoint.Seat (TurnRegisters.activePlayer (GameState.turn gs))) gs

-- | The replay page's frame of a stop, as Parun.Web.Scenario.frameOf
-- builds it.
frameAt :: Stop.Stop -> Replay.Frame
frameAt stop =
  Replay.MkFrame
    { Replay.name = Text.pack "a-scenario",
      Replay.description = Text.empty,
      Replay.seats = [],
      Replay.viewer = Maybe.fromMaybe S.alice (PlayerView.Type.viewer (boardOf stop)),
      Replay.position = 0,
      Replay.positions = 0,
      Replay.turns = [],
      Replay.playing = False,
      Replay.board = Just (boardOf stop),
      Replay.earlier = Replay.unread,
      Replay.outcome = Text.empty,
      Replay.depth = case stop of
        Stop.MkBefore _ _ asked -> Protocol.depthOf asked
        Stop.MkEnded _ -> 0,
      Replay.entryLine = Nothing,
      Replay.question = Nothing,
      Replay.failure = Nothing,
      Replay.reading = Nothing,
      Replay.written = Map.empty,
      Replay.kept = Nothing,
      Replay.solution = False
    }

-- | The turn bar of the replay page at the stop.
turnBarOf :: Stop.Stop -> Text.Text
turnBarOf stop = fst (Text.Extra.breakOn (Text.pack "<div class=\"play-area\"") (Html.toText (Replay.view Wording.unnamed (frameAt stop))))

-- | The opening tag and the icon of the turn bar's phase a screen reader
-- names so; Nothing where none is.
phaseOf :: Stop.Stop -> String -> Maybe (Text.Text, Text.Text)
phaseOf stop full = do
  let page = Replay.view Wording.unnamed (frameAt stop)
  li <- Html.search (\node -> Text.isPrefixOf (Text.pack "<li") (Html.toText node) && Html.spoken node == Text.pack full) page >>= \path -> Html.at path page
  let markup = Html.toText li
  pure (Text.takeWhile (/= '>') markup <> Text.pack ">", Text.takeWhile (/= '"') (snd (Text.Extra.breakOnEnd (Text.pack "href=\"#") markup)))

-- | The prompt kinds a scenario's text names in its answers.
kindsIn :: Text.Text -> [Text.Text]
kindsIn contents =
  do
    (_, found) <- Text.Extra.breakOnAll ('"' :| "prompt\"") contents
    let rest = Text.drop 8 found
    pure (Text.takeWhile (/= '"') (Text.drop 1 (Text.stripStart (Text.drop 1 (Text.stripStart rest)))))

-- | What submitting the picks answers, as the engine reads it and its offer
-- lets it stand.
answered :: Prompt.Prompt r -> Request.Request -> Set.Set (Natural.Type.Natural, Natural.Type.Natural) -> Either Text.Text r
answered prompt request picks = case Question.Web.step Wording.unnamed request picks Question.Web.MkSubmit Text.empty of
  Question.Web.MkReplied reply -> Protocol.decodeAnswer prompt reply >>= Protocol.onOffer (Question.offer (Request.question request)) prompt
  other -> Left (Text.pack (show other))

-- | The picks a run of events leaves.
picking :: Request.Request -> [Question.Web.Event] -> Set.Set (Natural.Type.Natural, Natural.Type.Natural)
picking request = Foldable.foldl' (\picked event -> case Question.Web.step Wording.unnamed request picked event Text.empty of Question.Web.MkPicking now -> now; _ -> picked) Set.empty

-- | The questions only a game of three or more seats asks, each answered
-- through its form in a scenario played on from a stop (Scenario.branch).
multiplayerSpec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> n ()
multiplayerSpec dataRoot s registry = Spec.describe s "WebQuestion" . Spec.describe s "multiplayer" $ do
  Spec.it s "CR 506.2a / 508.1b / 802.1 an attacker picks a planeswalker or a player among several defenders" $ do
    let named = "shark-shredders-creature-attacks-the-damaged-player-not-their-planeswalker"
        attacked gs = Map.elems (Combat.attackers (TurnRegisters.combat (GameState.turn gs)))
    (asked, walker) <- playedThrough dataRoot s registry named 1 "ChooseAttackTarget" [["Player 3's Jace Beleren (3 loyalty counters)"]]
    Spec.assertEqWith s "every defender a button" (fmap (\request -> fmap (\label -> Maybe.isJust (Html.labelled (Text.pack "button") (Text.pack label) (Question.Web.view Wording.unnamed request Question.Web.blank))) ["Player 2", "Player 3"]) asked) [[True, True]]
    Spec.assertBool s (Foldable.all (\a -> case a of AttackTarget.OfPlaneswalker _ -> True; _ -> False) (attacked walker) && not (Foldable.null (attacked walker))) "the planeswalker"
    (_, player) <- playedThrough dataRoot s registry named 1 "ChooseAttackTarget" [["Player 2"]]
    Spec.assertEqWith s "a player" (attacked player) [AttackTarget.OfPlayer S.bob]

  Spec.it s "CR 701.38a three voters each vote on their own form among the other players, handed the screen in turn" $ do
    -- Mob Verdict: each player votes for another player.
    (asked, gs) <- playedThrough dataRoot s registry "vote/cr-701-38b-player-vote-mob-verdict-damages-each-opponent-by-their-own-votes" 1 "ChooseVote" [["Player 2"], ["Player 3"], ["Player 2"]]
    Spec.assertEqWith s "each seat asked" (fmap (Question.seat . Request.question) asked) [S.alice, S.bob, S.carol]
    Spec.assertEqWith s "the others offered" (fmap (\request -> filter (\label -> Maybe.isJust (Html.labelled (Text.pack "button") (Text.pack label) (Question.Web.view Wording.unnamed request Question.Web.blank))) ["Player 1", "Player 2", "Player 3"]) asked) [["Player 2", "Player 3"], ["Player 1", "Player 3"], ["Player 1", "Player 2"]]
    Spec.assertEqWith s "handed" (fmap (Html.content . Question.Web.handOff Wording.unnamed) asked) (fmap (\n -> Text.pack ("Pass the screen to Player " <> show (n :: Int) <> " to vote.Ready")) [1, 2, 3])
    -- Two votes for bob, one for carol, at 2 damage each.
    Spec.assertEqWith s "life" (fmap Player.life (Map.elems (GameState.players gs))) [20, 16, 18]

  Spec.it s "CR 701.38a a player choosing how each player votes is told whose vote each form is" $ do
    -- Player 2's Illusion of Choice over Player 1's Plea for Power.
    (asked, _) <- playedThrough dataRoot s registry "vote/cr-701-38a-illusion-of-choice-s-caster-chooses-each-player-s-vote" 5 "ChooseVote" [["time"], ["knowledge"], ["time"]]
    Spec.assertEqWith s "one seat asked throughout" (fmap (Question.seat . Request.question) asked) [S.bob, S.bob, S.bob]
    let headed heading request = Text.isInfixOf (Text.pack heading) (Html.content (Question.Web.view Wording.unnamed request Question.Web.blank))
    Spec.assertEqWith s "whose vote" (zipWith headed ["Choose Player 1's vote for Plea for Power.", "Vote for Plea for Power.", "Choose Player 3's vote for Plea for Power."] asked) [True, True, True]

  Spec.it s "CR 101.4 / 118.12a each opponent decides on their own form in turn order, the hand-off naming them" $ do
    -- Acererak the Archlich: for each opponent, a Zombie unless that player sacrifices a creature.
    (asked, gs) <- playedThrough dataRoot s registry "acererak-the-archlich-makes-a-zombie-for-each-of-two-opponents-who-do-not-sacrifice" 2 "ChooseToPay" [["Don't pay"], ["Don't pay"]]
    Spec.assertEqWith s "each opponent asked" (fmap (Question.seat . Request.question) asked) [S.bob, S.carol]
    Spec.assertEqWith s "handed" (fmap (Html.content . Question.Web.handOff Wording.unnamed) asked) [Text.pack "Pass the screen to Player 2 to decide whether to pay.Ready", Text.pack "Pass the screen to Player 3 to decide whether to pay.Ready"]
    Spec.assertBool s (Foldable.all (Text.isInfixOf (Text.pack "Acererak the Archlich's ability: pay Sacrifice a creature?") . Html.content . (\request -> Question.Web.view Wording.unnamed request Question.Web.blank)) asked) "the cost, on each form"
    Spec.assertEqWith s "a Zombie each" (S.countOnBattlefieldByName (CardName.MkCardName (Text.pack "Zombie Token")) S.alice gs) 2

  Spec.it s "CR 724.1 a controlled seat's defender is chosen by its controller among three seats, the hand-off naming both" $ do
    -- Seated alice, carol, bob: carol, Player 2, controls bob's turn with Mindslaver.
    -- carol, the seat asked, is "You" among the candidates as at the table.
    (asked, gs) <- playedThrough dataRoot s registry "combat/cr-724-1-a-controlled-active-player-s-choice-of-defender-routes-to-their-controller" 6 "ChooseDefender" [["Player 1"]]
    Spec.assertEqWith s "for" (fmap (Question.for . Request.question) asked) [Just S.carol]
    Spec.assertEqWith s "handed" (fmap (Html.content . Question.Web.handOff Wording.unnamed) asked) [Text.pack "Pass the screen to Player 2 to choose defender, deciding for Player 3.Ready"]
    Spec.assertBool s (Foldable.all (Text.isInfixOf (Text.pack "You're deciding for Player 3, whom you control.Choose defender.Player 1You") . Html.content . (\request -> Question.Web.view Wording.unnamed request Question.Web.blank)) asked) "the banner and both candidates"
    Spec.assertEqWith s "defender" (Combat.defenders (TurnRegisters.combat (GameState.turn gs))) [S.alice]

-- | The questions whose reply is no flat list of what was picked, each
-- answered through its form in a scenario played on from a stop
-- (Scenario.branch).
shapedSpec :: (Stack.HasCallStack, Monad n) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> n ()
shapedSpec dataRoot s registry = Spec.describe s "WebQuestion" . Spec.describe s "shaped" $ do
  Spec.it s "CR 701.34a a proliferate takes permanents, players, both or neither" $ do
    -- Bloom Hulk: Grizzly Bears has two +1/+1 counters, bob two poison counters.
    let after taps = do
          (_, gs) <- playedThrough dataRoot s registry "bloom-hulk-proliferates-on-entering" 3 "ChooseProliferate" [taps]
          pure (Foldable.sum (fmap (Map.findWithDefault 0 CounterKind.PlusOnePlusOne . Object.counters) (GameState.objects gs)), S.playerCounterOf PlayerCounterKind.Poison S.bob gs)
    neither <- after ["Done"]
    Spec.assertEqWith s "neither" neither (2, 2)
    both <- after ["Your Grizzly Bears 4/4 (2 +1/+1 counters)", "Player 2", "Done"]
    Spec.assertEqWith s "both" both (3, 3)
    permanent <- after ["Your Grizzly Bears 4/4 (2 +1/+1 counters)", "Done"]
    Spec.assertEqWith s "the permanent" permanent (3, 2)
    player <- after ["Player 2", "Done"]
    Spec.assertEqWith s "the player" player (2, 3)

  Spec.it s "CR 702.22c attackers are put in a band, or left out of one" $ do
    let named = "combat/cr-702-22i-trap-runner-blocking-one-member-of-a-band-blocks-the-whole-band"
        banded taps = Combat.bands . TurnRegisters.combat . GameState.turn . snd <$> playedThrough dataRoot s registry named 1 "DeclareBands" [taps]
        together = ["Your Benalish Hero 1/1 > Band 1", "Your Goblin Piker 2/1 > Band 1", "Done"]
    both <- banded together
    Spec.assertEqWith s "one band of two" (fmap Set.size both) [2]
    neither <- banded ["Done"]
    Spec.assertEqWith s "no band" neither []

  Spec.it s "CR 702.22c four attackers make two bands, and none of one creature" $ do
    bears <- S.printingOf s registry "Grizzly Bears"
    let add (oids, gs) _ = let (oid, gs') = S.addPermanent bears S.alice gs in (oids <> [oid], gs')
        (attackers, game) = Foldable.foldl' add ([], Setup.emptyGame S.bothPlayers) [1 :: Int .. 4]
        prompt = Prompt.DeclareBands (Decider.MkDecider S.alice) S.alice (fmap (\attacker -> (attacker, AttackTarget.OfPlayer S.bob)) attackers)
        request = requestFor game prompt
        banded = answered prompt request . Set.fromList
    Spec.assertEqWith s "two bands" (banded [(0, 0), (1, 1), (2, 0), (3, 1)]) (Right (fmap (Set.fromList . fmap (attackers !!)) [[0, 2], [1, 3]]))
    Spec.assertEqWith s "the second band alone" (banded [(1, 1), (3, 1)]) (Right [Set.fromList (fmap (attackers !!) [1, 3])])
    Spec.assertEqWith s "a band of one" (Question.Web.step Wording.unnamed request (Set.fromList [(0, 0), (1, 1), (2, 1)]) Question.Web.MkSubmit Text.empty) (Question.Web.MkRefused (Text.pack "Put at least 2 creatures in each band."))
    Spec.assertEqWith s "one band each" (picking request [Question.Web.MkToggle 0 0, Question.Web.MkToggle 0 1]) (Set.singleton (0, 1))

  Spec.it s "CR 701.56a a time travel adds to one object and removes from another" $ do
    let named = "time-travel/cr-701-56a-a-counter-goes-onto-the-chosen-permanent-and-comes-off-the-chosen-sus"
        counts gs = List.sort (Maybe.mapMaybe (Map.lookup CounterKind.Time . Object.counters) (Map.elems (GameState.objects gs)))
        after taps = counts . snd <$> playedThrough dataRoot s registry named 2 "ChooseTimeTravel" [taps]
    -- Hill Giant has 3 and Durkwood Baloth 7; the rest, 5, 9 and 11, are on offer to nobody.
    split <- after ["Your Hill Giant 3/3 (3 time counters) > Add", "Your Durkwood Baloth 5/5 (7 time counters), in exile > Remove", "Done"]
    Spec.assertEqWith s "one each way" split [4, 5, 6, 9, 11]
    skipped <- after ["Your Hill Giant 3/3 (3 time counters) > Remove", "Done"]
    Spec.assertEqWith s "the other left alone" skipped [2, 5, 7, 9, 11]

-- | The scenario named played to the stop at `at`, then on: each question of
-- the kind answered on the page by tapping the next run of button labels, as
-- its seat would, the reply read as the engine reads it; every other question
-- declined (S.identityAnswer). The requests the page answered, and the game
-- at the first other question after the last of them.
playedThrough :: (Stack.HasCallStack) => DataRoot.DataRoot -> Spec.Spec IO n -> Registry.Registry IO -> String -> Natural.Type.Natural -> String -> [[String]] -> IO ([Request.Request], GameState.GameState)
playedThrough dataRoot s registry name at kind taps = do
  let root = Load.rootIn dataRoot
  bytes <- ByteString.readFile (root <> "/" <> name <> ".json")
  scenario <- either (Spec.assertFailure s . Text.unpack) pure (Load.parse bytes)
  pending <- IORef.newIORef taps
  answered' <- IORef.newIORef Seq.empty
  after <- IORef.newIORef Nothing
  let onward :: Answerer.Answerer (Asked.Asked GameState.GameState) IO
      onward = Answerer.MkAnswerer $ \asked -> do
        let prompt = Asked.prompt asked
        left <- IORef.readIORef pending
        case (Protocol.requestFor asked, left) of
          (Just request, labels : rest) | Question.kind (Request.question request) == Text.pack kind -> do
            IORef.writeIORef pending rest
            IORef.modifyIORef' answered' (|> request)
            Monad.unless (Maybe.isNothing (Question.Web.automatic Stops.standard request)) $ Spec.assertFailure s "answered unasked"
            reply <- either (Spec.assertFailure s . Text.unpack) pure (tapping request labels)
            either (Spec.assertFailure s . Text.unpack) pure (Protocol.decodeAnswer prompt reply >>= Protocol.onOffer (Question.offer (Request.question request)) prompt)
          (_, []) -> do
            IORef.writeIORef after (Just (Asked.game asked))
            Exception.Extra.throw PlayedThrough.MkPlayedThrough
          _ -> pure (S.identityAnswer prompt)
  ended <- Exception.try (Scenario.branch const registry at (const False) onward scenario)
  done <- IORef.readIORef after
  shown <- IORef.readIORef answered'
  case (ended, done) of
    (Left PlayedThrough.MkPlayedThrough, Just gs) -> pure (Foldable.toList shown, gs)
    (Right (Left failure), _) -> Spec.assertFailure s (Text.unpack (Scenario.render failure))
    _ -> Spec.assertFailure s ("the page answered " <> show (Seq.length shown) <> " of " <> show (Foldable.length taps))

-- | The reply tapping the buttons labelled so, in order, on the request's
-- page builds, the picks each tap leaves carried to the next. "Row > Button"
-- is that button of the row a screen reader names so.
tapping :: Request.Request -> [String] -> Either Text.Text R.Reply
tapping request =
  let go picked labels = case labels of
        [] -> Left (Text.pack "no reply")
        label : rest -> do
          let page = Question.Web.view Wording.unnamed request Question.Web.blank {Question.Web.selected = picked}
              (row, name) = Text.Extra.breakOn (Text.pack " > ") (Text.pack label)
              place = case Text.stripPrefix (Text.pack " > ") name of
                Nothing -> Just page
                Just _ -> Html.search (\node -> Html.spoken node == row && Text.isPrefixOf (Text.pack "<div class=\"amount-row\"") (Html.toText node)) page >>= \path -> Html.at path page
              button = Maybe.fromMaybe row (Text.stripPrefix (Text.pack " > ") name)
          event <- maybe (Left (Text.pack ("no button " <> label <> ": ") <> Html.content page)) Right (place >>= \within -> Html.labelled (Text.pack "button") button within >>= \path -> Html.handler (Text.pack "click") path within)
          case Question.Web.step Wording.unnamed request picked event Text.empty of
            Question.Web.MkReplied reply -> Right reply
            Question.Web.MkPicking now -> go now rest
            Question.Web.MkRefused problem -> Left problem
            Question.Web.MkConceded -> Left (Text.pack "conceded")
   in go (Question.Web.initial request)
